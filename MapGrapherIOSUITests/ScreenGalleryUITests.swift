import XCTest

/// 今の画面を1枚ずつ撮って、テスト結果に残す。見た目を目で確かめるためのもので、動きの検証は各機能のUIテストで行う。
/// 中身は試作用の決まったデータ（`--ui-testing`）で、サーバー・位置情報・カメラは使わない。
/// 名前の番号は並べる順。書き出したあとに文字化けしないよう、名前は英数字にする。
@MainActor
final class ScreenGalleryUITests: XCTestCase {
    private var app: XCUIApplication!

    func testCaptureAuthScreens() throws {
        launch(["--auth-ui-testing"])
        // 電車は走り続けるので、テストの間は止まった絵で撮る
        shoot("01_welcome", screen: "screen.auth.welcome")
        app.buttons["auth.sign-in"].tap()
        shoot("02_sign-in", screen: "screen.auth.sign-in")

        launch(["--auth-ui-testing"])
        app.buttons["auth.sign-up"].tap()
        shoot("03_sign-up", screen: "screen.auth.sign-up")

        launch(["--auth-ui-testing"])
        app.buttons["auth.sign-in"].tap()
        XCTAssertTrue(app.buttons["auth.password-reset"].waitForExistence(timeout: 5))
        app.buttons["auth.password-reset"].tap()
        shoot("04_password-reset", screen: "screen.auth.password-reset")
    }

    /// 走っている電車と、流れてくる洗濯ものの、時刻を決めた1枚ずつ
    func testCaptureWelcomeTrainPoses() throws {
        let shots = [
            ("05_welcome-train-in", "2.2"), ("06_welcome-train-middle", "6.8"), ("07_welcome-train-out", "12.2"),
            ("08_welcome-laundry", "15.4"), ("09_welcome-laundry-cat", "19.2")
        ]
        for (name, time) in shots {
            launch(["--auth-ui-testing", "--scene-time=\(time)"])
            shoot(name, screen: "screen.auth.welcome")
        }
    }

    func testCaptureTodayAndGroupScreens() throws {
        launch()
        shoot("10_today", screen: "screen.today")
        app.buttons["tab.groups"].tap()
        shoot("11_groups", screen: "screen.groups")

        app.buttons["groups.create"].tap()
        shoot("12_group-create", screen: "screen.group-create")

        launch()
        app.buttons["tab.groups"].tap()
        let row = first(withPrefix: "group.row.")
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        row.tap()
        shoot("13_group-detail", screen: "screen.group-detail")

        // グループの設定は、持ち主のときだけメニューに出る。出ないデータなら撮らずに進む
        // 上のバーのメニューは、ふつうの tap() だと「見える所まで動かす」処理で失敗するので、位置を指定して押す
        app.buttons["group.menu"].coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        let settings = app.buttons["グループ設定"]
        if settings.waitForExistence(timeout: 3) {
            settings.tap()
            shoot("14_group-settings", screen: "screen.group-settings")
        }
    }

    func testCaptureMapAndPhotoScreens() throws {
        launch(["--ar-sensor-ui-testing"])
        app.buttons["tab.map"].tap()
        // 地図の絵が読み込まれるのを少し待つ
        shoot("21_map-ar-sensor", screen: "screen.map", settle: 4)

        launch()
        app.buttons["tab.map"].tap()
        shoot("20_map", screen: "screen.map", settle: 4)
        app.buttons["map.photo-list.button"].tap()
        shoot("22_photo-list", screen: "screen.photo-list")
        let photo = first(withPrefix: "map.photo-row")
        XCTAssertTrue(photo.waitForExistence(timeout: 5))
        photo.tap()
        shoot("23_photo-detail", screen: "screen.photo-detail")

        launch()
        app.buttons["tab.map"].tap()
        XCTAssertTrue(app.buttons["map.nearest-photo"].waitForExistence(timeout: 5))
        app.buttons["map.nearest-photo"].tap()
        shoot("26_photo-detail-full", screen: "screen.photo-detail")

        launch()
        app.buttons["tab.map"].tap()
        app.buttons["map.spatial-ar-drawing.button"].tap()
        shoot("24_spatial-drawing", screen: "screen.spatial-ar-drawing")

        launch()
        app.buttons["tab.map"].tap()
        app.buttons["map.ar-preview.button"].tap()
        shoot("25_ar-preview", screen: "screen.ar-preview")
    }

