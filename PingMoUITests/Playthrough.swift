import XCTest

final class Playthrough:XCTestCase {
    @MainActor
    func testIsland() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-uitest","-lang=zh"]
        app.launch()
        func tap(_ name:String) {
            let button = app.buttons[name]
            XCTAssertTrue(button.waitForExistence(timeout:4),name)
            button.tap()
        }
        func point(_ x:Double,_ y:Double) -> XCUICoordinate {
            app.coordinate(withNormalizedOffset:CGVector(dx:x,dy:y))
        }
        tap("赛季战绩")
        tap("返回营地")
        tap("玩法说明")
        tap("知道了")
        tap("换装")
        XCTAssertTrue(app.staticTexts["换装工坊"].waitForExistence(timeout:3))
        tap("机械熊")
        tap("橘猫")
        tap("关闭换装工坊")
        tap("联机大厅")
        XCTAssertTrue(app.buttons["创建房间"].waitForExistence(timeout:3))
        tap("关闭")
        tap("自由模式")
        tap("握稳出发")
        XCTAssertTrue(app.buttons["暂停"].waitForExistence(timeout:3))
        // A tap and a swipe may neither teleport nor activate digging.
        point(0.42,0.4).tap()
        app.swipeRight()
        XCTAssertFalse(app.buttons["取消挖掘"].exists)
        app.buttons["原地挖宝"].tap()
        XCTAssertTrue(app.buttons["取消挖掘"].waitForExistence(timeout:3))
        point(0.4,0.91).press(forDuration:3.2)
        XCTAssertTrue(app.buttons["取消挖掘"].exists)
        tap("取消挖掘")
        tap("暂停")
        tap("校准并继续")
        tap("暂停")
        tap("结束本局")
        tap("再来一局")
        if app.buttons["握稳出发"].exists { tap("握稳出发") }
        tap("暂停")
        tap("结束本局")
        tap("返回营地")
        XCTAssertTrue(app.buttons["自由模式"].waitForExistence(timeout:3))
    }

    @MainActor
    func testExtraction() {
        let app = XCUIApplication()
        app.launchArguments = ["-play","-fixture","-lang=zh"]
        app.launch()
        XCTAssertTrue(app.staticTexts["撤离中 · 保持在圈内"].waitForExistence(timeout:5))
        XCTAssertTrue(app.staticTexts["撤离成功"].waitForExistence(timeout:9))
        XCTAssertTrue(app.staticTexts["2 件"].exists)
        app.buttons["返回营地"].tap()
        app.buttons["自由模式"].tap()
        app.buttons.matching(NSPredicate(format:"label CONTAINS '自由混战'")).firstMatch.tap()
        app.buttons["握稳出发"].tap()
        XCTAssertTrue(app.buttons["暂停"].waitForExistence(timeout:5))
        XCTAssertFalse(app.buttons["原地挖宝"].exists)
        app.buttons["街区地图"].tap()
        XCTAssertTrue(app.buttons["收起地图"].waitForExistence(timeout:3))
        let map = XCTAttachment(screenshot:app.screenshot())
        map.name = "DistrictMap"
        map.lifetime = .keepAlways
        add(map)
        app.buttons["收起地图"].tap()
    }
    @MainActor
    func testOverseas() {
        let app = XCUIApplication()
        app.launchArguments = ["-lang=en"]
        app.launch()
        func tap(_ name:String) {
            let button = app.buttons[name]
            XCTAssertTrue(button.waitForExistence(timeout:5), name)
            button.tap()
        }
        tap("Train")
        tap("Skip")
        tap("Home")
        tap("Close apartment")
        tap("Trails")
        tap("Aurora")
        XCTAssertTrue(app.staticTexts["Preview only"].waitForExistence(timeout:3))
        tap("Close")
        tap("District tour")
        tap("Start run")
        tap("Pause")
        tap("Leave run")
        tap("Back to camp")
        tap("Settings")
        tap("Play stats")
        XCTAssertTrue(app.switches.firstMatch.waitForExistence(timeout:3))
        tap("Close")
        app.launchArguments = ["-lang=ja","-chapter=6"]
        app.launch()
        XCTAssertTrue(app.buttons["一時停止"].waitForExistence(timeout:5))
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format:"label CONTAINS '装甲'")).firstMatch.waitForExistence(timeout:4))
        app.launchArguments = ["-lang=tw","-habitat"]
        app.launch()
        tap("關閉公寓")
        tap("七區探險")
        tap("關閉")
    }

    @MainActor
    func testRushAndBuddies() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-lang=en"]
        app.launch()
        func tap(_ name:String) {
            let button = app.buttons[name]
            XCTAssertTrue(button.waitForExistence(timeout:5),name)
            button.tap()
        }
        tap("Buddies")
        tap("Bolt")
        tap("Win")
        XCTAssertTrue(app.staticTexts["Hug mode activated."].waitForExistence(timeout:3))
        tap("Momo")
        tap("Rush 30")
        tap("Pinball")
        tap("Brake")
        tap("Relay")
        tap("Start challenge")
        XCTAssertTrue(app.buttons["Pause"].waitForExistence(timeout:4))
        let start = app.coordinate(withNormalizedOffset:.init(dx:0.49,dy:0.72))
        let gate = app.coordinate(withNormalizedOffset:.init(dx:0.5,dy:0.48))
        start.press(forDuration:2.9,thenDragTo:gate)
        app.swipeUp()
        gate.tap()
        let score = app.staticTexts["rush.Score"]
        XCTAssertTrue(score.waitForExistence(timeout:3))
        XCTAssertEqual(score.label,"0")
        tap("Pause")
        tap("Recenter & resume")
        tap("Pause")
        tap("Quit run")
        tap("Close")
        XCTAssertTrue(app.buttons["Free play"].waitForExistence(timeout:3))
    }

    @MainActor
    func testSetupAndRoom() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-lang=en","-option"]
        app.launch()
        let setup = app.buttons.matching(NSPredicate(format:"label CONTAINS 'Grip & flick setup'")).firstMatch
        XCTAssertTrue(setup.waitForExistence(timeout:6))
        setup.tap()
        XCTAssertTrue(app.buttons["Cancel"].waitForExistence(timeout:4))
        app.buttons["Cancel"].tap()
        app.buttons["Close"].tap()
        app.buttons["Home"].tap()
        let dye = app.buttons["Dye"]
        XCTAssertTrue(dye.waitForExistence(timeout:5))
        dye.tap()
        XCTAssertTrue(app.buttons["Cherry"].waitForExistence(timeout:3))
        app.buttons["Cherry"].tap()
        let unlock = app.buttons["Unlock"]
        if unlock.exists && unlock.isEnabled {
            unlock.tap()
            XCTAssertTrue(app.alerts.buttons["Cancel"].waitForExistence(timeout:4))
            app.alerts.buttons["Cancel"].tap()
        }
        app.buttons["Close apartment"].tap()
        XCTAssertTrue(app.buttons["Free play"].waitForExistence(timeout:3))
    }
}
