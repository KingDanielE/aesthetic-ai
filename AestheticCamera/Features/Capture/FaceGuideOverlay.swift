import SwiftUI

struct FaceGuideOverlay: View {
    let phase: CapturePhase

    var body: some View {
        GeometryReader { proxy in
            let guideWidth = min(proxy.size.width * 0.66, 290)
            let guideHeight = guideWidth * 1.35

            ZStack {
                Color.black.opacity(0.18)
                    .mask {
                        Rectangle()
                            .overlay {
                                Ellipse()
                                    .frame(width: guideWidth, height: guideHeight)
                                    .blendMode(.destinationOut)
                            }
                            .compositingGroup()
                    }

                Ellipse()
                    .stroke(
                        guideColor,
                        style: StrokeStyle(lineWidth: 3, dash: phase == .capturing ? [10, 6] : [])
                    )
                    .frame(width: guideWidth, height: guideHeight)
                    .shadow(color: guideColor.opacity(0.55), radius: 12)

                HStack {
                    edgeMarker(rotation: 180)
                    Spacer()
                    edgeMarker(rotation: 0)
                }
                .frame(width: guideWidth + 44)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .offset(y: -45)
        }
        .allowsHitTesting(false)
    }

    private var guideColor: Color {
        switch phase {
        case .ready, .complete:
            AppTheme.success
        case .capturing:
            AppTheme.accent
        case .unsupported, .failed:
            AppTheme.danger
        case .positioning:
            AppTheme.warning
        }
    }

    private func edgeMarker(rotation: Double) -> some View {
        Image(systemName: "chevron.right")
            .font(.headline.weight(.bold))
            .foregroundStyle(guideColor)
            .rotationEffect(.degrees(rotation))
    }
}
