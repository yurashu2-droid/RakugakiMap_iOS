import CoreGraphics
import SwiftUI
import XCTest
@testable import MapGrapherIOS

/// 落書きの線の計算。見た目そのものは、UIテストの画面写真を目で見て確かめる。
final class DoodleTests: XCTestCase {
    func testSameSeedDrawsSameLine() {
        func points(seed: UInt64) -> [[CGPoint]] {
            var pen = DoodlePen(seed: seed)
            pen.draw([(0, 0), (40, 20), (90, 5), (160, 40)])
            return pen.lines[0].segments
        }
        XCTAssertEqual(points(seed: 3), points(seed: 3))
        XCTAssertNotEqual(points(seed: 3), points(seed: 4))
    }

    func testLineWithoutGapsIsOnePiece() {
        var pen = DoodlePen(seed: 8)
        pen.draw([(0, 0), (400, 0), (400, 400)], straight: true, gap: 0, jitter: 0)
        XCTAssertEqual(pen.lines[0].segments.count, 1)
        XCTAssertEqual(pen.lines[0].segments[0].first, CGPoint(x: 0, y: 0))
        XCTAssertEqual(pen.lines[0].segments[0].last, CGPoint(x: 400, y: 400))
    }

    /// 電車は、画面の外から入ってくるあいだも電線からずれない
    func testWirePointsContinueBeyondBothEnds() {
        let start = DuskWire.point(along: 0, height: 0)
        XCTAssertEqual(start.x, 0, accuracy: 0.5)
        XCTAssertEqual(start.y, 469, accuracy: 0.5)
        XCTAssertLessThan(DuskWire.point(along: -200, height: 0).x, -150)
        XCTAssertGreaterThan(DuskWire.point(along: 900, height: 0).x, 800)
        // 高さは電線から上へ向かう
        XCTAssertLessThan(DuskWire.point(along: 200, height: 40).y, DuskWire.point(along: 200, height: 0).y - 35)
    }

    /// 電車は後ろへ戻らず、止まらず、画面の外から入って外へ抜ける
    func testTrainKeepsMovingAndLeavesTheScreen() throws {
        let frame = 1.0 / 60
        var previous: DuskTrainPose?
        var travels: [CGFloat] = []
        for index in 0..<Int(DuskTrainPose.run * 60) {
            guard let pose = DuskTrainPose.at(Double(index) * frame) else { continue }
            if let previous {
                let step = pose.travel - previous.travel
                XCTAssertGreaterThan(step, 0.3, "止まって見える: \(index)")
                XCTAssertLessThan(step, 5.5, "飛んで見える: \(index)")
            }
            previous = pose
            travels.append(pose.travel)
        }
        // iPhoneで見える横の範囲は、写真のおよそ90から492
        let first = try XCTUnwrap(travels.first)
        let last = try XCTUnwrap(travels.last)
        XCTAssertLessThan(DuskWire.trainPoint(268, 15, travel: first).x, 45)
        XCTAssertGreaterThan(DuskWire.trainPoint(-16, 14, travel: last).x, DuskWire.photoSize.width)
    }

    /// 電車、洗濯もの、また電車、とくり返す。電線の上に何もいない時間は作らない
    func testProgramRepeatsWithoutEmptyTime() throws {
        let lap = DuskProgram.lap
        let train = try XCTUnwrap(DuskProgram.train(at: 5))
        let nextTrain = try XCTUnwrap(DuskProgram.train(at: 5 + lap))
        XCTAssertEqual(train.travel, nextTrain.travel, accuracy: 0.001)
        let laundry = try XCTUnwrap(DuskProgram.laundry(at: 18))
        let nextLaundry = try XCTUnwrap(DuskProgram.laundry(at: 18 + lap))
        XCTAssertEqual(laundry.travel, nextLaundry.travel, accuracy: 0.001)

        XCTAssertNil(DuskProgram.laundry(at: 5), "電車より先に洗濯ものが出ている")
        for tick in 3..<Int(lap * 2 * 10) {
            let time = Double(tick) / 10
            XCTAssertTrue(DuskProgram.train(at: time) != nil || DuskProgram.laundry(at: time) != nil, "何もいない: \(time)秒")
        }
    }

