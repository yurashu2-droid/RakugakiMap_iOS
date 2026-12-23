import SwiftUI

/// 細いペンで引いた線。滑らかにした点の列で、途切れた所で分かれている
struct DoodleLine: Sendable {
    let segments: [[CGPoint]]
    let width: CGFloat
    let opacity: Double
    /// 途切れた所で分かれた1本ごとの、震えの強さ
    let trembles: [CGFloat]

    init(segments: [[CGPoint]], width: CGFloat, opacity: Double) {
        self.segments = segments
        self.width = width
        self.opacity = opacity
        trembles = segments.map(DoodleTremble.strength(of:))
    }
}

/// 手描きのアニメのような、線の震え。同じ絵を1枚ずつ描き直したように、少しずつ違う線にする。
/// `seed`（どの線か）と`redraw`（何枚目か）が同じなら、同じ線になる
struct DoodleTremble: Sendable {
    /// 1秒に描き直す枚数
    static let redrawsPerSecond: Double = 8

    private let wobble: Double
    private let phases: [Double]
    private let shiftX: Double
    private let shiftY: Double

    init(seed: Int, redraw: Int, strength: CGFloat = 1) {
        wobble = 0.48 * Double(strength)
        phases = (0..<4).map { Self.roll(seed, redraw, $0) * 2 * Double.pi }
        let shift: Double = 0.36 * Double(strength)
        shiftX = shift * (Self.roll(seed, redraw, 4) * 2 - 1)
        shiftY = shift * (Self.roll(seed, redraw, 5) * 2 - 1)
    }

    /// 線の上の`index`番目の点を、この1枚での位置へずらす
    func moved(_ point: CGPoint, index: Int) -> CGPoint {
        let i = Double(index)
        // ゆるいうねりに、細かいうねりを重ねる
        let slowX: Double = sin(i * 0.33 + phases[0])
        let fineX: Double = sin(i * 0.83 + phases[1])
        let slowY: Double = sin(i * 0.29 + phases[2])
        let fineY: Double = sin(i * 0.91 + phases[3])
        let dx: Double = wobble * (0.62 * slowX + 0.38 * fineX) + shiftX
        let dy: Double = wobble * (0.62 * slowY + 0.38 * fineY) + shiftY
        return CGPoint(x: Double(point.x) + dx, y: Double(point.y) + dy)
    }

    /// 1枚ごとの筆の太さの違い
    static func thickness(seed: Int, redraw: Int) -> CGFloat {
        CGFloat(0.93 + 0.15 * roll(seed, redraw, 6))
    }

    /// 小さい形ほど弱くする。車輪や目が、つぶれて見えないように
    static func strength(of segment: [CGPoint]) -> CGFloat {
        guard let first = segment.first else { return 1 }
        var low = first
        var high = first
        for point in segment {
            low = CGPoint(x: min(low.x, point.x), y: min(low.y, point.y))
            high = CGPoint(x: max(high.x, point.x), y: max(high.y, point.y))
        }
        return min(max(max(high.x - low.x, high.y - low.y) / 26, 0.3), 1)
    }

    /// 0以上1未満の、決まった乱数
    private static func roll(_ seed: Int, _ redraw: Int, _ channel: Int) -> Double {
        var value: UInt32 = 0
        for part in [seed, redraw, channel] {
            value = value &* 73_856_093 &+ (UInt32(truncatingIfNeeded: part) &+ 1) &* 19_349_663
        }
        value ^= value >> 13
        value = value &* 1_274_126_177
        value ^= value >> 16
        return Double(value) / 4_294_967_296
    }
}

/// ひとまとまりの落書き。`canvas`は座標の広さ
struct DoodleArt: Sendable {
    let lines: [DoodleLine]
    let canvas: CGSize

    /// 太さと濃さが同じ線をまとめる（描く回数を減らすため）。並び順は最初に出てきた順
    init(lines: [DoodleLine], canvas: CGSize) {
        var merged: [DoodleLine] = []
        for line in lines {
            if let index = merged.firstIndex(where: { $0.width == line.width && $0.opacity == line.opacity }) {
                merged[index] = DoodleLine(segments: merged[index].segments + line.segments,
                                           width: line.width, opacity: line.opacity)
            } else {
                merged.append(line)
            }
        }
        self.lines = merged
        self.canvas = canvas
    }
}

