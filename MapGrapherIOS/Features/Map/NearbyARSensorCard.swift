import SwiftUI

/// 地図に出す「ARの気配メーター」。墨の細長い札に、向きの矢印・ひとこと・4本の強さを並べる。
/// 見られる距離に入ると、同じ札の右に「カメラを向ける」が出る。
/// 近くにARがないときは、呼び出し側でこの札ごと出さない。
struct NearbyARSensorCard: View {
    /// 1〜4。4がいちばん近い
    let strength: Int
    /// 画面の上を0度とした、ARのある向き。分からないときはnil
    let arrowDegrees: Double?
    /// 見られる距離に入ったときの操作。入っていなければnil
    let onOpen: (() -> Void)?

    private var canOpen: Bool { onOpen != nil }

    var body: some View {
        HStack(spacing: AppSpacing.medium) {
            HStack(spacing: 10) {
                direction
                Text(label)
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                bars
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text("ARの気配"))
            .accessibilityValue(Text(spokenValue))
            .accessibilityIdentifier("map.ar-sensor")

            if let onOpen {
                Button("カメラを向ける", action: onOpen)
                    .buttonStyle(SensorOpenButtonStyle())
                    .accessibilityIdentifier("map.ar-sensor.open")
                    .transition(.scale(scale: 0.7, anchor: .leading).combined(with: .opacity))
            }
        }
        .padding(.leading, AppSpacing.large)
        .padding(.trailing, canOpen ? 6 : AppSpacing.large)
        .frame(height: 54)
        .background {
            Capsule().fill(AppColors.onAccent)
                .shadow(color: .black.opacity(0.25), radius: 10, y: 5)
        }
        .animation(.spring(response: 0.35, dampingFraction: 0.65), value: canOpen)
    }

    /// 向きが分かるときは矢印、分からないときは小さな点
    @ViewBuilder
    private var direction: some View {
        if let arrowDegrees {
            Image(systemName: "location.north")
                .font(.system(size: 17, weight: .bold))
                .foregroundStyle(.white)
                .rotationEffect(.degrees(arrowDegrees))
                .animation(.easeOut(duration: 0.2), value: arrowDegrees)
                .frame(width: 24, height: 24)
        } else {
            Circle()
                .strokeBorder(Color.white, lineWidth: 2)
                .frame(width: 10, height: 10)
                .frame(width: 24, height: 24)
        }
    }

    /// 強さの4本。右へ行くほど背が高い。
    /// 4本ぜんぶが点くのは「見られる距離」に入ったときだけにして、ボタンが出ることと意味をそろえる。
    /// 見られる距離はARごとに違う（解放半径）ので、近さの段階だけでは4本目を点けない。
    private var bars: some View {
        let lit = canOpen ? 4 : min(strength, 3)
        return HStack(alignment: .bottom, spacing: 3) {
            ForEach(1...4, id: \.self) { step in
                Capsule()
                    .fill(Color.white.opacity(step <= lit ? 1 : 0.28))
                    .frame(width: 3, height: CGFloat(4 + step * 4))
            }
        }
        .frame(height: 20, alignment: .bottom)
    }

    private var label: String {
        if canOpen { return "なにか、いる" }
        switch strength {
        case 4: return "すぐそこ"
        case 3: return "かなり近い"
        case 2: return "近づいてきた"
        default: return "なにかの気配"
        }
    }

    /// 読み上げ用。ひとことに、向きを言葉で足す
    private var spokenValue: String {
        guard let arrowDegrees else { return label }
        var relative = arrowDegrees.truncatingRemainder(dividingBy: 360)
        if relative > 180 { relative -= 360 }
        if relative < -180 { relative += 360 }
        let amount = Int(abs(relative).rounded())
        if amount <= 15 { return "\(label)。正面のあたり" }
        return "\(label)。\(relative > 0 ? "右" : "左")へ約\(amount)度"
    }
}

private struct SensorOpenButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.subheadline.weight(.bold))
            .foregroundStyle(AppColors.onAccent)
            .padding(.horizontal, AppSpacing.large)
            .frame(minHeight: 44)
            .background(AppColors.shu, in: Capsule())
            .contentShape(Capsule())
            .scaleEffect(configuration.isPressed ? 0.95 : 1)
            .animation(.spring(response: 0.25, dampingFraction: 0.6), value: configuration.isPressed)
    }
}
