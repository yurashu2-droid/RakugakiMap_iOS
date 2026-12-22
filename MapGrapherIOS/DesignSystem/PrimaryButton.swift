import SwiftUI

struct PrimaryButton<Label: View>: View {
    let isLoading: Bool
    let action: () -> Void
    private let label: Label

    init(
        isLoading: Bool = false,
        action: @escaping () -> Void,
        @ViewBuilder label: () -> Label
    ) {
        self.isLoading = isLoading
        self.action = action
        self.label = label()
    }

    var body: some View {
        Button(action: action) {
            Group {
                if isLoading {
                    ProgressView()
                        .tint(AppColors.ink)
                        .accessibilityLabel(Text("state.loading"))
                } else {
                    label
                }
            }
            .frame(maxWidth: .infinity)
        }
        // 案Aの主ボタン（明るい朱の面と、下に見える縁）
        .buttonStyle(RakugakiPrimaryButtonStyle())
        .disabled(isLoading)
        .accessibilityAddTraits(isLoading ? .isStaticText : [])
    }
}

