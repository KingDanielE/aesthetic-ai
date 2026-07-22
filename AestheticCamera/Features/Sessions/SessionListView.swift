import SwiftUI

struct SessionListView: View {
    @EnvironmentObject private var appModel: AppModel
    let onOpenSession: (String) -> Void

    var body: some View {
        ZStack {
            AppTheme.background.ignoresSafeArea()

            if appModel.isLoading {
                ProgressView("Loading sessions…")
            } else if appModel.sessions.isEmpty {
                ContentUnavailableView(
                    "No captures yet",
                    systemImage: "camera.viewfinder",
                    description: Text("Completed anonymous sessions will appear here.")
                )
            } else {
                ScrollView {
                    LazyVStack(spacing: 12) {
                        ForEach(appModel.sessions) { session in
                            Button {
                                onOpenSession(session.id)
                            } label: {
                                sessionRow(session)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(18)
                }
            }
        }
        .navigationTitle("Sessions")
        .navigationBarTitleDisplayMode(.large)
    }

    private func sessionRow(_ session: StoredCaptureSession) -> some View {
        HStack(spacing: 14) {
            if let firstImage = session.images.first {
                LocalCaptureImage(url: appModel.imageURL(for: firstImage, sessionID: session.id))
                    .frame(width: 82, height: 96)
                    .clipped()
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            }

            VStack(alignment: .leading, spacing: 7) {
                Text(session.id)
                    .font(.headline.monospaced())
                Text(session.createdAt.formatted(date: .abbreviated, time: .shortened))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Label(session.progressLabel, systemImage: "checkmark.circle.fill")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(AppTheme.success)
            }

            Spacer()
            Image(systemName: "chevron.right")
                .foregroundStyle(.secondary)
        }
        .glassCard()
    }
}