/// 点を渡すと、手で引いたような細い線にする。ごく小さく揺らし、ところどころ途切れさせる。
/// seedが同じなら同じ形になる。
struct DoodlePen {
    private(set) var lines: [DoodleLine] = []
    private var random: SeededRandom

    init(seed: UInt64) {
        random = SeededRandom(seed: seed)
    }

    /// - gap: 0なら途切れない。大きいほど途切れやすい
    /// - straight: 点と点を直線で結ぶ。falseなら滑らかな曲線
    mutating func draw(_ raw: [(Double, Double)], width: CGFloat = 1.25, opacity: Double = 0.95,
                       closed: Bool = false, straight: Bool = false, gap: Double = 0.5,
                       jitter: Double = 0.45, map: ((CGPoint) -> CGPoint)? = nil) {
        let points = raw.map { CGPoint(x: $0.0, y: $0.1) }
        guard points.count > 1 else { return }
        var smooth = straight
            ? Self.straightened(closed ? points + [points[0]] : points)
            : Self.smoothed(points, closed: closed)
        if let map { smooth = smooth.map(map) }

        let phaseX = roll() * 6
        let phaseY = roll() * 6
        smooth = smooth.enumerated().map { index, point in
            let dx: Double = sin(Double(index) * 0.21 + phaseX) * jitter
            let dy: Double = cos(Double(index) * 0.17 + phaseY) * jitter
            return CGPoint(x: Double(point.x) + dx, y: Double(point.y) + dy)
        }

        var segments: [[CGPoint]] = [[smooth[0]]]
        var isDown = true
        var remaining = gap <= 0 ? Double.infinity : 18 + roll() * 70
        for index in 1..<smooth.count {
            let point = smooth[index]
            let previous = smooth[index - 1]
            remaining -= Double(hypot(point.x - previous.x, point.y - previous.y))
            if remaining < 0, index < smooth.count - 3 {
                if isDown {
                    if roll() > gap {
                        remaining = 30 + roll() * 60
                    } else {
                        isDown = false
                        remaining = 1.5 + roll() * 2.5
                    }
                } else {
                    isDown = true
                    remaining = 26 + roll() * 80
                    segments.append([point])
                    continue
                }
            }
            if isDown { segments[segments.count - 1].append(point) }
        }
        lines.append(DoodleLine(segments: segments.filter { $0.count > 1 }, width: width, opacity: opacity))
    }

    /// 小さな手描きの星
    mutating func star(_ x: Double, _ y: Double, _ radius: Double) {
        let points: [(Double, Double)] = (0..<10).map { index in
            let angle = -1.57 + Double(index) * 0.628 + 0.15
            let r = index % 2 == 1 ? radius * 0.45 : radius
            return (x + cos(angle) * r, y + sin(angle) * r)
        }
        draw(points, width: 0.9, opacity: 0.8, closed: true, straight: true, gap: 0, jitter: 0.15)
    }

    static func ellipse(_ x: Double, _ y: Double, _ rx: Double, _ ry: Double, count: Int = 12) -> [(Double, Double)] {
        (0..<count).map { index in
            let angle = Double(index) / Double(count) * 2 * Double.pi
            return (x + cos(angle) * rx, y + sin(angle) * ry)
        }
    }

    private mutating func roll() -> Double {
        Double(random.nextFloat())
    }

    private static func straightened(_ points: [CGPoint]) -> [CGPoint] {
        var result: [CGPoint] = []
        for index in 0..<(points.count - 1) {
            let a = points[index]
            let b = points[index + 1]
            let steps = max(2, Int((hypot(b.x - a.x, b.y - a.y) / 3).rounded(.up)))
            for step in 0..<steps {
                let t = CGFloat(step) / CGFloat(steps)
                result.append(CGPoint(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t))
            }
        }
        result.append(points[points.count - 1])
        return result
    }

