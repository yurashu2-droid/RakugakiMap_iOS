import SwiftUI

/// 夕焼けの電線の写真（WelcomePhoto。Unsplash、撮影 nichiyoshi）と、その電線の上を走る落書きの電車。
/// 電線にぶら下がって流れてくる洗濯ものは`DuskLaundry`にある。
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

    static let trainSize: CGFloat = 1.28

    /// 電車の絵の中の点（横は電線に沿った長さ、縦は電線からの高さ）を、写真の上の点にする
    static func trainPoint(_ s: CGFloat, _ h: CGFloat, travel: CGFloat) -> CGPoint {
        point(along: s * trainSize + 31 + travel, height: h * trainSize)
    }

    /// 車輪の中心
    static let wheels: [CGPoint] = {
        let offsets: [CGFloat] = [16, 32, 92, 108]
        let cars: [CGFloat] = [118, -16]
        return cars.flatMap { car in offsets.map { CGPoint(x: car + $0, y: 4.5) } }
    }()

    /// 電車の全体と、動かすために腕だけ分けたもの
    static let train = DoodleArt(lines: trainParts.body + trainParts.arm, canvas: photoSize)
    static let trainBody = DoodleArt(lines: trainParts.body, canvas: photoSize)
    static let trainArm = DoodleArt(lines: trainParts.arm, canvas: photoSize)

    private static let trainParts: (body: [DoodleLine], arm: [DoodleLine]) = {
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
        let armStart = pen.lines.count
        pen.draw([(226, 34), (233, 36), (237, 43), (238, 49)], width: 1.2, gap: 0, jitter: 0.2)
        pen.draw([(235.5, 50), (238, 53), (240.5, 50)], width: 0.9, opacity: 0.8, gap: 0, jitter: 0.1)
        let armEnd = pen.lines.count
        // ねこと、うさぎ
        pen.draw([(194.5, 30), (193.5, 38), (195, 44), (197.5, 40.5), (201.5, 40.5), (204, 44), (205.5, 38), (204.5, 30)],
                 width: 1.05, gap: 0, jitter: 0.2)
        pen.draw([(136, 30), (134.5, 37), (138, 42), (142, 37), (141, 30)], width: 1.05, gap: 0, jitter: 0.2)
        pen.draw([(136.5, 42), (135.5, 52), (137.5, 43)], width: 0.9, opacity: 0.8, gap: 0, jitter: 0.1)
        pen.draw([(139.5, 42), (141.5, 52), (141, 42)], width: 0.9, opacity: 0.8, gap: 0, jitter: 0.1)
        return (body: Array(pen.lines[..<armStart] + pen.lines[armEnd...]), arm: Array(pen.lines[armStart..<armEnd]))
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
        // 洗濯ものが通る所よりも下に置く
        pen.star(206, 650, 3.5)
        return DoodleArt(lines: pen.lines, canvas: photoSize)
    }()
}

/// 止まっている電車の線。見本の写真に焼き込むときに使う
struct DuskTrainShape: Shape {
    let line: DoodleLine

    func path(in rect: CGRect) -> Path {
        let scale = rect.width / DuskWire.photoSize.width
        var path = Path()
        for segment in line.segments {
            path.addLines(segment.map { DuskWire.trainPoint($0.x, $0.y, travel: 0) })
        }
        return path
            .applying(CGAffineTransform(scaleX: scale, y: scale))
            .strokedPath(StrokeStyle(lineWidth: line.width * scale, lineCap: .round, lineJoin: .round))
    }
}

/// 電車の一瞬の姿。時刻だけで決まるので、同じ時刻なら同じ姿になる
struct DuskTrainPose: Equatable, Sendable {
    /// 電線に沿って進んだ長さ。0は、止まった絵で使う位置
    var travel: CGFloat = 0
    /// 速さの変わり方。遅くなる間は車体が前へ、速くなる間は後ろへ傾く
    var acceleration: CGFloat = 0
    /// 線路のつぎ目での弾み。前の車両と、少し遅れて弾む後ろの車両
    var frontLift: CGFloat = 0
    var rearLift: CGFloat = 0
    /// 手をふる腕の角度。正で前へ倒れる
    var wave: CGFloat = 0

    /// 動きを減らす設定のときと、UIテストのときの姿
    static let parked = DuskTrainPose()

    /// 左から来て右へ抜けるまでの秒数
    static let run: Double = 13

