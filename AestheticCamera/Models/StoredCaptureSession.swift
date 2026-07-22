import Foundation

struct StoredCaptureImage: Codable, Hashable, Identifiable, Sendable {
    let id: UUID
    let filename: String
    let targetAngle: Double
    let measuredAngle: Double
    let quality: Double
    let distance: Double
    let elevation: Double
    let capturedAt: Date
    let spatialMetadata: SpatialCaptureMetadata
}

struct StoredCaptureSession: Codable, Hashable, Identifiable, Sendable {
    let id: String
    let createdAt: Date
    let captureVersion: Int
    let images: [StoredCaptureImage]

    var progressLabel: String {
        "\(images.count) angles"
    }
}
