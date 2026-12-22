import SwiftUI

@MainActor
struct DrawingToolbar: View {
    let onSkip: () -> Void
    let onContinue: () -> Void
    let isEnabled: Bool

    var body: some View {
        HStack(spacing: AppSpacing.medium) {
            Button("posting.drawing.skip", action: onSkip)
                .font(.subheadline.weight(.bold))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .frame(minHeight: 44)
                .disabled(!isEnabled)
                .accessibilityIdentifier("posting.drawing.skip")

            Button {
                onContinue()
            } label: {
                Label("posting.drawing.continue", systemImage: "checkmark")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(RakugakiPrimaryButtonStyle())
            .disabled(!isEnabled)
            .accessibilityIdentifier("posting.drawing.continue")
        }
    }
}
