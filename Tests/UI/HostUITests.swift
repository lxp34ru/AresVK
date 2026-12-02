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
        let result = XCTWaiter.wait(for: [wait], timeout: 12)
        if result != .completed { evidence(app, "status-mismatch") }
        XCTAssertEqual(result, .completed, "Expected \(expected), actual \(element.exists ? element.label : "<missing>")")
    }

    private func evidence(_ app: XCUIApplication, _ name: String) {
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = name + "-screen"; shot.lifetime = .keepAlways; add(shot)
        let tree = XCTAttachment(string: app.debugDescription)
        tree.name = name + "-accessibility"; tree.lifetime = .keepAlways; add(tree)
    }

    private func lifecycle(_ label: String) -> [String: String] {
        var result: [String: String] = [:]
        for field in label.split(separator: " ") {
            let pair = field.split(separator: "=", maxSplits: 1)
            if pair.count == 2 { result[String(pair[0])] = String(pair[1]) }
        }
        return result
    }

    func testRealNavigationSettingsBackgroundAndColdLaunch() throws {
        let app = host(reset: true)
        setSwitch("HidePeerBanner", true, app)
        setSwitch("NoCallButton", true, app)
        tap("nav.messages", app)
        XCTAssertTrue(app.staticTexts["messages.warning"].exists)
        XCTAssertFalse(app.staticTexts["messages.promo"].exists)
        XCTAssertEqual(app.staticTexts["messages.calls"].label, "audio hidden; video visible")
        let lifecycleLabel = app.staticTexts["host.lifecycle"]
        let before = lifecycle(lifecycleLabel.label)
        XCTAssertNotNil(before["id"])
        XCTAssertNotNil(Int(before["active"] ?? ""))
        XCTAssertNotNil(Int(before["background"] ?? ""))
        XCUIDevice.shared.press(.home)
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        // XCTest's transient app state alone is not reliable. If Home does
        // not expose SpringBoard, switch to Settings as a real foreground app.
        if !springboard.wait(for: .runningForeground, timeout: 8) &&
            app.state != .runningBackground && app.state != .runningBackgroundSuspended {
            let settings = XCUIApplication(bundleIdentifier: "com.apple.Preferences")
            settings.activate()
            XCTAssertTrue(settings.wait(for: .runningForeground, timeout: 15))
        }
        app.activate()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 15))
        let predicate = NSPredicate { _, _ in
            guard lifecycleLabel.exists else { return false }
            let after = self.lifecycle(lifecycleLabel.label)
            return after["id"] == before["id"] &&
                (Int(after["background"] ?? "") ?? -1) > (Int(before["background"] ?? "") ?? -1) &&
                (Int(after["active"] ?? "") ?? -1) > (Int(before["active"] ?? "") ?? -1)
        }
        let returned = XCTWaiter.wait(for:[XCTNSPredicateExpectation(predicate:predicate,object:lifecycleLabel)],timeout:15)
        if returned != .completed { evidence(app, "lifecycle-return") }
        XCTAssertEqual(returned, .completed, "Before \(before), after \(lifecycleLabel.label)")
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

    private func folderTitle(_ name: String, _ app: XCUIApplication) -> Bool {
        app.navigationBars[name].exists || app.navigationBars.staticTexts[name].exists
    }

    private func tapLocation(_ name: String, _ app: XCUIApplication) -> Bool {
        let candidates = [app.cells[name], app.cells.containing(.staticText, identifier: name).firstMatch,
                          app.buttons[name], app.staticTexts[name]]
        for element in candidates {
            if element.exists && element.isHittable { element.tap(); return true }
        }
        return false
    }

    private func selectLocalExportFolder(_ app: XCUIApplication) {
        let folder = "AresVK Export Tests"
        if folderTitle(folder, app) { return }
        // directoryURL is a hint, not proof of the active provider. Explicitly
        // locate the fixture folder using only exact system accessibility labels.
        for _ in 0..<4 {
            if folderTitle(folder, app) { return }
            if tapLocation(folder, app) { break }
            if tapLocation("AresVK Test Host", app) || tapLocation("AresVKFixture", app) { continue }
            if tapLocation("On My iPhone", app) { continue }
            if tapLocation("Browse", app) || tapLocation("Locations", app) { continue }
            break
        }
        if !folderTitle(folder, app) { evidence(app, "files-destination") }
        XCTAssertTrue(folderTitle(folder, app), "The dedicated local fixture directory was not selected")
    }

    func testActualFilesSaveAndBytes() throws {
        let app = host(reset: true)
        tap("nav.music", app)
        tap("row.export", app)
        let save = app.buttons.matching(NSPredicate(format:"label == %@ OR identifier == %@", "Save", "Save")).firstMatch
        XCTAssertTrue(save.waitForExistence(timeout: 25), "Native Files Save button not found")
        selectLocalExportFolder(app)
        evidence(app, "files-selected-destination")
        XCTAssertTrue(save.isEnabled)
        save.tap()
        let cancel = app.buttons.matching(NSPredicate(format:"label == %@ OR identifier == %@", "Cancel", "Cancel")).firstMatch
        XCTAssertEqual(XCTWaiter.wait(for:[XCTNSPredicateExpectation(predicate:NSPredicate(format:"exists == false"),object:cancel)],timeout:25), .completed)
        // The document callback must finish before asking for the actual
        // destination bytes. The local-file verification remains mandatory.
        let exportStatus = app.staticTexts["host.status"]
        let finished = NSPredicate(format:"label == %@ OR label == %@", "Export verified", "Export destination unverified")
        let finishedResult = XCTWaiter.wait(for:[XCTNSPredicateExpectation(predicate:finished,object:exportStatus)],timeout:15)
        if finishedResult != .completed { evidence(app, "files-delegate") }
        XCTAssertEqual(finishedResult, .completed)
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
