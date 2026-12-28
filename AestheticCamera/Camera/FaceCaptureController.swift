@preconcurrency import ARKit
import AestheticCameraCore
import Combine
import CoreImage
import Foundation
import ImageIO
import UIKit
import Vision

enum CapturePhase: Equatable {
    case positioning
    case ready
    case capturing
    case complete
    case unsupported
    case failed(String)
}

enum ScanPhase: Equatable {
    case idle
    case scanning
    case complete(URL)
    case failed(String)
}

final class FaceCaptureController: NSObject, ObservableObject, ARSessionDelegate {
    @Published private(set) var phase: CapturePhase = .positioning
    @Published private(set) var guidance = "Center your face inside the guide"
    @Published private(set) var currentAngle = 0.0
    @Published private(set) var currentDistance = 0.0
    @Published private(set) var currentElevation = 0.0
    @Published private(set) var currentQuality = 0.6
    @Published private(set) var completedTargets: Set<Double> = []
    @Published private(set) var progress = 0.0
    @Published private(set) var capturedFrames: [CapturedFrame] = []
    @Published private(set) var scanPhase: ScanPhase = .idle
    @Published private(set) var scanFrameCount = 0

    let requirements = CaptureRequirements.standard180

    private weak var session: ARSession?
    private let captureQueue = DispatchQueue(label: "com.ofirco.aestheticcamera.capture", qos: .userInitiated)
    private let ciContext = CIContext(options: [.cacheIntermediates: false])
    private let scanEngine = AestheticScanEngine()
    private var tracker = CoverageTracker()
    private var captureEnabled = false
    private var lastAngle: Double?
    private var lastFrameTime: TimeInterval?
    private var smoothedAngle: Double?
    private var latestFaceQuality = 0.6
    private var lastVisionEvaluation = 0.0

    func attach(to session: ARSession) {
        self.session = session
        session.delegate = self
        session.delegateQueue = captureQueue
        startSession()
    }

    func startSession() {
        guard ARFaceTrackingConfiguration.isSupported else {
            DispatchQueue.main.async {
                self.phase = .unsupported
                self.guidance = "This iPhone does not support face tracking"
            }
            return
        }

        let configuration = ARFaceTrackingConfiguration()
        configuration.isLightEstimationEnabled = true
        if ARFaceTrackingConfiguration.supportsWorldTracking {
            configuration.isWorldTrackingEnabled = true
        }
        session?.run(configuration, options: [.resetTracking, .removeExistingAnchors])
    }

    func beginCapture() {
        captureQueue.async {
            self.tracker.reset()
            self.captureEnabled = true
            self.lastAngle = nil
            self.lastFrameTime = nil
            self.smoothedAngle = nil
        }

        capturedFrames = []
        completedTargets = []
        progress = 0
        phase = .capturing
        guidance = "Keep your head still and move the phone slowly"
        UINotificationFeedbackGenerator().notificationOccurred(.success)
    }

    func beginScan() {
        captureQueue.async {
            self.scanEngine.reset()
            self.scanEngine.setFusionEnabled(true)
        }

        scanFrameCount = 0
        scanPhase = .scanning
        guidance = "Move slowly while the 3D scan builds"
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
    }

    func finishScan(sessionID: String) {
        captureQueue.async {
            self.scanEngine.setFusionEnabled(false)
            let outputURL = FileManager.default.temporaryDirectory
                .appendingPathComponent("\(sessionID)-scan", isDirectory: true)
                .appendingPathComponent("model.stl")

            do {
                try FileManager.default.createDirectory(
                    at: outputURL.deletingLastPathComponent(),
                    withIntermediateDirectories: true
                )
                try self.scanEngine.exportSTL(to: outputURL)
                DispatchQueue.main.async {
                    self.scanPhase = .complete(outputURL)
                    self.guidance = "3D scan ready"
                    UINotificationFeedbackGenerator().notificationOccurred(.success)
                }
            } catch {
                DispatchQueue.main.async {
                    self.scanPhase = .failed(error.localizedDescription)
                    self.guidance = "3D scan could not be completed"
                }
            }
        }
    }

    func stop() {
        captureQueue.async {
            self.captureEnabled = false
            self.scanEngine.setFusionEnabled(false)
        }
        session?.pause()
    }

    func session(_ session: ARSession, didFailWithError error: Error) {
        DispatchQueue.main.async {
            self.phase = .failed(error.localizedDescription)
            self.guidance = "Camera tracking stopped"
        }
    }

    func sessionWasInterrupted(_ session: ARSession) {
        DispatchQueue.main.async {
            self.guidance = "Capture paused"
        }
    }

    func sessionInterruptionEnded(_ session: ARSession) {
        startSession()
    }

