import AestheticCameraCore
import SwiftUI

struct AngleCoverageView: View {
    let completedTargets: Set<Double>
    let currentAngle: Double

    private let targets = CaptureRequirements.standard180.targetAngles

    var body: some View {
        VStack(spacing: 8) {
            HStack(spacing: 4) {
                ForEach(targets, id: \.self) { target in
                    Capsule()
                        .fill(color(for: target))
                        .frame(height: height(for: target))
                        .animation(.easeOut(duration: 0.2), value: completedTargets)
                }
            }
            .frame(height: 24, alignment: .bottom)

            HStack {
                Text("LEFT")
                Spacer()
                Text("FRONT")
                Spacer()
                Text("RIGHT")
            }
            .font(.caption2.weight(.bold))
            .tracking(1.3)
            .foregroundStyle(.secondary)
        }
    }

    private func color(for target: Double) -> Color {
        if completedTargets.contains(target) {
            return AppTheme.success
        }

        if abs(target - currentAngle) < 5 {
            return AppTheme.accent
        }

        return Color.white.opacity(0.18)
    }

    private func height(for target: Double) -> CGFloat {
        abs(target - currentAngle) < 5 ? 24 : 15
    }
}
