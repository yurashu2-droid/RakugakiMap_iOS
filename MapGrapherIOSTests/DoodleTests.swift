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

    func testProgressDrawsFromStart() {
        let art = DoodleArts.ring
        let rect = CGRect(origin: .zero, size: art.canvas)
        let half = DoodleShape(line: art.lines[0], canvas: art.canvas, progress: 0.3).path(in: rect).boundingRect
        let full = DoodleShape(line: art.lines[0], canvas: art.canvas).path(in: rect).boundingRect
        XCTAssertLessThan(half.width, full.width)
        XCTAssertTrue(rect.insetBy(dx: -2, dy: -2).contains(full))
    }
}
