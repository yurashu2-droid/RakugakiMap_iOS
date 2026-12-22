import SwiftUI

/// 脇役のボタン。主ボタン（朱・縁つき）の隣に置いても重さがそろうよう、高さと角丸を合わせる
struct RakugakiSecondaryButtonStyle: ButtonStyle {
    enum Kind {
        /// 淡い藤の面。2番目に押してほしいボタン
        case tinted
        /// 白い面に細い線
        case outlined
        /// 写真の上に置く、すりガラスの面。文字は白
        case glass
    }

    private let kind: Kind
    private let isCompact: Bool
    @Environment(\.isEnabled) private var isEnabled

    init(kind: Kind = .tinted, isCompact: Bool = false) {
        self.kind = kind
        self.isCompact = isCompact
    }

    func makeBody(configuration: Configuration) -> some View {
        let pressed = configuration.isPressed
        return configuration.label
            .font(isCompact ? .subheadline.weight(.bold) : .headline.weight(.bold))
            .foregroundStyle(textColor(isDestructive: configuration.role == .destructive))
            .padding(.horizontal, isCompact ? AppSpacing.large : AppSpacing.xLarge)
            .frame(minHeight: isCompact ? 44 : 52)
            .background { surface }
            .opacity(isEnabled ? 1 : 0.5)
            .contentShape(Capsule())
            .scaleEffect(pressed ? 0.97 : 1)
            .animation(pressed ? .easeOut(duration: 0.09) : .spring(response: 0.3, dampingFraction: 0.55),
                       value: pressed)
    }

    private func textColor(isDestructive: Bool) -> Color {
        if kind == .glass { return .white }
        return isDestructive ? AppColors.shuEdge : AppColors.ink
    }

    @ViewBuilder
    private var surface: some View {
        switch kind {
        case .tinted:
            Capsule().fill(AppColors.fujiTint)
        case .outlined:
            Capsule().fill(AppColors.surface)
                .overlay { Capsule().strokeBorder(AppColors.outline, lineWidth: 1.5) }
        case .glass:
            GlassSurface(shape: Capsule())
        }
    }
}

/// 写真の上の主役のボタン。白い面に墨の文字で、写真の色をじゃましない
struct RakugakiPaperButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        let pressed = configuration.isPressed
        return configuration.label
            .font(.headline.weight(.bold))
            .foregroundStyle(AppColors.onAccent)
            .padding(.horizontal, AppSpacing.xLarge)
            .frame(minHeight: 54)
            .background { Capsule().fill(AppColors.photoPaper) }
            .opacity(isEnabled ? 1 : 0.55)
            .contentShape(Capsule())
            .scaleEffect(pressed ? 0.97 : 1)
            .animation(pressed ? .easeOut(duration: 0.09) : .spring(response: 0.3, dampingFraction: 0.55),
                       value: pressed)
    }
}

/// 丸いアイコンのボタン。地図や写真の上に置く
struct RakugakiCircleButtonStyle: ButtonStyle {
    enum Kind {
        /// 白い面。地図の上
        case paper
        /// すりガラス。写真の上
        case glass
        /// 朱の面。送る・足すなど、欄の横の主役
        case accent
    }

    private let kind: Kind
    private let isOn: Bool
    private let size: CGFloat
    @Environment(\.isEnabled) private var isEnabled

    init(kind: Kind = .paper, isOn: Bool = false, size: CGFloat = 48) {
        self.kind = kind
        self.isOn = isOn
        self.size = size
    }

    func makeBody(configuration: Configuration) -> some View {
        let pressed = configuration.isPressed
        return configuration.label
            .labelStyle(.iconOnly)
            .font(.system(size: size * 0.4, weight: .semibold))
            .foregroundStyle(foreground)
            .frame(width: size, height: size)
            .background { surface }
            .opacity(isEnabled ? 1 : 0.5)
            .contentShape(Circle())
            .scaleEffect(pressed ? 0.92 : 1)
            .animation(pressed ? .easeOut(duration: 0.09) : .spring(response: 0.3, dampingFraction: 0.5),
                       value: pressed)
    }

    private var foreground: Color {
        switch kind {
        case .paper: isOn ? AppColors.onAccent : AppColors.ink
        case .glass: .white
        case .accent: AppColors.onAccent
        }
    }

    @ViewBuilder
    private var surface: some View {
        switch kind {
        case .paper:
            // 影は面にだけ付ける。文字や絵にまで付くと、まわりがにじんで汚く見える
            Circle().fill(isOn ? AppColors.shu : AppColors.surface)
                .shadow(color: .black.opacity(0.14), radius: 8, y: 3)
        case .glass:
            GlassSurface(shape: Circle())
        case .accent:
            Circle().fill(AppColors.shu)
        }
    }
}

/// 写真の上に置く、すりガラスの面
struct GlassSurface<Surface: InsettableShape>: View {
    let shape: Surface

    var body: some View {
        shape.fill(.ultraThinMaterial)
            .environment(\.colorScheme, .dark)
            .overlay { shape.strokeBorder(Color.white.opacity(0.28), lineWidth: 0.8) }
    }
}

extension View {
    /// 入力欄の見た目。白い面・角丸16・細い線。打っている間は藤の線にする。
    /// 識別子や読み上げラベルを付けたあと、最後に付ける
    func rakugakiField() -> some View {
        modifier(RakugakiFieldModifier())
    }

    /// 入力欄の上に見出しを付ける
    func fieldTitle(_ title: LocalizedStringKey) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.subheadline.weight(.bold))
                .foregroundStyle(AppColors.ink)
                .accessibilityHidden(true)
            self
        }
    }

    /// 一覧の1件の面。線で囲まず、白い面をやわらかい影で浮かせる
    func rakugakiCard(cornerRadius: CGFloat = 22) -> some View {
        background {
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .fill(AppColors.surface)
                .shadow(color: .black.opacity(0.07), radius: 10, y: 4)
        }
    }

    /// 標準の入力フォームの灰色の地を、ほかの画面と同じ地の色にする
    func rakugakiForm() -> some View {
        scrollContentBackground(.hidden)
            .background(AppColors.paper.ignoresSafeArea())
    }
}

private struct RakugakiFieldModifier: ViewModifier {
    @FocusState private var isFocused: Bool

    func body(content: Content) -> some View {
        content
            .focused($isFocused)
            .padding(.horizontal, AppSpacing.large)
            .frame(minHeight: 52)
            .background(AppColors.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(isFocused ? AppColors.fuji : AppColors.outline, lineWidth: isFocused ? 2.5 : 1.5)
                    .allowsHitTesting(false)
            }
            .animation(.easeOut(duration: 0.15), value: isFocused)
    }
}