    func session(_ session: ARSession, didUpdate frame: ARFrame) {
        guard let faceAnchor = frame.anchors.compactMap({ $0 as? ARFaceAnchor }).first else {
            publishMissingFace()
            return
        }

        updateVisionQualityIfNeeded(frame)

        let metrics = captureMetrics(frame: frame, faceAnchor: faceAnchor)
        let sample = CaptureSample(
            angle: metrics.angle,
            elevation: metrics.elevation,
            distance: metrics.distance,
            angularSpeed: metrics.angularSpeed,
            ambientLight: frame.lightEstimate.map { Double($0.ambientIntensity) },
            faceQuality: latestFaceQuality,
            isFaceTracked: faceAnchor.isTracked,
            hasNeutralExpression: hasNeutralExpression(faceAnchor)
        )

        if captureEnabled {
            processCapture(sample: sample, metrics: metrics, frame: frame, faceAnchor: faceAnchor)
        } else {
            processPositioning(sample: sample, metrics: metrics)
        }

        processScanFrameIfNeeded(frame)
    }

    private func processPositioning(sample: CaptureSample, metrics: CaptureMetrics) {
        let issue = tracker.issue(for: sample)
        DispatchQueue.main.async {
            self.publish(metrics: metrics)
            self.currentQuality = sample.faceQuality
            self.guidance = issue?.instruction ?? "Position looks good"
            if self.phase != .unsupported && !self.isFailurePhase && self.phase != .complete {
                self.phase = issue == nil ? .ready : .positioning
            }
        }
    }

    private func processCapture(
        sample: CaptureSample,
        metrics: CaptureMetrics,
        frame: ARFrame,
        faceAnchor: ARFaceAnchor
    ) {
        let decision = tracker.evaluate(sample, at: Date())
        let targets = Set(tracker.capturedAngles.map(\.targetAngle))
        let trackerProgress = tracker.progress
        let trackerIsComplete = tracker.isComplete

        switch decision.outcome {
        case let .accepted(capturedAngle):
            guard let imageData = encodeImage(frame.capturedImage) else { return }
            let capturedFrame = CapturedFrame(
                id: capturedAngle.id,
                targetAngle: capturedAngle.targetAngle,
                measuredAngle: capturedAngle.measuredAngle,
                quality: capturedAngle.quality,
                distance: metrics.distance,
                elevation: metrics.elevation,
                capturedAt: capturedAngle.capturedAt,
                imageData: imageData,
                spatialMetadata: spatialMetadata(frame: frame, faceAnchor: faceAnchor)
            )

            if trackerIsComplete {
                captureEnabled = false
            }

            DispatchQueue.main.async {
                self.publish(metrics: metrics)
                self.currentQuality = sample.faceQuality
                self.completedTargets = targets
                self.progress = trackerProgress
                self.capturedFrames.append(capturedFrame)
                self.guidance = trackerIsComplete ? "All angles captured" : "Angle captured — keep moving"
                UIImpactFeedbackGenerator(style: .light).impactOccurred()

                if trackerIsComplete {
                    self.phase = .complete
                    UINotificationFeedbackGenerator().notificationOccurred(.success)
                }
            }

        case let .rejected(issue):
            DispatchQueue.main.async {
                self.publish(metrics: metrics)
                self.currentQuality = sample.faceQuality
                self.completedTargets = targets
                self.progress = trackerProgress
                self.guidance = issue.instruction
            }
        }
    }

    private func captureMetrics(frame: ARFrame, faceAnchor: ARFaceAnchor) -> CaptureMetrics {
        let cameraInFaceSpace = simd_mul(simd_inverse(faceAnchor.transform), frame.camera.transform)
        let position = SIMD3<Double>(
            Double(cameraInFaceSpace.columns.3.x),
            Double(cameraInFaceSpace.columns.3.y),
            Double(cameraInFaceSpace.columns.3.z)
        )
        let rawAngle = atan2(position.x, max(0.001, abs(position.z))) * 180 / .pi
        let filteredAngle: Double
        if let smoothedAngle {
            filteredAngle = smoothedAngle * 0.72 + rawAngle * 0.28
        } else {
            filteredAngle = rawAngle
        }
        smoothedAngle = filteredAngle

        let horizontalDistance = hypot(position.x, position.z)
        let elevation = atan2(position.y, max(0.001, horizontalDistance)) * 180 / .pi
        let distance = sqrt(position.x * position.x + position.y * position.y + position.z * position.z)

        let angularSpeed: Double
        if let lastAngle, let lastFrameTime {
            let elapsed = max(0.001, frame.timestamp - lastFrameTime)
            angularSpeed = abs(filteredAngle - lastAngle) / elapsed
        } else {
            angularSpeed = 0
        }
        lastAngle = filteredAngle
        lastFrameTime = frame.timestamp

        return CaptureMetrics(
            angle: filteredAngle,
            distance: distance,
            elevation: elevation,
            angularSpeed: angularSpeed
        )
    }

