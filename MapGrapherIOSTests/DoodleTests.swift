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
            guard let pose = DuskTrainPose.at(0.26 + Double(index) * frame) else { continue }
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

    /// 1本が抜けたら、少し間をおいて同じ動きをくり返す
    func testTrainComesBackAfterShortRest() throws {
        let lap = DuskTrainPose.run + DuskTrainPose.rest
        let first = try XCTUnwrap(DuskTrainPose.at(5))
        let second = try XCTUnwrap(DuskTrainPose.at(5 + lap))
        XCTAssertEqual(first.travel, second.travel, accuracy: 0.001)
        XCTAssertNil(DuskTrainPose.at(0.25 + DuskTrainPose.run + DuskTrainPose.rest / 2))
        XCTAssertLessThan(DuskTrainPose.rest, 1.5)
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
