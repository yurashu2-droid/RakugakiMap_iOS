import SwiftUI

/// 電車のあとに、電線にぶら下がって流れてくる洗濯もの。だれかが画面の外からひもをたぐるように、
/// ぐいっと進んでは、ゆれてなじむ。いちばん後ろには、洗濯ものにまじった猫がいる。
/// 絵の座標は、横が左からの長さ、縦が電線からの下向きの長さ
enum DuskLaundry {
    enum PartKind: Sendable {
        /// ゆれる布や体
        case body
        /// 電線をつかんでいる洗濯ばさみと前足。ゆれない
        case grip
        case eyes
        case tail
    }

    struct Part: Sendable {
        let kind: PartKind
        let art: DoodleArt
    }

    struct Item: Sendable {
        let left: Double
        let width: Double
        let length: Double
        let isCat: Bool
        let parts: [Part]
        let swing: DuskSwing
    }

    /// 左が最後尾
    static let items: [Item] = {
        let shapes: [Shape] = [cat, dress, towel, shirt, sock(seed: 131), sock(seed: 137)]
        let gaps: [Double] = [15, 15, 15, 15, 9, 0]
        var left: Double = 0
        var result: [Item] = []
        for (shape, gap) in zip(shapes, gaps) {
            result.append(Item(left: left, width: shape.width, length: shape.length, isCat: shape.isCat,
                               parts: shape.parts, swing: shape.swing))
            left += shape.width + gap
        }
        return result
    }()

    /// 先頭の靴下の右端から、猫の左端まで
    static let width: Double = items.last.map { $0.left + $0.width } ?? 0

    // MARK: - 流れ方

    /// 流れてきて、猫が右へ抜けるまでの秒数
    static let run: Double = 12.4

    private struct Pull {
        let start: Double
        let distance: Double
        let length: Double
    }

    /// 1回目は電車の風で大きく動く。猫がまん中に来たところでひと息おき、最後に大きく引く
    private static let pulls: [Pull] = [
        Pull(start: 0, distance: 190, length: 0.95), Pull(start: 1.5, distance: 76, length: 0.78),
        Pull(start: 2.95, distance: 82, length: 0.78), Pull(start: 4.4, distance: 72, length: 0.78),
        Pull(start: 5.85, distance: 84, length: 0.8), Pull(start: 9.2, distance: 64, length: 0.8),
        Pull(start: 10.6, distance: 190, length: 0.85)
    ]

    /// 流れ出してから`clock`秒後の、猫の左端の位置（電線に沿った長さ）
    static func travel(at clock: Double) -> Double {
        var result: Double = -324 + 12 * clock
        for pull in pulls { result += moved(by: pull, after: clock - pull.start) }
        return result
    }

    /// ため（少し戻る）→ すばやく引く → 少し行きすぎて戻る
    private static func moved(by pull: Pull, after time: Double) -> Double {
        let windUp: Double = (time - 0.16) / 0.085
        let settle: Double = (time - 0.2 - pull.length) / 0.15
        let y: Double = min(max((time - 0.18) / pull.length, 0), 1)
        let even: Double = y * y * y * (y * (6 * y - 15) + 10)
        let quick: Double = 1 - pow(1 - y, 2.6) * (1 + 2.6 * y)
        let back: Double = 0.045 * exp(-windUp * windUp)
        let over: Double = 0.03 * exp(-settle * settle)
        return pull.distance * (0.45 * even + 0.55 * quick - back + over)
    }

    // MARK: - 絵

    private struct Shape {
        let width: Double
        let length: Double
        var isCat = false
        let parts: [Part]
        let swing: DuskSwing
    }

    private static let canvas = DuskWire.photoSize

    private static func part(_ kind: PartKind, _ pen: DoodlePen) -> Part {
        Part(kind: kind, art: DoodleArt(lines: pen.lines, canvas: canvas))
    }

    private static func ink(_ pen: inout DoodlePen, _ points: [(Double, Double)], _ width: CGFloat, _ opacity: Double,
                            gap: Double = 0, jitter: Double = 0.25, closed: Bool = false, straight: Bool = false,
                            shift: CGFloat = 0) {
        // 電車の線と太さをそろえる
        pen.draw(points, width: width * 0.92, opacity: opacity, closed: closed, straight: straight, gap: gap,
                 jitter: jitter, map: { CGPoint(x: $0.x + shift, y: $0.y) })
    }