    private func updateVisionQualityIfNeeded(_ frame: ARFrame) {
        guard frame.timestamp - lastVisionEvaluation >= 0.35 else { return }
        lastVisionEvaluation = frame.timestamp

        let request = VNDetectFaceCaptureQualityRequest()
        let handler = VNImageRequestHandler(
            cvPixelBuffer: frame.capturedImage,
            orientation: .leftMirrored,
            options: [:]
        )

        guard (try? handler.perform([request])) != nil,
              let quality = request.results?.first?.faceCaptureQuality else {
            return
        }
        latestFaceQuality = Double(quality)
    }

    private func hasNeutralExpression(_ anchor: ARFaceAnchor) -> Bool {
        let blinkLeft = anchor.blendShapes[.eyeBlinkLeft]?.doubleValue ?? 0
        let blinkRight = anchor.blendShapes[.eyeBlinkRight]?.doubleValue ?? 0
        let jawOpen = anchor.blendShapes[.jawOpen]?.doubleValue ?? 0
        let smileLeft = anchor.blendShapes[.mouthSmileLeft]?.doubleValue ?? 0
        let smileRight = anchor.blendShapes[.mouthSmileRight]?.doubleValue ?? 0

        return blinkLeft < 0.55
            && blinkRight < 0.55
            && jawOpen < 0.35
            && smileLeft < 0.55
            && smileRight < 0.55
    }

    private func encodeImage(_ pixelBuffer: CVPixelBuffer) -> Data? {
        let image = CIImage(cvPixelBuffer: pixelBuffer).oriented(.leftMirrored)
        guard let colorSpace = CGColorSpace(name: CGColorSpace.sRGB) else { return nil }
        let compressionQuality = CIImageRepresentationOption(
            rawValue: kCGImageDestinationLossyCompressionQuality as String
        )
        return ciContext.jpegRepresentation(
            of: image,
            colorSpace: colorSpace,
            options: [compressionQuality: 0.94]
        )
    }

    private func spatialMetadata(frame: ARFrame, faceAnchor: ARFaceAnchor) -> SpatialCaptureMetadata {
        SpatialCaptureMetadata(
            faceVertices: faceAnchor.geometry.vertices.flatMap { [$0.x, $0.y, $0.z] },
            triangleIndices: faceAnchor.geometry.triangleIndices,
            faceTransform: flattened(faceAnchor.transform),
            cameraTransform: flattened(frame.camera.transform),
            cameraIntrinsics: flattened(frame.camera.intrinsics),
            imageWidth: Int(frame.camera.imageResolution.width),
            imageHeight: Int(frame.camera.imageResolution.height),
            capturedDepthWasAvailable: frame.capturedDepthData != nil
        )
    }

    private func processScanFrameIfNeeded(_ frame: ARFrame) {
        guard case .scanning = scanPhase else { return }
        guard let depthData = frame.capturedDepthData else {
            DispatchQueue.main.async {
                self.guidance = "Waiting for TrueDepth frames"
            }
            return
        }

        do {
            try scanEngine.process(depthData: depthData)
            let processedFrames = scanEngine.processedFrameCount
            DispatchQueue.main.async {
                self.scanFrameCount = processedFrames
                if case .scanning = self.scanPhase {
                    self.guidance = "3D scan frames: \(processedFrames)"
                }
            }
        } catch {
            DispatchQueue.main.async {
                self.scanPhase = .failed(error.localizedDescription)
                self.guidance = "3D scan stopped"
            }
        }
    }

    private func flattened(_ matrix: simd_float4x4) -> [Float] {
        [
            matrix.columns.0.x, matrix.columns.0.y, matrix.columns.0.z, matrix.columns.0.w,
            matrix.columns.1.x, matrix.columns.1.y, matrix.columns.1.z, matrix.columns.1.w,
            matrix.columns.2.x, matrix.columns.2.y, matrix.columns.2.z, matrix.columns.2.w,
            matrix.columns.3.x, matrix.columns.3.y, matrix.columns.3.z, matrix.columns.3.w
        ]
    }

    private func flattened(_ matrix: simd_float3x3) -> [Float] {
        [
            matrix.columns.0.x, matrix.columns.0.y, matrix.columns.0.z,
            matrix.columns.1.x, matrix.columns.1.y, matrix.columns.1.z,
            matrix.columns.2.x, matrix.columns.2.y, matrix.columns.2.z
        ]
    }

    private func publishMissingFace() {
        DispatchQueue.main.async {
            if self.phase != .complete {
                self.guidance = CaptureIssue.faceNotTracked.instruction
                if self.phase != .capturing {
                    self.phase = .positioning
                }
            }
        }
    }

    private func publish(metrics: CaptureMetrics) {
        currentAngle = metrics.angle
        currentDistance = metrics.distance
        currentElevation = metrics.elevation
    }

    private var isFailurePhase: Bool {
        if case .failed = phase { return true }
        return false
    }
}

private struct CaptureMetrics {
    let angle: Double
    let distance: Double
    let elevation: Double
    let angularSpeed: Double
}
