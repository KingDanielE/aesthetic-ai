import SwiftUI

struct GuidedCaptureView: View {
    @EnvironmentObject private var appModel: AppModel
    @Environment(\.dismiss) private var dismiss

    let sessionID: String
    let onReview: (String) -> Void

    @StateObject private var controller = FaceCaptureController()
    @State private var isSaving = false
    @State private var saveError: String?

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            ARFaceCameraView(controller: controller)
                .ignoresSafeArea()

            LinearGradient(
                colors: [.black.opacity(0.64), .clear, .black.opacity(0.82)],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()

            FaceGuideOverlay(phase: controller.phase)

            VStack(spacing: 16) {
                topBar
                Spacer()
                statusPanel
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 12)
        }
        .navigationBarBackButtonHidden(controller.phase == .capturing)
        .toolbar(.hidden, for: .navigationBar)
        .alert("Couldn’t save the session", isPresented: Binding(
            get: { saveError != nil },
            set: { if !$0 { saveError = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(saveError ?? "Please try again.")
        }
        .onDisappear {
            controller.stop()
        }
    }

    private var topBar: some View {
        HStack {
            Button {
                dismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.headline)
                    .frame(width: 42, height: 42)
                    .background(.ultraThinMaterial, in: Circle())
            }
            .disabled(controller.phase == .capturing)

            Spacer()

            VStack(spacing: 2) {
                Text(sessionID)
                    .font(.caption.weight(.bold))
                    .tracking(1)
                Label("ON DEVICE", systemImage: "lock.fill")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(AppTheme.success)
            }

            Spacer()

            Color.clear.frame(width: 42, height: 42)
        }
    }

    private var statusPanel: some View {
        VStack(spacing: 16) {
            VStack(spacing: 6) {
                Text(controller.guidance)
                    .font(.headline)
                    .multilineTextAlignment(.center)
                    .contentTransition(.numericText())

                if controller.phase == .capturing || controller.phase == .complete {
                    Text("\(controller.completedTargets.count) of \(controller.requirements.targetAngles.count) angles")
                        .font(.subheadline.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
            }

            AngleCoverageView(
                completedTargets: controller.completedTargets,
                currentAngle: controller.currentAngle
            )

            if controller.phase == .capturing {
                HStack(spacing: 8) {
                    metric("ANGLE", "\(Int(controller.currentAngle.rounded()))°")
                    metric("DISTANCE", "\(Int(controller.currentDistance * 100)) cm")
                    metric("LEVEL", "\(Int(controller.currentElevation.rounded()))°")
                }
            }

            scanControl
            actionButton
        }
        .glassCard()
        .padding(.bottom, 6)
    }

    @ViewBuilder
    private var scanControl: some View {
        switch controller.scanPhase {
        case .idle:
            if controller.phase == .ready || controller.phase == .capturing || controller.phase == .complete {
                Button {
                    controller.beginScan()
                } label: {
                    Label("Start 3D scan", systemImage: "viewfinder")
                }
                .buttonStyle(SecondaryButtonStyle())
            }

        case .scanning:
            VStack(spacing: 10) {
                Text("\(controller.scanFrameCount) depth frames fused")
                    .font(.subheadline.monospacedDigit())
                    .foregroundStyle(.secondary)

                Button {
                    controller.finishScan(sessionID: sessionID)
                } label: {
                    Label("Finish 3D scan", systemImage: "cube")
                }
                .buttonStyle(SecondaryButtonStyle())
            }

        case .complete:
            Label("3D scan ready", systemImage: "cube.fill")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(AppTheme.success)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 11)
                .background(AppTheme.surface)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

        case let .failed(message):
            Text(message)
                .font(.subheadline)
                .foregroundStyle(AppTheme.danger)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 11)
                .background(AppTheme.surface)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
    }

    @ViewBuilder
    private var actionButton: some View {
        switch controller.phase {
        case .ready:
            Button("Capture 180°") {
                controller.beginCapture()
            }
            .buttonStyle(PrimaryButtonStyle())

        case .complete:
            Button {
                persistAndReview()
            } label: {
                if isSaving {
                    ProgressView()
                        .tint(.black)
                } else {
                    Text("Review images")
                }
            }
            .buttonStyle(PrimaryButtonStyle())
            .disabled(isSaving || controller.scanPhase == .scanning)

        case .unsupported:
            Text("A recent Face ID iPhone is required.")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(AppTheme.danger)

        case let .failed(message):
            Text(message)
                .font(.subheadline)
                .foregroundStyle(AppTheme.danger)

        case .positioning:
            Text("Capture unlocks when position is correct")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 13)
                .background(AppTheme.surface)
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))

        case .capturing:
            EmptyView()
        }
    }

    private func metric(_ title: String, _ value: String) -> some View {
        VStack(spacing: 3) {
            Text(value)
                .font(.subheadline.weight(.bold).monospacedDigit())
            Text(title)
                .font(.system(size: 9, weight: .bold))
                .tracking(0.8)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
        .background(AppTheme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private func persistAndReview() {
        isSaving = true
        Task {
            do {
                let scanModelURL: URL?
                if case let .complete(url) = controller.scanPhase {
                    scanModelURL = url
                } else {
                    scanModelURL = nil
                }
                try await appModel.persist(
                    sessionID: sessionID,
                    frames: controller.capturedFrames,
                    scanModelURL: scanModelURL
                )
                onReview(sessionID)
            } catch {
                saveError = error.localizedDescription
                isSaving = false
            }
        }
    }
}
