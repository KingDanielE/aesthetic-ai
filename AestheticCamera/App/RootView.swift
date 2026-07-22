import SwiftUI

struct RootView: View {
    @State private var path: [AppRoute] = []

    var body: some View {
        NavigationStack(path: $path) {
            HomeView(
                onNewCapture: { path.append(.preparation) },
                onOpenSessions: { path.append(.sessions) }
            )
            .navigationDestination(for: AppRoute.self) { route in
                switch route {
                case .preparation:
                    PreparationView { sessionID in
                        path.append(.capture(sessionID: sessionID))
                    }
                case let .capture(sessionID):
                    GuidedCaptureView(sessionID: sessionID) { completedID in
                        path.append(.review(sessionID: completedID))
                    }
                case let .review(sessionID):
                    CaptureReviewView(sessionID: sessionID) {
                        path = []
                    }
                case .sessions:
                    SessionListView { sessionID in
                        path.append(.review(sessionID: sessionID))
                    }
                }
            }
        }
        .tint(AppTheme.accent)
    }
}