    private static func smoothed(_ points: [CGPoint], closed: Bool) -> [CGPoint] {
        let count = points.count
        func at(_ index: Int) -> CGPoint {
            closed ? points[(index % count + count) % count] : points[min(max(index, 0), count - 1)]
        }
        var result: [CGPoint] = []
        for index in 0..<(closed ? count : count - 1) {
            let a = at(index - 1)
            let b = at(index)
            let c = at(index + 1)
            let d = at(index + 2)
            let steps = max(3, Int((hypot(c.x - b.x, c.y - b.y) / 2).rounded(.up)))
            for step in 0..<steps {
                let t = CGFloat(step) / CGFloat(steps)
                result.append(CGPoint(x: spline(a.x, b.x, c.x, d.x, t), y: spline(a.y, b.y, c.y, d.y, t)))
            }
        }
        result.append(closed ? result[0] : points[count - 1])
        return result
    }

    /// 4点を通る滑らかな曲線（Catmull-Rom）
    private static func spline(_ a: CGFloat, _ b: CGFloat, _ c: CGFloat, _ d: CGFloat, _ t: CGFloat) -> CGFloat {
        let t2: CGFloat = t * t
        let t3: CGFloat = t2 * t
        let first: CGFloat = 2 * b + (c - a) * t
        let second: CGFloat = (2 * a - 5 * b + 4 * c - d) * t2
        let third: CGFloat = (3 * b - a - 3 * c + d) * t3
        return 0.5 * (first + second + third)
    }
}

/// 同じ太さの線をひとまとめに描く形。`progress`を0から1へ動かすと、描いた順に線が伸びる
struct DoodleShape: Shape {
    let line: DoodleLine
    let canvas: CGSize
    var progress: CGFloat = 1

    var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }

    func path(in rect: CGRect) -> Path {
        let scale = min(rect.width / canvas.width, rect.height / canvas.height)
        var path = Path()
        for segment in line.segments { path.addLines(segment) }
        if progress < 1 { path = path.trimmedPath(from: 0, to: max(progress, 0)) }
        return path
            .applying(CGAffineTransform(scaleX: scale, y: scale))
            .strokedPath(StrokeStyle(lineWidth: line.width * scale, lineCap: .round, lineJoin: .round))
    }
}

/// 落書きの絵。飾りなので読み上げず、押す操作も受けない
struct DoodleView: View {
    let art: DoodleArt
    var color: Color = .white
    var progress: CGFloat = 1