    private static func pins(seed: UInt64, at places: [Double]) -> Part {
        var pen = DoodlePen(seed: seed)
        for x in places {
            ink(&pen, [(x - 1.7, -5), (x + 1.7, -5), (x + 1.4, 5.5), (x - 1.4, 5.5)], 0.9, 0.9,
                jitter: 0.1, closed: true, straight: true)
            ink(&pen, [(x - 1.6, 0.5), (x + 1.6, 0.5)], 0.8, 0.7, jitter: 0, straight: true)
        }
        return part(.grip, pen)
    }

    private static func sock(seed: UInt64) -> Shape {
        var pen = DoodlePen(seed: seed)
        ink(&pen, [(0, 1), (0, 14), (-0.5, 24), (-1, 31), (3, 37), (12, 39), (21, 38.5), (25, 34), (22, 29.5), (15, 27),
                   (13, 22), (13, 1)], 1.25, 1, gap: 0.15, jitter: 0.3)
        ink(&pen, [(0, 1), (6, 2), (13, 1)], 1.1, 0.95, jitter: 0.2)
        for y in [7.0, 10.5] { ink(&pen, [(0, y), (6.5, y + 0.8), (13, y)], 0.9, 0.8, jitter: 0.2) }
        ink(&pen, [(19, 30), (17.5, 34), (19.5, 38.5)], 0.9, 0.8, jitter: 0.2)
        ink(&pen, [(-0.6, 28), (4, 29.5), (5.5, 35), (3.5, 37.5)], 0.9, 0.8, jitter: 0.2)
        return Shape(width: 26, length: 40, parts: [part(.body, pen), pins(seed: seed + 1, at: [6.5])],
                     swing: DuskSwing(speed: 6.6))
    }

    private static let shirt: Shape = {
        var pen = DoodlePen(seed: 71)
        ink(&pen, [(18, 1), (7, 3), (-6, 17)], 1.35, 1, jitter: 0.3, shift: 8)
        ink(&pen, [(-6, 17), (5, 25), (9, 19)], 1.35, 1, straight: true, shift: 8)
        ink(&pen, [(9, 19), (8.5, 40), (8, 63)], 1.35, 1, gap: 0.2, jitter: 0.35, shift: 8)
        ink(&pen, [(8, 63), (25, 65.5), (44, 63)], 1.35, 1, gap: 0.2, jitter: 0.35, shift: 8)
        ink(&pen, [(44, 63), (43.5, 40), (43, 19)], 1.35, 1, gap: 0.2, jitter: 0.35, shift: 8)
        ink(&pen, [(43, 19), (47, 25), (58, 17)], 1.35, 1, straight: true, shift: 8)
        ink(&pen, [(58, 17), (45, 3), (34, 1)], 1.35, 1, jitter: 0.3, shift: 8)
        ink(&pen, [(18, 1), (21, 7.5), (26, 9.5), (31, 7.5), (34, 1)], 1.25, 1, jitter: 0.2, shift: 8)
        ink(&pen, [(15.5, 1.6), (19.5, 10), (26, 12.5), (32.5, 10), (36.5, 1.6)], 0.85, 0.75, jitter: 0.2, shift: 8)
        // 胸の、ぐるぐるの落書き
        let swirl: [(Double, Double)] = (0..<24).map { index in
            let angle = Double(index) * 0.62
            let radius = 1.2 + Double(index) * 0.42
            return (26 + cos(angle) * radius, 36 + sin(angle) * radius)
        }
        ink(&pen, swirl, 1.1, 0.95, shift: 8)
        ink(&pen, [(8, 59.5), (25, 62), (44, 59.5)], 0.8, 0.65, gap: 0.4, jitter: 0.2, shift: 8)
        return Shape(width: 66, length: 66, parts: [part(.body, pen), pins(seed: 72, at: [21, 47])],
                     swing: DuskSwing(speed: 5))
    }()

