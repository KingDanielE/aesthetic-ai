import Foundation

struct CapturedFrame: Identifiable, Sendable {
    let id: UUID
    let targetAngle: Double
    let measuredAngle: Double
    let quality: Double
    let distance: Double
    let elevation: Double
    let capturedAt: Date
    let imageData: Data
    let spatialMetadata: SpatialCaptureMetadata

    init(
        id: UUID = UUID(),
        targetAngle: Double,
        measuredAngle: Double,
        quality: Double,
        distance: Double,
        elevation: Double,
        capturedAt: Date,
        imageData: Data,
        spatialMetadata: SpatialCaptureMetadata
    ) {
        self.id = id
        self.targetAngle = targetAngle
        self.measuredAngle = measuredAngle
        self.quality = quality
        self.distance = distance
        self.elevation = elevation
        self.capturedAt = capturedAt
        self.imageData = imageData
        self.spatialMetadata = spatialMetadata
    }
}

struct SpatialCaptureMetadata: Codable, Hashable, Sendable {
    let faceVertices: [Float]
    let triangleIndices: [Int16]
    let faceTransform: [Float]
    let cameraTransform: [Float]
    let cameraIntrinsics: [Float]
    let imageWidth: Int
    let imageHeight: Int
    let capturedDepthWasAvailable: Bool
}
