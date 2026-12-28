import Combine
import Foundation

@MainActor
final class AppModel: ObservableObject {
    @Published private(set) var sessions: [StoredCaptureSession] = []
    @Published private(set) var isLoading = true

    private let repository = SessionRepository()

    init() {
        Task {
            await reloadSessions()
        }
    }

    func makeAnonymousSessionID() -> String {
        "AC-\(UUID().uuidString.prefix(8).uppercased())"
    }

    func persist(sessionID: String, frames: [CapturedFrame], scanModelURL: URL?) async throws {
        let session = try await repository.persist(
            sessionID: sessionID,
            frames: frames,
            scanModelURL: scanModelURL
        )
        sessions.removeAll { $0.id == session.id }
        sessions.insert(session, at: 0)
    }

    func delete(sessionID: String) async throws {
        try await repository.delete(sessionID: sessionID)
        sessions.removeAll { $0.id == sessionID }
    }

    func session(withID id: String) -> StoredCaptureSession? {
        sessions.first { $0.id == id }
    }

    func imageURL(for image: StoredCaptureImage, sessionID: String) -> URL {
        SessionPaths.rootURL
            .appendingPathComponent(sessionID, isDirectory: true)
            .appendingPathComponent(image.filename)
    }

    func scanModelURL(for session: StoredCaptureSession) -> URL? {
        guard let filename = session.scanModelFilename else { return nil }
        return SessionPaths.rootURL
            .appendingPathComponent(session.id, isDirectory: true)
            .appendingPathComponent(filename)
    }

    private func reloadSessions() async {
        sessions = await repository.loadSessions()
        isLoading = false
    }
}