    private static let towel: Shape = {
        var pen = DoodlePen(seed: 83)
        ink(&pen, [(0, 0), (-0.5, 30), (0, 66)], 1.3, 1, gap: 0.2, jitter: 0.35)
        ink(&pen, [(0, 66), (20, 67), (40, 66)], 1.3, 1, gap: 0.2, jitter: 0.35)
        ink(&pen, [(40, 66), (40.5, 30), (40, 0)], 1.3, 1, gap: 0.2, jitter: 0.35)
        ink(&pen, [(0, 0), (20, 1), (40, 0)], 1.2, 1)
        // 電線の向こうに回った側
        ink(&pen, [(43, 2), (43.5, 14), (43, 25), (40.5, 25)], 0.9, 0.75)
        for (y, width) in [(48.0, 1.1), (51.5, 0.8), (57.0, 1.1)] {
            ink(&pen, [(0, y), (20, y + 1), (40, y)], CGFloat(width), 0.85, gap: 0.3)
        }
        for index in 0..<10 {
            let x = 2 + Double(index) * 4
            ink(&pen, [(x, 66.5), (x - 0.4, 70.5)], 0.8, 0.75, jitter: 0.2, straight: true)
        }
        return Shape(width: 42, length: 70, parts: [part(.body, pen), pins(seed: 84, at: [6, 34])],
                     swing: DuskSwing(speed: 4.5))
    }()

    private static let dress: Shape = {
        var pen = DoodlePen(seed: 97)
        ink(&pen, [(13, 0), (12.5, 8), (15, 12)], 1.2, 1, jitter: 0.2, shift: 6)
        ink(&pen, [(31, 0), (31.5, 8), (29, 12)], 1.2, 1, jitter: 0.2, shift: 6)
        ink(&pen, [(11, 12.5), (22, 16), (33, 12.5)], 1.3, 1, shift: 6)
        ink(&pen, [(11, 12.5), (12.5, 24), (13, 33)], 1.3, 1, jitter: 0.3, shift: 6)
        ink(&pen, [(33, 12.5), (31.5, 24), (31, 33)], 1.3, 1, jitter: 0.3, shift: 6)
        ink(&pen, [(13, 33), (22, 35), (31, 33)], 1.1, 0.95, shift: 6)
        ink(&pen, [(12.6, 30.3), (22, 32.3), (31.4, 30.3)], 0.85, 0.75, shift: 6)
        ink(&pen, [(13, 33), (6, 52), (-3, 73)], 1.3, 1, gap: 0.2, jitter: 0.35, shift: 6)
        ink(&pen, [(31, 33), (38, 52), (47, 73)], 1.3, 1, gap: 0.2, jitter: 0.35, shift: 6)
        ink(&pen, [(-3, 73), (3, 76.5), (9, 73.5), (15, 77.5), (22, 74.5), (29, 77.5), (35, 73.5), (41, 76.5), (47, 73)],
            1.3, 1, jitter: 0.3, shift: 6)
        ink(&pen, [(17, 40), (14, 54), (12, 66)], 0.85, 0.7, jitter: 0.3, shift: 6)
        ink(&pen, [(27, 40), (30, 54), (32, 66)], 0.85, 0.7, jitter: 0.3, shift: 6)
        ink(&pen, [(22, 46), (22, 60)], 0.85, 0.7, jitter: 0.3, shift: 6)
        // すその水玉と、胸のボタン
        for (x, y) in [(9.0, 58.0), (20.0, 67.0), (37.0, 61.0), (26.0, 43.0)] {
            ink(&pen, DoodlePen.ellipse(x, y, 1.5, 1.5, count: 6), 0.9, 0.8, jitter: 0.08, closed: true, shift: 6)
        }
        for y in [20.0, 24.2, 28.4] {
            ink(&pen, DoodlePen.ellipse(22, y, 0.8, 0.8, count: 6), 0.9, 0.8, jitter: 0.08, closed: true, shift: 6)
        }
        return Shape(width: 56, length: 78, parts: [part(.body, pen), pins(seed: 98, at: [19, 37])],
                     swing: DuskSwing(speed: 4.7))
    }()

