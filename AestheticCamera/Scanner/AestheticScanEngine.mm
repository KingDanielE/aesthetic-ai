#import "AestheticScanEngine.h"

#import "InfiniTAM/Engine/ImageSourceEngine.h"
#import "InfiniTAM/ITMLib/ITMLib.h"
#import "InfiniTAM/ORUtils/MetalContext.h"

using namespace InfiniTAM::Engine;

static NSString * const AestheticScanEngineErrorDomain = @"AestheticScanEngine";

typedef NS_ENUM(NSInteger, AestheticScanEngineErrorCode) {
    AestheticScanEngineErrorMissingCalibration = 1,
    AestheticScanEngineErrorInvalidDepthSize = 3,
    AestheticScanEngineErrorExportFailed = 4
};

@interface AestheticScanEngine ()
@property (nonatomic, readwrite) BOOL isCalibrated;
@property (nonatomic, readwrite) NSInteger processedFrameCount;
@property (nonatomic, strong, readwrite) NSError *lastError;
@end

@implementation AestheticScanEngine
{
    dispatch_queue_t _engineQueue;
    BOOL _fusionEnabled;

    Vector2i _imageSize;
    CGColorSpaceRef _rgbColorSpace;

    iPhoneSource *_imageSource;
    ITMLibSettings *_settings;
    ITMMainEngine *_mainEngine;
    ITMUChar4Image *_inputRGBImage;
    ITMShortImage *_inputRawDepthImage;
    ITMUChar4Image *_previewImage;
}

- (instancetype)init
{
    self = [super init];
    if (self) {
        _engineQueue = dispatch_queue_create("com.ofirco.aestheticcamera.scan-engine", DISPATCH_QUEUE_SERIAL);
        _rgbColorSpace = CGColorSpaceCreateDeviceRGB();
    }
    return self;
}

- (void)dealloc
{
    [self tearDownEngine];
    if (_rgbColorSpace != NULL) {
        CGColorSpaceRelease(_rgbColorSpace);
    }
}

- (void)reset
{
    dispatch_sync(_engineQueue, ^{
        if (_mainEngine != NULL) {
            _mainEngine->resetAll();
        }
        self.processedFrameCount = 0;
        self.lastError = nil;
        _fusionEnabled = NO;
    });
}

- (void)setFusionEnabled:(BOOL)enabled
{
    dispatch_sync(_engineQueue, ^{
        _fusionEnabled = enabled;
    });
}

- (BOOL)processDepthData:(AVDepthData *)depthData error:(NSError **)error
{
    __block BOOL succeeded = NO;
    dispatch_sync(_engineQueue, ^{
        AVDepthData *workingDepthData = depthData;
        if (workingDepthData.depthDataType != kCVPixelFormatType_DepthFloat16) {
            workingDepthData = [workingDepthData depthDataByConvertingToDepthDataType:kCVPixelFormatType_DepthFloat16];
        }

        CVPixelBufferRef depthMap = workingDepthData.depthDataMap;
        const size_t width = CVPixelBufferGetWidth(depthMap);
        const size_t height = CVPixelBufferGetHeight(depthMap);
        if (width == 0 || height == 0) {
            [self failWithCode:AestheticScanEngineErrorInvalidDepthSize
                       message:@"Depth data had an empty pixel buffer."
                         error:error];
            return;
        }

        if (_mainEngine == NULL || _imageSize.x != (int)width || _imageSize.y != (int)height) {
            [self setUpEngineWithWidth:(int)width height:(int)height];
        }

        if (!self.isCalibrated) {
            if (![self calibrateWithDepthData:workingDepthData error:error]) {
                return;
            }
        }

        CVPixelBufferLockBaseAddress(depthMap, kCVPixelBufferLock_ReadOnly);
        const size_t bytesPerRow = CVPixelBufferGetBytesPerRow(depthMap);
        const uint8_t *source = (const uint8_t *)CVPixelBufferGetBaseAddress(depthMap);
        short *destination = _inputRawDepthImage->GetData(MEMORYDEVICE_CPU);
        const size_t rowBytesToCopy = width * sizeof(short);
        for (size_t y = 0; y < height; y++) {
            memcpy(destination + (y * width), source + (y * bytesPerRow), rowBytesToCopy);
        }
        CVPixelBufferUnlockBaseAddress(depthMap, kCVPixelBufferLock_ReadOnly);

        if (_fusionEnabled) {
            _mainEngine->turnOnMainProcessing();
            _mainEngine->ProcessFrame(_inputRGBImage, _inputRawDepthImage);
            self.processedFrameCount += 1;
        } else {
            _mainEngine->turnOffMainProcessing();
            _mainEngine->ProcessFrame(_inputRGBImage, _inputRawDepthImage);
        }

        _mainEngine->GetImage(
            _previewImage,
            _fusionEnabled ? ITMMainEngine::InfiniTAM_IMAGE_SCENERAYCAST : ITMMainEngine::InfiniTAM_IMAGE_ORIGINAL_DEPTH
        );

        succeeded = YES;
    });
    return succeeded;
}

