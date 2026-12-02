import XCTest

final class HostUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    private func host(reset: Bool) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["--ares-interactive", "-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        if reset { app.launchArguments.append("--ares-interactive-reset") }
        app.launch()
        XCTAssertTrue(app.staticTexts["host.heading"].waitForExistence(timeout: 20))
        return app
    }

    private func reveal(_ element: XCUIElement, in app: XCUIApplication) {
        let scroll = app.scrollViews.firstMatch
        for _ in 0..<5 {
            if element.exists && element.isHittable { return }
            scroll.swipeUp()
        }
        for _ in 0..<7 {
            if element.exists && element.isHittable { return }
            scroll.swipeDown()
        }
        XCTAssertTrue(element.exists && element.isHittable, "Element unavailable: \(element)")
    }

    private func tap(_ id: String, _ app: XCUIApplication) {
        let button = app.buttons[id]
        reveal(button, in: app)
        button.tap()
    }

    private func setSwitch(_ key: String, _ on: Bool, _ app: XCUIApplication) {
        let toggle = app.switches["setting."+key]
        reveal(toggle, in: app)
        if (toggle.value as? String == "1") != on { toggle.tap() }
        XCTAssertEqual(toggle.value as? String, on ? "1" : "0")
    }

    private func status(_ expected: String, _ app: XCUIApplication) {
        let predicate = NSPredicate(format: "label == %@", expected)
        let element = app.staticTexts["host.status"]
        let wait = XCTNSPredicateExpectation(predicate: predicate, object: element)
        XCTAssertEqual(XCTWaiter.wait(for: [wait], timeout: 12), .completed)
    }

    func testRealNavigationSettingsBackgroundAndColdLaunch() throws {
        let app = host(reset: true)
        setSwitch("HidePeerBanner", true, app)
        setSwitch("NoCallButton", true, app)
        tap("nav.messages", app)
        XCTAssertTrue(app.staticTexts["messages.warning"].exists)
        XCTAssertFalse(app.staticTexts["messages.promo"].exists)
        XCTAssertEqual(app.staticTexts["messages.calls"].label, "audio hidden; video visible")
        XCUIDevice.shared.press(.home)
        XCTAssertTrue(app.wait(for: .runningBackground, timeout: 15) ||
                      app.state == .runningBackgroundSuspended)
        app.activate()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 15))
        let lifecycle = app.staticTexts["host.lifecycle"]
        let predicate = NSPredicate(format: "label CONTAINS %@", "background=1")
        XCTAssertEqual(XCTWaiter.wait(for:[XCTNSPredicateExpectation(predicate:predicate,object:lifecycle)],timeout:15), .completed)
        XCTAssertEqual(app.staticTexts["messages.calls"].label, "audio hidden; video visible")
        XCTAssertFalse(app.staticTexts["messages.promo"].exists)
        setSwitch("HidePeerBanner", false, app)
        XCTAssertTrue(app.staticTexts["messages.promo"].exists)
        setSwitch("HidePeerBanner", true, app)
        setSwitch("ShowPlatform", true, app)
        tap("nav.profiles", app)
        XCTAssertTrue(app.staticTexts["platform.101"].exists)
        XCTAssertFalse(app.staticTexts["platform.102"].exists)
        app.terminate()
        app.launchArguments = ["--ares-interactive", "-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()
        XCTAssertTrue(app.staticTexts["host.heading"].waitForExistence(timeout:20))
        for key in ["HidePeerBanner", "NoCallButton", "ShowPlatform"] {
            XCTAssertEqual(app.switches["setting."+key].value as? String, "1")
        }
        tap("nav.messages", app)
        XCTAssertFalse(app.staticTexts["messages.promo"].exists)
        tap("host.reset", app)
        XCTAssertTrue(app.staticTexts["messages.promo"].exists)
        XCTAssertEqual(app.staticTexts["messages.calls"].label, "audio visible; video visible")
        tap("host.benchmark", app)
        let metrics = app.staticTexts["host.metrics"]
        XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: NSPredicate(format:"label == %@", "Benchmark recorded: 60 cycles"), object: metrics)], timeout:20), .completed)
    }

    func testActualFilesSaveAndBytes() throws {
        let app = host(reset: true)
        tap("nav.music", app)
        tap("row.export", app)
        let save = app.buttons.matching(NSPredicate(format:"label == %@ OR identifier == %@", "Save", "Save")).firstMatch
        XCTAssertTrue(save.waitForExistence(timeout: 25), "Native Files Save button not found")
        // The test picker requests the dedicated local fixture directory.
        // Do not guess a destination or accept a save elsewhere as success.
        XCTAssertTrue(save.isEnabled)
        save.tap()
        let cancel = app.buttons.matching(NSPredicate(format:"label == %@ OR identifier == %@", "Cancel", "Cancel")).firstMatch
        XCTAssertEqual(XCTWaiter.wait(for:[XCTNSPredicateExpectation(predicate:NSPredicate(format:"exists == false"),object:cancel)],timeout:25), .completed)
        tap("row.verify_export", app)
        status("Saved WAV bytes verified", app)
        app.terminate()
        app.launchArguments = ["--ares-interactive", "-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()
        XCTAssertTrue(app.staticTexts["host.heading"].waitForExistence(timeout:20))
        tap("nav.music", app)
        tap("row.verify_export", app)
        status("Saved WAV bytes verified", app)
    }

    func testMediaActionsAndActualFilesCancel() throws {
        let app = host(reset: true)
        tap("nav.stories", app)
        tap("row.s1", app); status("Разрешённый тестовый материал", app)
        tap("row.s2", app); status("Нет права экспорта", app)
        tap("nav.video", app)
        tap("row.v1", app); status("Разрешённый тестовый материал", app)
        tap("row.v2", app); status("Нет права экспорта", app)
        tap("nav.music", app)
        tap("row.a1", app); status("Разрешённый тестовый материал", app)
        tap("row.a2", app); status("Нет права экспорта", app)
        tap("row.export", app)
        let cancel = app.buttons.matching(NSPredicate(format:"label == %@ OR identifier == %@", "Cancel", "Cancel")).firstMatch
        XCTAssertTrue(cancel.waitForExistence(timeout:25), "Native Files Cancel button not found")
        cancel.tap()
        status("Export cancelled", app)
        // Reopening proves the previous operation released the shared reservation.
        tap("row.export", app)
        XCTAssertTrue(cancel.waitForExistence(timeout:25))
        cancel.tap()
        status("Export cancelled", app)
    }
}
