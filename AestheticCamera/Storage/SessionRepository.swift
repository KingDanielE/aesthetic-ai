import Foundation

enum SessionPaths {
    static let rootURL: URL = {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return base.appendingPathComponent("AestheticCamera/Sessions", isDirectory: true)
    }()
}

actor SessionRepository {
    private let fileManager = FileManager.default
    private let encoder: JSONEncoder
    private let decoder: JSONDecoder

    init() {
        encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601

        decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
    }

    func persist(sessionID: String, frames: [CapturedFrame], scanModelURL: URL?) throws -> StoredCaptureSession {
        try prepareRootDirectory()

        let sessionURL = SessionPaths.rootURL.appendingPathComponent(sessionID, isDirectory: true)
        try fileManager.createDirectory(at: sessionURL, withIntermediateDirectories: true)
        try protectAndExcludeFromBackup(sessionURL)

        var storedImages: [StoredCaptureImage] = []
        for (index, frame) in frames.sorted(by: { $0.targetAngle < $1.targetAngle }).enumerated() {
            let angleLabel = String(format: "%+04.0f", frame.targetAngle)
            let filename = String(format: "%02d_%@deg.jpg", index + 1, angleLabel)
            let fileURL = sessionURL.appendingPathComponent(filename)
            try frame.imageData.write(to: fileURL, options: [.atomic, .completeFileProtection])

            storedImages.append(
                StoredCaptureImage(
                    id: frame.id,
                    filename: filename,
                    targetAngle: frame.targetAngle,
                    measuredAngle: frame.measuredAngle,
                    quality: frame.quality,
                    distance: frame.distance,
                    elevation: frame.elevation,
                    capturedAt: frame.capturedAt,
                    spatialMetadata: frame.spatialMetadata
                )
            )
        }

        let scanModelFilename: String?
        if let scanModelURL {
            let filename = "model.stl"
            let destinationURL = sessionURL.appendingPathComponent(filename)
            if fileManager.fileExists(atPath: destinationURL.path) {
                try fileManager.removeItem(at: destinationURL)
            }
            try fileManager.copyItem(at: scanModelURL, to: destinationURL)
            try fileManager.setAttributes([.protectionKey: FileProtectionType.complete], ofItemAtPath: destinationURL.path)
            scanModelFilename = filename
        } else {
            scanModelFilename = nil
        }

        let session = StoredCaptureSession(
            id: sessionID,
            createdAt: storedImages.first?.capturedAt ?? Date(),
            captureVersion: 2,
            images: storedImages,
            scanModelFilename: scanModelFilename
        )
        let metadataURL = sessionURL.appendingPathComponent("session.json")
        try encoder.encode(session).write(to: metadataURL, options: [.atomic, .completeFileProtection])
        return session
    }

    func loadSessions() -> [StoredCaptureSession] {
        guard (try? prepareRootDirectory()) != nil,
              let directories = try? fileManager.contentsOfDirectory(
                at: SessionPaths.rootURL,
                includingPropertiesForKeys: [.isDirectoryKey],
                options: [.skipsHiddenFiles]
              ) else {
            return []
        }

        return directories.compactMap { directory in
            let metadataURL = directory.appendingPathComponent("session.json")
            guard let data = try? Data(contentsOf: metadataURL) else { return nil }
            return try? decoder.decode(StoredCaptureSession.self, from: data)
        }
        .sorted { $0.createdAt > $1.createdAt }
    }

    func delete(sessionID: String) throws {
        let sessionURL = SessionPaths.rootURL.appendingPathComponent(sessionID, isDirectory: true)
        guard fileManager.fileExists(atPath: sessionURL.path) else { return }
        try fileManager.removeItem(at: sessionURL)
    }

    private func prepareRootDirectory() throws {
        try fileManager.createDirectory(at: SessionPaths.rootURL, withIntermediateDirectories: true)
        try protectAndExcludeFromBackup(SessionPaths.rootURL)
    }

    private func protectAndExcludeFromBackup(_ url: URL) throws {
        try fileManager.setAttributes([.protectionKey: FileProtectionType.complete], ofItemAtPath: url.path)
        var mutableURL = url
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try mutableURL.setResourceValues(values)
    }
}
