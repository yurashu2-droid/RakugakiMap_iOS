import SwiftUI

/// 夕焼けの電線の写真（WelcomePhoto。Unsplash、撮影 nichiyoshi）と、その電線の上を走る落書きの電車。
/// 座標は、写真を高さ874・幅582.67に置いたときの点。電線の位置は写真を測って決めた。
enum DuskWire {
    static let photoSize = CGSize(width: 582.667, height: 874)

    private static let samples: [CGPoint] = {
        var pen = DoodlePen(seed: 1)
        pen.draw([(0, 472), (50, 487.5), (90, 498), (150, 512), (210, 523), (270, 529), (330, 533), (390, 533), (492, 527)],
                 gap: 0, jitter: 0)
        return pen.lines[0].segments[0]
    }()

    private static let lengths: [CGFloat] = {
        var result: [CGFloat] = [0]
        for index in 1..<samples.count {
            let a = samples[index - 1]
            let b = samples[index]
            result.append(result[index - 1] + hypot(b.x - a.x, b.y - a.y))
        }
        return result
    }()

    /// 電線に沿って`distance`進み、そこから垂直に`height`だけ上がった点。端より外は、端の傾きのまま伸ばす
    static func point(along distance: CGFloat, height: CGFloat) -> CGPoint {
        var low = 1
        var high = samples.count - 1
        while low < high {
            let middle = (low + high) / 2
            if lengths[middle] < distance { low = middle + 1 } else { high = middle }
        }
        let a = samples[low - 1]
        let b = samples[low]
        let length = max(lengths[low] - lengths[low - 1], 0.001)
        let t = (distance - lengths[low - 1]) / length
        let dx = (b.x - a.x) / length
        let dy = (b.y - a.y) / length
        return CGPoint(x: a.x + (b.x - a.x) * t + dy * height,
                       y: a.y + (b.y - a.y) * t - dx * height - 3)
    }

    /// 電車。横は電線に沿った長さ、縦は電線からの高さ
    static let train: DoodleArt = {
        var pen = DoodlePen(seed: 33)
        car(&pen, at: 118, isFront: true)
        car(&pen, at: -16, isFront: false)
        pen.draw([(110, 14), (118, 14)], width: 1.2, gap: 0, jitter: 0.1)
        pen.draw([(110, 18), (114, 16), (118, 18)], width: 0.9, opacity: 0.8, gap: 0, jitter: 0.1)
        // 屋根のパンタグラフと箱、前の明かり
        pen.draw([(164, 63), (154, 74), (166, 85), (178, 74), (168, 63)], width: 1.05, straight: true, gap: 0.1)
        pen.draw([(155, 86), (177, 86)], width: 1.2, straight: true, gap: 0)
        box(&pen, 196, 62.5, 22, 5, width: 0.9, opacity: 0.8)
        pen.draw(DoodlePen.ellipse(244, 17, 2.6, 2.6, count: 8), width: 1.05, closed: true, gap: 0, jitter: 0.1)
        for beam in [[(250.0, 19.0), (264.0, 23.0)], [(251.0, 16.0), (268.0, 15.5)], [(250.0, 13.0), (263.0, 9.0)]] {
            pen.draw(beam, width: 0.8, opacity: 0.65, straight: true, gap: 0)
        }
        // いちばん前の窓から手をふる子
        pen.draw(DoodlePen.ellipse(220.5, 39, 4.8, 5.2, count: 10), width: 1.05, closed: true, gap: 0, jitter: 0.2)
        pen.draw([(215.5, 41), (218, 45.5), (223, 45.5), (225.5, 41)], width: 0.9, opacity: 0.8, gap: 0, jitter: 0.1)
        pen.draw([(226, 34), (233, 36), (237, 43), (238, 49)], width: 1.2, gap: 0, jitter: 0.2)
        pen.draw([(235.5, 50), (238, 53), (240.5, 50)], width: 0.9, opacity: 0.8, gap: 0, jitter: 0.1)
        // ねこと、うさぎ
        pen.draw([(194.5, 30), (193.5, 38), (195, 44), (197.5, 40.5), (201.5, 40.5), (204, 44), (205.5, 38), (204.5, 30)],
                 width: 1.05, gap: 0, jitter: 0.2)
        pen.draw([(136, 30), (134.5, 37), (138, 42), (142, 37), (141, 30)], width: 1.05, gap: 0, jitter: 0.2)
        pen.draw([(136.5, 42), (135.5, 52), (137.5, 43)], width: 0.9, opacity: 0.8, gap: 0, jitter: 0.1)
        pen.draw([(139.5, 42), (141.5, 52), (141, 42)], width: 0.9, opacity: 0.8, gap: 0, jitter: 0.1)
        return DoodleArt(lines: pen.lines, canvas: photoSize)
    }()

    private static func box(_ pen: inout DoodlePen, _ x: Double, _ y: Double, _ w: Double, _ h: Double,
                            width: CGFloat = 1.05, opacity: Double = 0.95, gap: Double = 0) {
        pen.draw([(x, y), (x + w, y), (x + w, y + h), (x, y + h)], width: width, opacity: opacity,
                 closed: true, straight: true, gap: gap, jitter: 0.25)
    }