    /// 洗濯ものは画面の左の外から入り、右の外へ抜ける。1コマで飛んで見えるほどは動かない
    func testLaundryCrossesTheScreen() throws {
        let first = try XCTUnwrap(DuskLaundryPose.at(0))
        XCTAssertLessThan(first.travel + DuskLaundry.width, 0)
        var previous = first.travel
        for index in 1..<Int(DuskLaundry.run * 60) {
            let pose = try XCTUnwrap(DuskLaundryPose.at(Double(index) / 60))
            XCTAssertLessThan(abs(pose.travel - previous), 7.5, "飛んで見える: \(index)")
            previous = pose.travel
        }
        // 小さいiPhoneで見える横の範囲は、写真のおよそ45から537
        XCTAssertGreaterThan(DuskWire.point(along: CGFloat(previous), height: 0).x, 545)
        XCTAssertNil(DuskLaundryPose.at(DuskLaundry.run))
    }

    /// 洗濯ばさみと前足は電線をつかんだまま、裾はゆれる。横倒しになるほどはふれない
    func testLaundrySwingsBelowTheWire() throws {
        for item in DuskLaundry.items {
            var widest = 0.0
            for index in 0..<Int(DuskLaundry.run * 30) {
                let clock = Double(index) / 30
                let pose = try XCTUnwrap(DuskLaundryPose.at(clock))
                let grip = pose.place(CGPoint(x: 6, y: 0), of: .grip, in: item)
                let wire = DuskWire.point(along: CGFloat(pose.travel + item.left + 6), height: 0)
                XCTAssertEqual(grip.x, wire.x, accuracy: 0.001)
                XCTAssertEqual(grip.y, wire.y + 3, accuracy: 0.001)
                widest = max(widest, abs(item.swing.angle(at: clock)))
            }
            XCTAssertGreaterThan(widest, 0.2, "ほとんどゆれていない: \(item.left)")
            XCTAssertLessThan(widest, 0.85, "ふれすぎ: \(item.left)")
        }
    }

    /// 線は1枚ごとに少しずつ変わる。同じ1枚なら同じ線で、小さい形ほど弱い
    func testTrembleRedrawsLineSlightly() {
        let point = CGPoint(x: 50, y: 50)
        let first = DoodleTremble(seed: 3, redraw: 1)
        XCTAssertEqual(first.moved(point, index: 4), DoodleTremble(seed: 3, redraw: 1).moved(point, index: 4))
        XCTAssertNotEqual(first.moved(point, index: 4), DoodleTremble(seed: 3, redraw: 2).moved(point, index: 4))
        for redraw in 0..<60 {
            let moved = DoodleTremble(seed: 9, redraw: redraw).moved(point, index: redraw)
            XCTAssertLessThan(hypot(moved.x - point.x, moved.y - point.y), 1.3)
        }
        XCTAssertEqual(DoodleTremble.strength(of: [.zero, CGPoint(x: 120, y: 10)]), 1)
        XCTAssertEqual(DoodleTremble.strength(of: [.zero, CGPoint(x: 2, y: 1)]), 0.3, accuracy: 0.001)
    }

    /// 弾んでも車輪は電線の上に残り、車体だけが動く
    func testBounceMovesBodyButNotWheels() {
        var pose = DuskTrainPose.parked
        pose.frontLift = 2
        let still = DuskTrainPose.parked
        XCTAssertEqual(pose.place(CGPoint(x: 134, y: 4.5)).y, still.place(CGPoint(x: 134, y: 4.5)).y, accuracy: 0.001)
        XCTAssertLessThan(pose.place(CGPoint(x: 180, y: 61)).y, still.place(CGPoint(x: 180, y: 61)).y - 2)
    }

    func testProgressDrawsFromStart() {
        let art = DoodleArts.ring
        let rect = CGRect(origin: .zero, size: art.canvas)
        let half = DoodleShape(line: art.lines[0], canvas: art.canvas, progress: 0.3).path(in: rect).boundingRect
        let full = DoodleShape(line: art.lines[0], canvas: art.canvas).path(in: rect).boundingRect
        XCTAssertLessThan(half.width, full.width)
        XCTAssertTrue(rect.insetBy(dx: -2, dy: -2).contains(full))
    }
}
