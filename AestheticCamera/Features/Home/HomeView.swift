import SwiftUI

struct HomeView: View {
    let onNewCapture: () -> Void
    let onOpenSessions: () -> Void

    var body: some View {
        ZStack {
            AppTheme.background.ignoresSafeArea()

            Circle()
                .fill(AppTheme.accent.opacity(0.16))
                .frame(width: 360, height: 360)
                .blur(radius: 70)
                .offset(x: 150, y: -310)

            ScrollView {
                VStack(alignment: .leading, spacing: 32) {
                    brand
                    hero
                    actions
                    privacyNote
                }
                .padding(.horizontal, 22)
                .padding(.vertical, 18)
            }
        }
        .toolbar(.hidden, for: .navigationBar)
    }

    private var brand: some View {
        HStack(spacing: 11) {
            Image(systemName: "camera.aperture")
                .font(.title2.weight(.semibold))
                .foregroundStyle(AppTheme.accent)
            Text("AESTHETIC CAMERA")
                .font(.caption.weight(.bold))
                .tracking(2.2)
        }
    }

    private var hero: some View {
        VStack(alignment: .leading, spacing: 18) {
            ZStack {
                RoundedRectangle(cornerRadius: 46, style: .continuous)
                    .stroke(AppTheme.accent.opacity(0.28), lineWidth: 1)
                    .frame(height: 310)

                Ellipse()
                    .stroke(
                        AngularGradient(
                            colors: [AppTheme.accent.opacity(0.15), AppTheme.accent, AppTheme.accent.opacity(0.15)],
                            center: .center
                        ),
                        style: StrokeStyle(lineWidth: 3, dash: [8, 8])
                    )
                    .frame(width: 176, height: 238)

                Image(systemName: "face.smiling.inverse")
                    .font(.system(size: 82, weight: .ultraLight))
                    .foregroundStyle(.white.opacity(0.74))
            }

            Text("A complete facial view, guided in real time.")
                .font(.system(size: 38, weight: .bold, design: .rounded))
                .tracking(-1.1)

            Text("Move your iPhone around your face. The app checks every angle and saves a standardized image sequence.")
                .font(.body)
                .foregroundStyle(.secondary)
                .lineSpacing(4)
        }
    }

    private var actions: some View {
        VStack(spacing: 14) {
            Button(action: onNewCapture) {
                Label("Start new capture", systemImage: "viewfinder")
            }
            .buttonStyle(PrimaryButtonStyle())

            Button(action: onOpenSessions) {
                Label("Previous sessions", systemImage: "square.stack.3d.up")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
                    .background(AppTheme.surface)
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            }
        }
    }

    private var privacyNote: some View {
        Label("Images stay encrypted on this iPhone.", systemImage: "lock.shield")
            .font(.footnote.weight(.medium))
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, alignment: .center)
            .padding(.bottom, 10)
    }
}