    private static let cat: Shape = {
        var paws = DoodlePen(seed: 111)
        for x in [5.0, 29.0] {
            ink(&paws, DoodlePen.ellipse(x, -1.5, 3.4, 4.2, count: 9), 1.2, 1, jitter: 0.15, closed: true)
            for toe in [x - 1, x + 1] { ink(&paws, [(toe, -4.6), (toe, -2.2)], 0.75, 0.75, jitter: 0, straight: true) }
        }

        var pen = DoodlePen(seed: 112)
        // のばした前足
        ink(&pen, [(2.4, 1.5), (2.6, 13), (5.5, 25), (8.5, 36)], 1.3, 1)
        ink(&pen, [(7.4, 1.8), (8, 8), (9, 12.5)], 1.3, 1, jitter: 0.2)
        ink(&pen, [(31.6, 1.5), (31.4, 13), (28.5, 25), (25.5, 36)], 1.3, 1)
        ink(&pen, [(26.6, 1.8), (26, 8), (25, 12.5)], 1.3, 1, jitter: 0.2)
        // 頭
        ink(&pen, [(8.4, 20), (8, 10.5), (12.6, 14.2), (17, 13.6), (21.4, 14.2), (26, 10.5), (25.6, 20)], 1.3, 1, jitter: 0.12)
        ink(&pen, [(8.4, 20), (9, 27), (17, 30.5), (25, 27), (25.6, 20)], 1.3, 1, jitter: 0.15)
        ink(&pen, [(16.1, 23.6), (17, 24.4), (17.9, 23.6)], 1, 0.95, jitter: 0)
        ink(&pen, [(14.6, 26), (16, 26.9), (17, 25.4), (18, 26.9), (19.4, 26)], 0.85, 0.85, jitter: 0)
        let whiskers: [[(Double, Double)]] = [
            [(9.5, 23), (4.5, 22)], [(9.6, 25), (5, 26)], [(24.5, 23), (29.5, 22)], [(24.4, 25), (29, 26)]
        ]
        for whisker in whiskers {
            ink(&pen, whisker, 0.75, 0.7, jitter: 0.1, straight: true)
        }
        // のびた胴と、後ろ足
        ink(&pen, [(9, 33), (8, 48), (7.4, 62), (8, 72), (8.6, 83), (11, 86.5), (14, 84), (14.4, 74), (17, 71.5),
                   (19.6, 74), (20, 84), (23, 86.5), (25.4, 83), (26, 72), (26.6, 62), (26, 48), (25, 33)],
            1.3, 1, gap: 0.1)
        ink(&pen, [(13.5, 40), (17, 42), (20.5, 40)], 0.85, 0.65, jitter: 0.2)
        ink(&pen, [(13, 46), (17, 48.2), (21, 46)], 0.85, 0.65, jitter: 0.2)

        var eyes = DoodlePen(seed: 113)
        for x in [13.2, 20.8] { ink(&eyes, [(x, 20.3), (x + 0.15, 22)], 1.7, 1, jitter: 0, straight: true) }

        var tail = DoodlePen(seed: 114)
        ink(&tail, [(26, 66), (33, 69), (38, 64), (37, 56), (40, 50), (43, 51)], 1.3, 1, jitter: 0.2)

        return Shape(width: 34, length: 92, isCat: true,
                     parts: [part(.body, pen), part(.grip, paws), part(.eyes, eyes), part(.tail, tail)],
                     swing: DuskSwing(speed: 4, damping: 0.14, reach: 215))
    }()
}

/// ひもの動きに引かれてゆれる角度の表。ひもが急に動くと裾が後ろへ残り、止まると前へ行きすぎて、だんだん静まる。
/// 先に計算しておき、時刻から読むだけにする
struct DuskSwing: Sendable {
    private static let step: Double = 1.0 / 120
    private static let lead: Double = 1
    private let angles: [Double]

    /// - speed: ゆれの速さ。大きいほど小刻み（短いものほど大きい）
    /// - reach: 大きいほど、ゆれが小さい
    init(speed: Double, damping: Double = 0.2, reach: Double = 190) {
        let step = Self.step
        let count = Int((DuskLaundry.run + Self.lead) / step) + 2
        let path: [Double] = (-2...(count + 1)).map { DuskLaundry.travel(at: Double($0) * step - Self.lead) }
        var angle: Double = 0
        var turn: Double = 0
        var result: [Double] = []
        result.reserveCapacity(count)
        for index in 0..<count {
            let before = path[index + 1]
            let now = path[index + 2]
            let after = path[index + 3]
            let velocity: Double = (after - before) / (2 * step)
            let push: Double = (after - 2 * now + before) / (step * step)
            let drive: Double = -push / reach * cos(angle)
            let gravity: Double = speed * speed * sin(angle)
            let drag: Double = 2 * damping * speed * turn
            turn += (drive - gravity - drag) * step
            angle += turn * step
            result.append(angle - velocity * 0.0006)
        }
        angles = result
    }

    /// ふれの角度。正で、裾が進む向き（右）へ出る
    func angle(at clock: Double) -> Double {
        let position: Double = min(max((clock + Self.lead) / Self.step, 0), Double(angles.count - 1))
        let low = Int(position)
        let high = min(low + 1, angles.count - 1)
        return angles[low] + (angles[high] - angles[low]) * (position - Double(low))
    }
}