    var body: some View {
        ZStack {
            ForEach(art.lines.indices, id: \.self) { index in
                DoodleShape(line: art.lines[index], canvas: art.canvas, progress: progress)
                    .fill(color.opacity(art.lines[index].opacity))
            }
        }
        .aspectRatio(art.canvas, contentMode: .fit)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

// MARK: - 絵

enum DoodleArts {
    /// 題字「ラクガキ／マップ」。1文字100×100の升目に、書き順どおりの細い線で書く
    static let title: DoodleArt = {
        let size = 54.0
        var pen = DoodlePen(seed: 21)
        let rows: [[[[(Double, Double)]]]] = [[ra, ku, ga, ki], [ma, smallTsu, pu]]
        for (rowIndex, row) in rows.enumerated() {
            for (index, strokes) in row.enumerated() {
                let originX = Double(index) * size * 1.08
                let originY = 6 + Double(rowIndex) * size * 1.22 + (index % 2 == 1 ? 2 : -1)
                for stroke in strokes {
                    let points = stroke.map { (originX + $0.0 * size / 100, originY + $0.1 * size / 100) }
                    pen.draw(points, width: 2.3, opacity: 1, gap: 0, jitter: 0.5)
                }
                if rowIndex == 1, index == 2 {
                    let ring = DoodlePen.ellipse(originX + 0.87 * size, originY + 0.13 * size, 0.085 * size, 0.085 * size)
                    pen.draw(ring, width: 2.3, opacity: 1, closed: true, gap: 0, jitter: 0.3)
                }
            }
        }
        return DoodleArt(lines: pen.lines, canvas: CGSize(width: 240, height: 130))
    }()

    private static let ra: [[(Double, Double)]] = [
        [(22, 18), (50, 17), (78, 15)],
        [(12, 43), (50, 41), (86, 39), (86, 39), (76, 64), (58, 82), (34, 95)]
    ]
    private static let ku: [[(Double, Double)]] = [
        [(44, 8), (34, 30), (13, 53)],
        [(39, 25), (62, 24), (81, 22), (81, 22), (72, 52), (52, 77), (24, 95)]
    ]
    private static let ga: [[(Double, Double)]] = [
        [(12, 36), (45, 33), (77, 31), (77, 31), (75, 62), (68, 86), (68, 86), (52, 82)],
        [(45, 10), (42, 46), (31, 74), (10, 93)],
        [(82, 6), (88, 17)],
        [(93, 1), (99, 12)]
    ]
    private static let ki: [[(Double, Double)]] = [
        [(17, 33), (48, 29), (80, 23)],
        [(11, 61), (50, 56), (88, 50)],
        [(42, 6), (50, 46), (59, 97)]
    ]
    private static let ma: [[(Double, Double)]] = [
        [(11, 23), (50, 21), (88, 19), (88, 19), (74, 44), (49, 65)],
        [(33, 51), (48, 64), (63, 82)]
    ]
    private static let smallTsu: [[(Double, Double)]] = [
        [(22, 48), (29, 63)],
        [(45, 42), (51, 57)],
        [(83, 42), (75, 68), (56, 86), (38, 95)]
    ]
    private static let pu: [[(Double, Double)]] = [
        [(11, 27), (45, 25), (74, 23), (74, 23), (68, 52), (50, 78), (22, 95)]
    ]

    /// 電線にとまる3羽の鳥。何もない画面や、投稿の入口に置く
    static let birds: DoodleArt = {
        var pen = DoodlePen(seed: 5)
        pen.draw([(0, 34), (60, 38), (130, 39), (200, 36), (240, 32)], width: 1.4, opacity: 1, gap: 0.2, jitter: 0.3)
        bird(&pen, x: 84, y: 37, facing: 1)
        bird(&pen, x: 112, y: 37.5, facing: 1)
        bird(&pen, x: 156, y: 37, facing: -1)
        pen.star(24, 12, 4)
        pen.star(206, 10, 3.2)
        return DoodleArt(lines: pen.lines, canvas: CGSize(width: 240, height: 46))
    }()

    private static func bird(_ pen: inout DoodlePen, x: Double, y: Double, facing: Double) {
        let place: (CGPoint) -> CGPoint = { CGPoint(x: x + Double($0.x) * facing, y: y + Double($0.y)) }
        pen.draw([(-13, -3), (-7, -8), (-3, -15), (3, -19), (9, -17), (11, -13), (10, -7), (5, -2), (-2, -1), (-8, -3), (-13, -3)],
                 width: 1.2, gap: 0, jitter: 0.15, map: place)
        pen.draw([(11, -14.5), (15.5, -13), (11, -11.5)], width: 1.2, gap: 0, jitter: 0.1, map: place)
        pen.draw([(-5, -9), (1, -7), (4, -11)], width: 0.9, opacity: 0.8, gap: 0, jitter: 0.1, map: place)
        pen.draw([(6.3, -14.7), (6.9, -14.3)], width: 1.6, gap: 0, jitter: 0, map: place)
        pen.draw([(0, -1), (0, 2)], width: 0.9, opacity: 0.8, gap: 0, jitter: 0, map: place)
        pen.draw([(3, -1.5), (3, 2)], width: 0.9, opacity: 0.8, gap: 0, jitter: 0, map: place)
    }

    /// 選んでいる印の、手描きの輪。ひとまわりして少し行きすぎる
    static let ring: DoodleArt = {
        var pen = DoodlePen(seed: 4)
        pen.draw([(8, 34), (15, 12), (41, 4), (69, 11), (77, 31), (63, 50), (36, 56), (11, 47), (4, 28), (16, 10), (37, 3)],
                 width: 1.9, opacity: 1, gap: 0, jitter: 0.3)
        return DoodleArt(lines: pen.lines, canvas: CGSize(width: 82, height: 60))
    }()
}