    private static func car(_ pen: inout DoodlePen, at s: Double, isFront: Bool) {
        let w = 126.0
        let nose = isFront ? 3.0 : 0
        let body: [(Double, Double)] = [
            (s + 4, 9), (s, 14), (s, 50), (s + 3, 57), (s + 12, 61), (s + w / 2, 62.5), (s + w - 14, 61),
            (s + w - 5, 56), (s + w - 1 - nose * 0.7, 44), (s + w + nose, 16), (s + w - 3, 9), (s + w / 2, 8.5), (s + 4, 9)
        ]
        pen.draw(body, width: 1.4, opacity: 1, gap: 0.35)
        pen.draw([(s + 2, 55), (s + w / 2, 56), (s + w - 6, 55)], width: 0.9, opacity: 0.8)
        pen.draw([(s + 1, 24), (s + w / 2, 24), (s + w + nose, 24)], width: 0.9, opacity: 0.8)
        pen.draw([(s + 1, 20.5), (s + w / 2, 20.5), (s + w + nose, 20.5)], width: 0.8, opacity: 0.65)
        for x in [10.0, 31, 73, 94] { box(&pen, s + x, 30, 17, 19, gap: 0.2) }
        box(&pen, s + 51.5, 12, 18, 39, gap: 0.2)
        pen.draw([(s + 60.5, 12), (s + 60.5, 51)], width: 0.9, opacity: 0.8, straight: true)
        box(&pen, s + 54, 33, 4.5, 14, width: 0.8, opacity: 0.65)
        box(&pen, s + 63, 33, 4.5, 14, width: 0.8, opacity: 0.65)
        for x in [16.0, 32, 92, 108] {
            pen.draw(DoodlePen.ellipse(s + x, 4.5, 4.6, 4.6), width: 1.2, closed: true, gap: 0, jitter: 0.2)
            pen.draw(DoodlePen.ellipse(s + x, 4.5, 1.2, 1.2, count: 6), width: 0.9, opacity: 0.8, closed: true, gap: 0, jitter: 0)
        }
        pen.draw([(s + 10, 9), (s + 14, 12), (s + 34, 12), (s + 38, 9)], width: 0.9, opacity: 0.8)
        pen.draw([(s + 86, 9), (s + 90, 12), (s + 110, 12), (s + 114, 9)], width: 0.9, opacity: 0.8)
    }

    static let stars: DoodleArt = {
        var pen = DoodlePen(seed: 9)
        pen.star(286, 318, 4.5)
        pen.star(134, 356, 3.5)
        pen.star(208, 330, 3)
        pen.star(322, 250, 3.5)
        pen.star(390, 560, 3.5)
        return DoodleArt(lines: pen.lines, canvas: photoSize)
    }()
}

/// 電線に沿わせた電車の線。`travel`を動かすと、電線の曲がりに合わせて走る
struct DuskTrainShape: Shape {
    let line: DoodleLine
    var travel: CGFloat

    var animatableData: CGFloat {
        get { travel }
        set { travel = newValue }
    }

    func path(in rect: CGRect) -> Path {
        let scale = rect.width / DuskWire.photoSize.width
        let size: CGFloat = 1.28
        var path = Path()
        for segment in line.segments {
            path.addLines(segment.map { DuskWire.point(along: $0.x * size + 31 + travel, height: $0.y * size) })
        }
        return path
            .applying(CGAffineTransform(scaleX: scale, y: scale))
            .strokedPath(StrokeStyle(lineWidth: line.width * scale, lineCap: .round, lineJoin: .round))
    }
}

/// 最初の画面の背景。写真を画面いっぱいに敷き、電車が左から走ってきて、少し行きすぎてから止まる
struct DuskWireScene: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var travel: CGFloat = -430
    @State private var starProgress: CGFloat = 0

    var body: some View {
        DuskPhoto {
            DoodleView(art: DuskWire.stars, progress: starProgress)
            ForEach(DuskWire.train.lines.indices, id: \.self) { index in
                DuskTrainShape(line: DuskWire.train.lines[index], travel: travel)
                    .fill(Color.white.opacity(DuskWire.train.lines[index].opacity))
            }
        }
        .onAppear {
            guard travel != 0 else { return }
            if reduceMotion {
                travel = 0
                starProgress = 1
            } else {
                withAnimation(.spring(response: 1.9, dampingFraction: 0.8).delay(0.25)) { travel = 0 }
                withAnimation(.easeOut(duration: 1.2).delay(1.5)) { starProgress = 1 }
            }
        }
    }
}

/// 写真を画面いっぱいに敷き、同じ座標で落書きを重ねる枠。時計の帯の裏まで広げる
struct DuskPhoto<Overlay: View>: View {
    @ViewBuilder let overlay: Overlay

    var body: some View {
        GeometryReader { proxy in
            let photo = DuskWire.photoSize
            let scale = max(proxy.size.width / photo.width, proxy.size.height / photo.height)
            let width = photo.width * scale
            let height = photo.height * scale
            ZStack {
                Image("WelcomePhoto")
                    .resizable()
                overlay
            }
            .frame(width: width, height: height)
            .offset(x: (proxy.size.width - width) / 2, y: (proxy.size.height - height) / 2)
        }
        .clipped()
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }
}

/// ログインや新規登録の背景。同じ写真をぼかして暗くし、入力欄を読みやすくする
struct DuskFormBackdrop: View {
    var body: some View {
        DuskPhoto {
            Color(red: 0.10, green: 0.07, blue: 0.16).opacity(0.62)
        }
        .blur(radius: 14)
        .background(Color(red: 0.16, green: 0.09, blue: 0.2).ignoresSafeArea())
    }
}
