import SwiftUI

struct PreparationView: View {
    @EnvironmentObject private var appModel: AppModel
    let onStart: (String) -> Void

    private let steps: [(String, String, String)] = [
        ("person.crop.circle", "Keep a neutral expression", "Relax your face, keep your eyes open, and look toward the screen."),
        ("eyeglasses", "Remove obstructions", "Take off glasses and move hair away from your cheeks and jawline."),
        ("sun.max", "Use even light", "Face a soft light source. Avoid direct sun and strong shadows."),
        ("iphone.gen3.radiowaves.left.and.right", "Move the phone", "Keep your head still and move the iPhone slowly at eye level.")
    ]

    var body: some View {
        ZStack {
            AppTheme.background.ignoresSafeArea()

            ScrollView {
                VStack(alignment: .leading, spacing: 26) {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Prepare for capture")
                            .font(.system(size: 34, weight: .bold, design: .rounded))
                        Text("About 20 seconds · 19 angles · front camera")
                            .foregroundStyle(.secondary)
                    }

                    VStack(spacing: 12) {
                        ForEach(Array(steps.enumerated()), id: \.offset) { index, step in
                            HStack(alignment: .top, spacing: 15) {
                                ZStack {
                                    Circle()
                                        .fill(AppTheme.accent.opacity(0.13))
                                        .frame(width: 46, height: 46)
                                    Image(systemName: step.0)
                                        .foregroundStyle(AppTheme.accent)
                                }

                                VStack(alignment: .leading, spacing: 5) {
                                    Text("\(index + 1). \(step.1)")
                                        .font(.headline)
                                    Text(step.2)
                                        .font(.subheadline)
                                        .foregroundStyle(.secondary)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                                Spacer(minLength: 0)
                            }
                            .glassCard()
                        }
                    }

                    VStack(alignment: .leading, spacing: 9) {
                        Label("Anonymous by design", systemImage: "person.crop.circle.badge.checkmark")
                            .font(.headline)
                        Text("This prototype uses a random session number. It does not ask for a name, email, or patient identifier.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    .glassCard()

                    Button {
                        onStart(appModel.makeAnonymousSessionID())
                    } label: {
                        Text("I’m ready")
                    }
                    .buttonStyle(PrimaryButtonStyle())
                }
                .padding(22)
            }
        }
        .navigationTitle("Preparation")
        .navigationBarTitleDisplayMode(.inline)
    }
}