/// 洗濯ものの一瞬の姿。時刻だけで決まる
struct DuskLaundryPose: Equatable, Sendable {
    let clock: Double
    /// 猫の左端の位置（電線に沿った長さ）
    let travel: Double

    /// `clock`は、流れ出してからの秒数。いない間はnil
    static func at(_ clock: TimeInterval) -> DuskLaundryPose? {
        guard clock >= 0, clock < DuskLaundry.run else { return nil }
        return DuskLaundryPose(clock: clock, travel: DuskLaundry.travel(at: clock))
    }

    /// 写真の外にいるものは描かない
    func isNearPhoto(_ item: DuskLaundry.Item) -> Bool {
        let left = travel + item.left
        return left + item.width > -80 && left < Double(DuskWire.photoSize.width) + 80
    }

    /// 絵の中の点を、この瞬間の写真の上の点にする
    func place(_ point: CGPoint, of part: DuskLaundry.PartKind, in item: DuskLaundry.Item) -> CGPoint {
        var x = Double(point.x)
        var y = Double(point.y)
        switch part {
        case .grip:
            let wire = wirePoint(item, x)
            return CGPoint(x: wire.x, y: wire.y + point.y)
        case .tail:
            (x, y) = tail(x, y, item)
        case .eyes:
            if isBlinking {
                x += (y - 21.1) * 1.6
                y = 21.3 + (y - 21.1) * 0.1
            }
        case .body:
            if item.isCat { (x, y) = kick(x, y) }
        }

        let wire = wirePoint(item, x)
        let down: Double = max(y, 0)
        let depth: Double = down / item.length
        // 裾ほど遅れてついてくる
        let angle: Double = item.swing.angle(at: clock - (item.isCat ? 0.07 : 0.13) * depth)
        var dx: Double = down * sin(angle)
        var dy: Double = down * cos(angle) + min(y, 0)
        if !item.isCat {
            // 風で布がはためく
            let sideWave: Double = clock * 5.2 - down * 0.055 + x * 0.05
            let liftWave: Double = clock * 5.2 - down * 0.03 + x * 0.13
            dx += 2 * pow(depth, 1.5) * sin(sideWave)
            dy += 1.5 * depth * sin(liftWave)
        }
        return CGPoint(x: Double(wire.x) + dx, y: Double(wire.y) + dy)
    }

    private func wirePoint(_ item: DuskLaundry.Item, _ x: Double) -> CGPoint {
        let point = DuskWire.point(along: CGFloat(travel + item.left + x), height: 0)
        return CGPoint(x: point.x, y: point.y + 3)
    }

    private var isBlinking: Bool {
        [2.2, 7.2, 7.5, 9.0].contains { clock > $0 && clock < $0 + 0.13 }
    }

    /// ぶら下がった猫が、後ろ足をぱたぱたさせる。ひと息おく間は大きくなる
    private func kick(_ x: Double, _ y: Double) -> (Double, Double) {
        guard y > 66 else { return (x, y) }
        let share: Double = pow(min((y - 66) / 18, 1), 1.3)
        // 6.6秒から9.5秒が、ひと息おく間
        let rising: Double = min(max((clock - 6.6) / 0.5, 0), 1)
        let falling: Double = min(max((9.5 - clock) / 0.4, 0), 1)
        let strength: Double = share * (0.25 + 0.75 * rising * falling)
        let beat: Double = clock * 2 * Double.pi * 1.7
        let side: Double = x < 17 ? 1 : -1
        return (x + strength * 3.4 * sin(beat), y - strength * 3.2 * max(side * cos(beat), 0))
    }

    /// しっぽは付け根から曲がり、体より遅れて大きくふれる
    private func tail(_ x: Double, _ y: Double, _ item: DuskLaundry.Item) -> (Double, Double) {
        let bend: Double = min(max((x - 26) / 14, 0), 1)
        let sway: Double = 0.32 * sin(clock * 2 * Double.pi * 0.75) + 1.1 * item.swing.angle(at: clock - 0.28)
        let cosine: Double = cos(sway * bend)
        let sine: Double = sin(sway * bend)
        let dx: Double = x - 26
        let dy: Double = y - 66
        return (26 + dx * cosine + dy * sine, 66 - dx * sine + dy * cosine)
    }
}
