#import <AVFoundation/AVFoundation.h>
#import <CoreGraphics/CoreGraphics.h>
#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

@interface AestheticScanEngine : NSObject

@property (nonatomic, readonly) BOOL isCalibrated;
@property (nonatomic, readonly) NSInteger processedFrameCount;
@property (nonatomic, strong, readonly) NSError * _Nullable lastError;

- (void)reset;
- (void)setFusionEnabled:(BOOL)enabled;
- (BOOL)processDepthData:(AVDepthData *)depthData error:(NSError * _Nullable * _Nullable)error NS_SWIFT_NAME(process(depthData:));
- (BOOL)exportSTLToURL:(NSURL *)url error:(NSError * _Nullable * _Nullable)error NS_SWIFT_NAME(exportSTL(to:));
- (CGImageRef _Nullable)copyPreviewImage CF_RETURNS_RETAINED;

@end

NS_ASSUME_NONNULL_END
