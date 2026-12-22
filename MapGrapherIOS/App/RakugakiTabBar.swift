import SwiftUI

/// 下のタブ。画面の端から浮かせた角丸の板にのせ、選んでいるタブを手描きの朱の輪で囲む。
/// 標準のタブバーでは輪を置けないため自前で描く。XCUITestは`tab.<名前>`の識別子と選択状態で取得する。
struct RakugakiTabBar: View {
    /// 板と、その下のすき間を合わせた高さ
    static let height: CGFloat = 74

    @Binding var selection: AppRoute.Tab

    var body: some View {
        HStack(spacing: 0) {
            ForEach(AppRoute.Tab.allCases, id: \.self) { tab in
                item(tab)
            }
        }
        .padding(.horizontal, AppSpacing.xSmall)
        .frame(height: 68)
        // 影は板にだけ付ける（全体に付けると、文字のまわりまでにじむ）
        .background {
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .fill(AppColors.surface)
                .shadow(color: .black.opacity(0.13), radius: 14, y: 4)
        }
        .padding(.horizontal, 12)
        .padding(.bottom, 6)
    }

    private func item(_ tab: AppRoute.Tab) -> some View {
        let selected = selection == tab
        return Button {
            selection = tab
        } label: {
            VStack(spacing: 3) {
                Image(systemName: tab.symbol)
                    .font(.system(size: 20, weight: .medium))
                    .frame(height: 24)
                Text(tab.title)
                    .font(.caption2.weight(selected ? .bold : .medium))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .foregroundStyle(selected ? AppColors.ink : AppColors.muted)
            .frame(maxWidth: .infinity, minHeight: 60)
            .background {
                if selected { SelectionRing() }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("tab.\(tab.rawValue)")
        .accessibilityLabel(Text(tab.title))
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

/// 選んだ瞬間に、ひと筆でくるっと描かれる輪
private struct SelectionRing: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var progress: CGFloat = 0

    var body: some View {
        DoodleView(art: DoodleArts.ring, color: AppColors.shu, progress: progress)
            .frame(width: 82, height: 60)
            .onAppear {
                if reduceMotion {
                    progress = 1
                } else {
                    withAnimation(.easeInOut(duration: 0.42)) { progress = 1 }
                }
            }
    }
}

extension AppRoute.Tab {
    @MainActor
    var title: LocalizedStringKey {
        switch self {
        case .today: AppStrings.today
        case .groups: AppStrings.groups
        case .map: AppStrings.map
        case .notifications: AppStrings.notifications
        case .profile: AppStrings.profile
        }
    }

    var symbol: String {
        switch self {
        case .today: "house"
        case .groups: "person.2"
        case .map: "map"
        case .notifications: "bell"
        case .profile: "person"
        }
    }
}