    /// `clock`は、電車が走り出してからの秒数。電車がいない間はnil。
    /// 勢いよく入り、画面のまん中では歩くくらいの速さになり、また速くなって抜ける。途中で止まることはない
    static func at(_ clock: TimeInterval) -> DuskTrainPose? {
        guard clock >= 0, clock < run else { return nil }

        let half: Double = run / 2
        let slow: Double = 170
        let fast: Double = 345
        let u: Double = (clock - half) / half
        let travel: Double = 85 + slow * u + fast * pow(u, 5)
        let speed: Double = (slow + 5 * fast * pow(u, 4)) / half
        let acceleration: Double = 20 * fast * pow(u, 3) / (half * half)

        // まん中でゆっくりの間は手をふり、速い間は腕が後ろへ流れる
        let calm: Double = max(0, 1 - (speed - 26) / 60)
        let swing: Double = 0.05 + 0.3 * sin(clock * 2 * .pi * 1.5)
        let wave: Double = calm * swing - (1 - calm) * 0.3

        let bounce: Double = 1.1 + min(speed, 200) / 200 * 1.3
        let breath: Double = 0.5 * sin(clock * 2 * .pi * 0.8)
        let front: Double = (jolt(travel + 230) - 0.35) * bounce + breath
        let rear: Double = (jolt(travel + 96) - 0.35) * bounce + breath

        return DuskTrainPose(travel: CGFloat(travel), acceleration: CGFloat(acceleration),
                             frontLift: CGFloat(front), rearLift: CGFloat(rear),
                             wave: CGFloat(wave))
    }

    /// 線路のつぎ目。決まった長さを進むたびに「ガタン、ゴトン」と2回弾む
    private static func jolt(_ distance: Double) -> Double {
        let spacing: Double = 58
        let lap: Double = distance / spacing
        let phase: Double = lap - lap.rounded(.down)
        let first: Double = (phase - 0.12) / 0.055
        let second: Double = (phase - 0.36) / 0.055
        return exp(-first * first) + 0.7 * exp(-second * second)
    }

    /// 絵の中の点（横は電線に沿った長さ、縦は電線からの高さ）を、この瞬間の写真の上の点にする
    func place(_ point: CGPoint) -> CGPoint {
        let s: CGFloat = point.x
        let h: CGFloat = point.y
        // 0なら前の車両、1なら後ろの車両。連結器の所はその間をつなぐ
        let rear: CGFloat = 1 - min(max((s - 110) / 8, 0), 1)
        // 車輪は電線の上に残し、車体だけ伸び縮みさせる。パンタグラフの先はあまり動かさない
        let body: CGFloat = Self.ease(h, 8, 60) * (1 - Self.ease(h, 64, 87) * 0.8)
        let lift: CGFloat = frontLift * (1 - rear) + rearLift * rear
        let lean: CGFloat = -acceleration * 0.00028 * max(h - 8, 0)
        // 後ろの車両は、引っぱられるときに少し離れ、詰まるときに寄る
        let slack: CGFloat = min(max(acceleration * 0.022, -2.6), 3.2) * rear
        return DuskWire.trainPoint(s + lean - slack, h + body * lift, travel: travel)
    }

    private static func ease(_ value: CGFloat, _ from: CGFloat, _ to: CGFloat) -> CGFloat {
        let x: CGFloat = min(max((value - from) / (to - from), 0), 1)
        return x * x * (3 - 2 * x)
    }
}

/// 電線の上で次々に起こることの順番。`time`は、画面が出てからの秒数。
/// 電車が抜けるころ、その風に引かれるように洗濯ものが入ってきて、最後の猫が引かれていくと、次の電車が来る
enum DuskProgram {
    private static let delay: Double = 0.25
    private static let laundryStart: Double = 10.7
    /// ひとまわりの長さ
    static let lap: Double = 22

    static func train(at time: TimeInterval) -> DuskTrainPose? {
        guard time >= delay else { return nil }
        return DuskTrainPose.at((time - delay).truncatingRemainder(dividingBy: lap))
    }

    static func laundry(at time: TimeInterval) -> DuskLaundryPose? {
        let elapsed = time - delay - laundryStart
        guard elapsed >= 0 else { return nil }
        return DuskLaundryPose.at(elapsed.truncatingRemainder(dividingBy: lap))
    }
}

/// 電車と洗濯ものと星を、その時刻の姿で描く
struct DuskDoodleCanvas: View {
    /// 画面が出てからの秒数。nilなら止まった絵
    let time: TimeInterval?

    var body: some View {
        Canvas { context, size in
            let scale = size.width / DuskWire.photoSize.width
            context.scaleBy(x: scale, y: scale)
            drawStars(in: context)
            guard let time else {
                drawTrain(.parked, in: context)
                return
            }
            if let train = DuskProgram.train(at: time) { drawTrain(train, in: context) }
            if let laundry = DuskProgram.laundry(at: time) { drawLaundry(laundry, in: context) }
        }
    }

    /// 線を描き直した回数。止まった絵ではnilで、線は震えない
    private var redraw: Int? {
        time.map { Int($0 * DoodleTremble.redrawsPerSecond) }
    }

    /// 星は、電車が入ってきたあとに1筆で描かれ、ばらばらの間合いでまたたく
    private func drawStars(in context: GraphicsContext) {
        let progress: Double = time.map { min(max(($0 - 1.5) / 1.2, 0), 1) } ?? 1
        guard progress > 0 else { return }
        for line in DuskWire.stars.lines {
            for (index, segment) in line.segments.enumerated() {
                var path = Path()
                path.addLines(trembling(segment, strength: line.trembles[index], seed: 8000 + index))
                if progress < 1 { path = path.trimmedPath(from: 0, to: progress) }
                var opacity: Double = line.opacity
                if let time {
                    let order = Double(index)
                    opacity *= 0.62 + 0.38 * sin(time * (1.1 + 0.23 * order) + order * 1.9)
                }
                stroke(path, width: line.width, opacity: opacity, in: context)
            }
        }
    }