- (BOOL)exportSTLToURL:(NSURL *)url error:(NSError **)error
{
    __block BOOL succeeded = NO;
    dispatch_sync(_engineQueue, ^{
        if (_mainEngine == NULL || self.processedFrameCount == 0) {
            [self failWithCode:AestheticScanEngineErrorExportFailed
                       message:@"No fused scan frames are available to export."
                         error:error];
            return;
        }

        const char *path = url.fileSystemRepresentation;
        _mainEngine->SaveSceneToMesh(path);

        BOOL exists = [[NSFileManager defaultManager] fileExistsAtPath:url.path];
        if (!exists) {
            [self failWithCode:AestheticScanEngineErrorExportFailed
                       message:@"The scan engine did not write an STL file."
                         error:error];
            return;
        }
        succeeded = YES;
    });
    return succeeded;
}

- (CGImageRef)copyPreviewImage
{
    __block CGImageRef image = NULL;
    dispatch_sync(_engineQueue, ^{
        if (_previewImage == NULL || _rgbColorSpace == NULL) {
            return;
        }

        CGContextRef context = CGBitmapContextCreate(
            _previewImage->GetData(MEMORYDEVICE_CPU),
            _imageSize.x,
            _imageSize.y,
            8,
            4 * _imageSize.x,
            _rgbColorSpace,
            kCGImageAlphaNoneSkipLast
        );
        if (context == NULL) {
            return;
        }
        image = CGBitmapContextCreateImage(context);
        CGContextRelease(context);
    });
    return image;
}

- (void)setUpEngineWithWidth:(int)width height:(int)height
{
    [self tearDownEngine];

    [MetalContext instance];
    _imageSize = Vector2i(width, height);
    _imageSource = new iPhoneSource(_imageSize);
    _inputRGBImage = new ITMUChar4Image(_imageSource->getRGBImageSize(), true, false);
    _inputRawDepthImage = new ITMShortImage(_imageSource->getDepthImageSize(), true, false);
    _previewImage = new ITMUChar4Image(_imageSize, false);
    _settings = new ITMLibSettings();
    _mainEngine = new ITMMainEngine(
        _settings,
        &_imageSource->calib,
        _imageSource->getRGBImageSize(),
        _imageSource->getDepthImageSize()
    );

    self.isCalibrated = NO;
    self.processedFrameCount = 0;
}

- (BOOL)calibrateWithDepthData:(AVDepthData *)depthData error:(NSError **)error
{
    AVCameraCalibrationData *calibrationData = depthData.cameraCalibrationData;
    if (calibrationData == nil) {
        [self failWithCode:AestheticScanEngineErrorMissingCalibration
                   message:@"Depth data did not include camera calibration."
                     error:error];
        return NO;
    }

    CGSize referenceDimensions = calibrationData.intrinsicMatrixReferenceDimensions;
    if (referenceDimensions.width <= 0 || referenceDimensions.height <= 0) {
        [self failWithCode:AestheticScanEngineErrorMissingCalibration
                   message:@"Depth calibration reference dimensions were invalid."
                     error:error];
        return NO;
    }

    matrix_float3x3 intrinsics = calibrationData.intrinsicMatrix;
    const float scaleX = _imageSize.x / (float)referenceDimensions.width;
    const float scaleY = _imageSize.y / (float)referenceDimensions.height;
    const float scale = fminf(scaleX, scaleY);
    const float fx = intrinsics.columns[0][0];
    const float fy = intrinsics.columns[1][1];
    const float cx = intrinsics.columns[2][0];
    const float cy = intrinsics.columns[2][1];

    _imageSource->calibrate(fx, fy, cx, cy, scale);
    self.isCalibrated = YES;
    return YES;
}

- (void)tearDownEngine
{
    delete _mainEngine;
    delete _settings;
    delete _previewImage;
    delete _inputRawDepthImage;
    delete _inputRGBImage;
    delete _imageSource;

    _mainEngine = NULL;
    _settings = NULL;
    _previewImage = NULL;
    _inputRawDepthImage = NULL;
    _inputRGBImage = NULL;
    _imageSource = NULL;
    self.isCalibrated = NO;
}

- (void)failWithCode:(AestheticScanEngineErrorCode)code message:(NSString *)message error:(NSError **)error
{
    NSError *engineError = [NSError errorWithDomain:AestheticScanEngineErrorDomain
                                              code:code
                                          userInfo:@{NSLocalizedDescriptionKey: message}];
    self.lastError = engineError;
    if (error != NULL) {
        *error = engineError;
    }
}

@end
