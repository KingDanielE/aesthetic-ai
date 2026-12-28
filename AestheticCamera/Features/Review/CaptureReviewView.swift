import SwiftUI

struct CaptureReviewView: View {
    @EnvironmentObject private var appModel: AppModel
    let sessionID: String
    let onDone: () -> Void

    @State private var showingDeleteConfirmation = false
    @State private var deleteError: String?

    private let columns = [
        GridItem(.flexible(), spacing: 10),
        GridItem(.flexible(), spacing: 10),
        GridItem(.flexible(), spacing: 10)
    ]

    var body: some View {
        ZStack {
            AppTheme.background.ignoresSafeArea()

            if let session = appModel.session(withID: sessionID) {
                ScrollView {
                    VStack(alignment: .leading, spacing: 22) {
                        summary(session)

                        if let modelURL = appModel.scanModelURL(for: session) {
                            VStack(alignment: .leading, spacing: 12) {
                                Text("3D scan")
                                    .font(.headline)
                                ScanModelPreview(url: modelURL)
                            }
                            .glassCard()
                        }

                        LazyVGrid(columns: columns, spacing: 10) {
                            ForEach(session.images) { image in
                                captureTile(image, sessionID: session.id)
                            }
                        }

                        Button("Done", action: onDone)
                            .buttonStyle(PrimaryButtonStyle())

                        Button("Delete this session", role: .destructive) {
                            showingDeleteConfirmation = true
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                    }
                    .padding(18)
                }
            } else {
                ProgressView("Loading session…")
            }
        }
        .navigationTitle("Captured images")
        .navigationBarTitleDisplayMode(.inline)
        .confirmationDialog(
            "Delete \(sessionID)?",
            isPresented: $showingDeleteConfirmation,
            titleVisibility: .visible
        ) {
            Button("Delete session", role: .destructive) {
                Task {
                    do {
                        try await appModel.delete(sessionID: sessionID)
                        onDone()
                    } catch {
                        deleteError = error.localizedDescription
                    }
                }
            }
        } message: {
            Text("All images and metadata in this session will be permanently removed from this iPhone.")
        }
        .alert("Couldn’t delete session", isPresented: Binding(
            get: { deleteError != nil },
            set: { if !$0 { deleteError = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(deleteError ?? "Please try again.")
        }
    }

    private func summary(_ session: StoredCaptureSession) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text(session.id)
                        .font(.title2.weight(.bold).monospaced())
                    Text(session.createdAt.formatted(date: .abbreviated, time: .shortened))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                ZStack {
                    Circle()
                        .fill(AppTheme.success.opacity(0.15))
                        .frame(width: 54, height: 54)
                    Image(systemName: "checkmark")
                        .font(.title3.weight(.bold))
                        .foregroundStyle(AppTheme.success)
                }
            }

            Text("\(session.images.count) separate standardized images")
                .font(.headline)
            Text(session.scanModelFilename == nil
                ? "Images are ordered from left profile to right profile. No composite or 3D model has been generated."
                : "Images are ordered from left profile to right profile. A fused STL scan is stored with this session."
            )
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .glassCard()
    }

    private func captureTile(_ image: StoredCaptureImage, sessionID: String) -> some View {
        ZStack(alignment: .bottomLeading) {
            LocalCaptureImage(url: appModel.imageURL(for: image, sessionID: sessionID))
                .frame(height: 158)
                .clipped()

            LinearGradient(
                colors: [.clear, .black.opacity(0.8)],
                startPoint: .center,
                endPoint: .bottom
            )

            VStack(alignment: .leading, spacing: 1) {
                Text("\(Int(image.targetAngle))°")
                    .font(.headline.monospacedDigit())
                Text("Q \(Int(image.quality * 100))")
                    .font(.caption2.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
            .padding(9)
        }
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(Color.white.opacity(0.1), lineWidth: 1)
        }
    }
}