    private func drawTrain(_ pose: DuskTrainPose, in context: GraphicsContext) {
        for (order, line) in DuskWire.trainBody.lines.enumerated() {
            draw(line, seed: 9000 + order * 200, in: context) { pose.place($0) }
        }
        // 腕は、肩を軸に回す
        let shoulder = CGPoint(x: 226, y: 34)
        let cosine = cos(pose.wave)
        let sine = sin(pose.wave)
        for (order, line) in DuskWire.trainArm.lines.enumerated() {
            draw(line, seed: 12000 + order * 200, in: context) { point in
                let x = point.x - shoulder.x
                let y = point.y - shoulder.y
                return pose.place(CGPoint(x: shoulder.x + x * cosine + y * sine, y: shoulder.y - x * sine + y * cosine))
            }
        }
        stroke(spokes(pose), width: 0.9, opacity: 0.8, in: context)
    }

    private func drawLaundry(_ pose: DuskLaundryPose, in context: GraphicsContext) {
        for (order, item) in DuskLaundry.items.enumerated() where pose.isNearPhoto(item) {
            for (partOrder, part) in item.parts.enumerated() {
                for (lineOrder, line) in part.art.lines.enumerated() {
                    let seed = 20000 + order * 4000 + partOrder * 1000 + lineOrder * 100
                    draw(line, seed: seed, in: context) { pose.place($0, of: part.kind, in: item) }
                }
            }
        }
    }

    /// 震わせてから、その瞬間の場所へ置いて描く
    private func draw(_ line: DoodleLine, seed: Int, in context: GraphicsContext, place: (CGPoint) -> CGPoint) {
        var path = Path()
        for (index, segment) in line.segments.enumerated() {
            path.addLines(trembling(segment, strength: line.trembles[index], seed: seed + index).map(place))
        }
        let thickness: CGFloat = redraw.map { DoodleTremble.thickness(seed: seed, redraw: $0) } ?? 1
        stroke(path, width: line.width * thickness, opacity: line.opacity, in: context)
    }

    private func trembling(_ segment: [CGPoint], strength: CGFloat, seed: Int) -> [CGPoint] {
        guard let redraw else { return segment }
        let tremble = DoodleTremble(seed: seed, redraw: redraw, strength: strength)
        return segment.enumerated().map { tremble.moved($0.element, index: $0.offset) }
    }

    /// 車輪の棒。進んだ長さのぶんだけ回す
    private func spokes(_ pose: DuskTrainPose) -> Path {
        var path = Path()
        let turn: CGFloat = -pose.travel / (4.6 * DuskWire.trainSize)
        for center in DuskWire.wheels {
            for angle in [turn, turn + .pi] {
                path.move(to: pose.place(CGPoint(x: center.x + cos(angle) * 1.5, y: center.y + sin(angle) * 1.5)))
                path.addLine(to: pose.place(CGPoint(x: center.x + cos(angle) * 4, y: center.y + sin(angle) * 4)))
            }
        }
        return path
    }

    private func stroke(_ path: Path, width: CGFloat, opacity: Double, in context: GraphicsContext) {
        context.stroke(path, with: .color(.white.opacity(opacity)),
                       style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round))
    }
}

/// 最初の画面の背景。写真を画面いっぱいに敷き、見ている間ずっと、落書きの電車と洗濯ものが電線を通っていく。
/// 別の画面が上に重なっている間と、動きを減らす設定のときは止める
struct DuskWireScene: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var start: Date?
    @State private var isVisible = false

    var body: some View {
        DuskPhoto {
            if let fixed = SceneClock.fixed {
                DuskDoodleCanvas(time: fixed.time)
            } else if reduceMotion {
                DuskDoodleCanvas(time: nil)
            } else {
                TimelineView(.animation(minimumInterval: 1.0 / 60, paused: !isVisible)) { timeline in
                    DuskDoodleCanvas(time: start.map { max(timeline.date.timeIntervalSince($0), 0) } ?? 0)
                }
            }
        }
        .onAppear {
            if start == nil { start = Date() }
            isVisible = true
        }
        .onDisappear { isVisible = false }
    }

    /// UIテストの間は止めた絵にする（動き続けると、テストが「画面が落ち着くまで待つ」所で進まなくなる）。
    /// `--scene-time=秒`でその時刻の姿に固定し、`--scene-motion`でふだんどおり動かす
    private enum SceneClock {
        struct Fixed: Sendable {
            let time: TimeInterval?
        }

        static let fixed: Fixed? = {
            let arguments = ProcessInfo.processInfo.arguments
            guard arguments.contains("--ui-testing"), !arguments.contains("--scene-motion") else { return nil }
            let prefix = "--scene-time="
            let value = arguments.first { $0.hasPrefix(prefix) }?.dropFirst(prefix.count)
            return Fixed(time: value.flatMap { TimeInterval($0) })
        }()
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