    func testCapturePostingScreens() throws {
        launch()
        app.buttons["tab.map"].tap()
        app.buttons["map.post.button"].tap()
        shoot("30_posting-capture", screen: "screen.posting.capture")
        app.buttons["posting.capture.test-fixture"].tap()
        shoot("31_posting-review", screen: "screen.posting.review")
        app.buttons["posting.review.continue"].tap()
        shoot("32_posting-drawing", screen: "screen.posting.drawing")
        app.buttons["posting.drawing.skip"].tap()
        shoot("33_posting-publish", screen: "screen.posting.publish")
        let title = app.textFields["posting.publish.title"]
        XCTAssertTrue(title.waitForExistence(timeout: 5))
        title.tap()
        title.typeText("Test post")
        app.buttons["posting.publish.submit"].tap()
        shoot("34_posting-status", screen: "screen.posting.status")
    }

    func testCaptureNotificationAndProfileScreens() throws {
        launch()
        app.buttons["tab.notifications"].tap()
        shoot("40_notifications", screen: "screen.notifications")
        app.buttons["tab.profile"].tap()
        shoot("50_profile", screen: "screen.profile")
        app.buttons["profile.friends"].tap()
        shoot("52_friends", screen: "screen.friends")
        app.buttons["friends.pending"].tap()
        shoot("53_friend-requests", screen: "screen.friend-requests")

        launch()
        app.buttons["tab.profile"].tap()
        app.buttons["profile.edit"].tap()
        shoot("51_profile-edit", screen: "screen.profile.edit")

        launch()
        app.buttons["tab.profile"].tap()
        app.buttons["profile.history"].tap()
        shoot("54_rakugaki-history", screen: "screen.rakugaki-history")
        let history = first(withPrefix: "history.row.")
        XCTAssertTrue(history.waitForExistence(timeout: 5))
        history.tap()
        shoot("55_rakugaki-approval", screen: "screen.rakugaki-approval")

        launch()
        app.buttons["tab.profile"].tap()
        app.buttons["profile.albums"].tap()
        shoot("56_albums", screen: "screen.albums")
        let album = first(withPrefix: "album.row.")
        XCTAssertTrue(album.waitForExistence(timeout: 5))
        album.tap()
        shoot("57_album-detail", screen: "screen.album-detail")
    }

    // MARK: - 準備

    private func launch(_ extraArguments: [String] = []) {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["--ui-testing"] + extraArguments
        app.launch()
        // 認証の画面にはタブがない。ふだんの起動では、タブが出るまで待つ
        if !extraArguments.contains("--auth-ui-testing") {
            XCTAssertTrue(app.buttons["tab.today"].waitForExistence(timeout: 10))
        }
    }

    /// 画面が出るのを待ち、動きがおさまってから1枚撮る
    private func shoot(_ name: String, screen identifier: String, settle: TimeInterval = 1) {
        let screen = app.descendants(matching: .any).matching(identifier: identifier).firstMatch
        XCTAssertTrue(screen.waitForExistence(timeout: 8), "画面が出ません: \(identifier)")
        Thread.sleep(forTimeInterval: settle)
        let screenshot = XCTAttachment(screenshot: app.screenshot())
        screenshot.name = "gallery_\(name)"
        screenshot.lifetime = .keepAlways
        add(screenshot)
    }

    private func first(withPrefix prefix: String) -> XCUIElement {
        app.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier BEGINSWITH %@", prefix))
            .firstMatch
    }
}
