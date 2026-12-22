import SwiftUI

struct PrototypeNotice: View {
    let message: LocalizedStringKey

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(AppStrings.prototypeBadge)
                .font(.caption2.weight(.heavy))
                .foregroundStyle(AppColors.onAccent)
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(AppColors.yellow, in: Capsule())
                .fixedSize()
            Text(message)
                .font(.caption)
                .foregroundStyle(AppColors.muted)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

struct PrototypePlaceholderCard: View {
    let title: LocalizedStringKey
    let detail: LocalizedStringKey

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.headline)
                .foregroundStyle(AppColors.ink)
            Text(detail)
                .font(.body)
                .foregroundStyle(AppColors.ink.opacity(0.76))
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(18)
        .background(AppColors.paper.opacity(0.9), in: RoundedRectangle(cornerRadius: 20))
        .overlay {
            RoundedRectangle(cornerRadius: 20)
                .stroke(AppColors.ink.opacity(0.12), lineWidth: 1)
        }
    }
}

struct PrimaryActionButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(AppColors.paper)
            .frame(maxWidth: .infinity, minHeight: 48)
            .padding(.horizontal, 18)
            .background(
                AppColors.coral.opacity(configuration.isPressed ? 0.78 : 1),
                in: Capsule()
            )
    }
}
