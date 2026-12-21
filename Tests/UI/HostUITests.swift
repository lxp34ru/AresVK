import CoreGraphics
import XCTest

final class HostUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    private func host(reset: Bool, explicitInteractive: Bool = true) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        if explicitInteractive { app.launchArguments.append("--ares-interactive") }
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
        let expected = on ? "1" : "0"
        let changed = XCTWaiter.wait(for: [XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "value == %@", expected), object: toggle
        )], timeout: 5)
        if changed != .completed { evidence(app, "switch-" + key) }
        XCTAssertEqual(changed, .completed, "Expected switch \(key) = \(expected), actual \(toggle.value ?? "<missing>")")
    }

    private func status(_ expected: String, _ app: XCUIApplication, labelID: String = "host.status",
                        timeout: TimeInterval = 12) {
        let predicate = NSPredicate(format: "label == %@", expected)
        let element = app.staticTexts[labelID]
        let wait = XCTNSPredicateExpectation(predicate: predicate, object: element)
        let result = XCTWaiter.wait(for: [wait], timeout: timeout)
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
        // SpringBoard can report foreground while the app's window remains
        // active. Use another real foreground app if Home kept the host active.
        if app.state != .runningBackground && app.state != .runningBackgroundSuspended {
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
        app.launchArguments = ["--ares-interactive", "-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()
        XCTAssertTrue(app.staticTexts["host.heading"].waitForExistence(timeout:20))
        let coldID = lifecycle(app.staticTexts["host.lifecycle"].label)["id"]
        XCTAssertNotNil(coldID)
        XCTAssertNotEqual(coldID, before["id"], "The cold launch must start a new process")
        for key in ["HidePeerBanner", "NoCallButton", "ShowPlatform"] {
            XCTAssertEqual(app.switches["setting."+key].value as? String, "1")
        }
        tap("nav.messages", app)
        XCTAssertFalse(app.staticTexts["messages.promo"].exists)
        tap("host.reset", app)
        XCTAssertTrue(app.staticTexts["messages.promo"].exists)
        XCTAssertEqual(app.staticTexts["messages.calls"].label, "audio visible; video visible")
    }

    func testSyntheticNavigationBenchmark() {
        let app = host(reset: true, explicitInteractive: false)
        tap("host.benchmark", app)
        let metrics = app.staticTexts["host.metrics"]
        XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: NSPredicate(format:"label == %@", "Benchmark recorded: 60 cycles"), object: metrics)], timeout:20), .completed)
    }

    func testFixtureVideoExportFromScreen() {
        let app = host(reset: false)
        tap("nav.video", app)
        let progress = app.descendants(matching: .any)["video.export.progress"].firstMatch
        XCTAssertFalse(progress.exists)
        tap("row.video_save", app)
        status("Тестовое видео сохранено в «Фото»", app, labelID: "video.export.status", timeout: 40)
        XCTAssertTrue(progress.exists)
        XCTAssertEqual(progress.value as? String, "100%")
        XCTAssertTrue(app.buttons["row.video_save"].isEnabled)
        XCTAssertFalse(app.buttons["row.video_cancel"].exists)
    }

    private let exportFolder = "AresVK Export Tests"

    private func openFiles(_ app: XCUIApplication) -> XCUIElement {
        tap("row.export", app)
        let picker = app.otherElements["Browse View (Picker)"].firstMatch
        let opened = picker.waitForExistence(timeout: 50)
        if !opened { evidence(app, "files-open") }
        XCTAssertTrue(opened, "Native Files browser did not open")
        return picker
    }

    private func cancelFiles(_ picker: XCUIElement, in app: XCUIApplication) {
        let cancel = picker.buttons["Cancel"].firstMatch
        let back = picker.buttons["BackButton"].firstMatch
        let toolbarReady = NSPredicate { _, _ in
            (cancel.exists && cancel.isHittable) || (back.exists && back.isHittable)
        }
        let mounted = XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: toolbarReady, object: picker)],
                                     timeout: 45) == .completed
        if !mounted { evidence(app, "files-toolbar") }
        XCTAssertTrue(mounted, "Files did not mount an actionable toolbar")
        guard mounted else { return }
        // In a nested folder, iOS can expose a Cancel proxy at the coordinates
        // of More even though the toolbar has no visible Cancel button.
        // Move up until Files presents a separate, actionable Cancel button.
        for _ in 0..<3 {
            if cancel.exists && cancel.isHittable { break }
            if back.exists && back.isHittable { back.tap() }
            if cancel.waitForExistence(timeout: 10) && cancel.isHittable { break }
        }
        let available = cancel.exists && cancel.isHittable
        if !available { evidence(app, "files-cancel-button") }
        XCTAssertTrue(available, "Files did not expose a visible Cancel button")
        if available { cancel.tap() }
    }

    private func atExportFolder(_ app: XCUIApplication) -> Bool {
        let browserID = "DOC.browsingRoot Source: com.apple.FileProvider.LocalStorage, Title: \(exportFolder)"
        if app.otherElements[browserID].firstMatch.exists { return true }
        let bar = app.navigationBars["FullDocumentManagerViewControllerNavigationBar"].firstMatch
        return bar.buttons["\(exportFolder), Actions Menu"].exists ||
            bar.staticTexts[exportFolder].exists || app.navigationBars[exportFolder].exists ||
            pickerItem("AresVK Test Folder", in: app, file: true).exists
    }

    private func pickerItem(_ name: String, in app: XCUIApplication, file: Bool = false) -> XCUIElement {
        let fileView = app.collectionViews["File View"].firstMatch
        let prefix = file ? name + "." : name + ", "
        return fileView.cells.matching(NSPredicate(
            format: "identifier == %@ OR identifier BEGINSWITH %@ OR label == %@ OR label BEGINSWITH %@",
            name, prefix, name, name + ", "
        )).firstMatch
    }

    private func openFolderTile(_ folder: XCUIElement, in app: XCUIApplication, until opened: @escaping () -> Bool) {
        for attempt in 0..<2 {
            if opened() { return }
            guard folder.exists && folder.isHittable else { return }
            if attempt > 0 { evidence(app, "files-folder-retry") }
            let icon = folder.images.firstMatch
            let view = app.collectionViews["File View"].firstMatch
            if view.value as? String == "Icon Mode", icon.exists, !icon.frame.isEmpty, folder.frame.contains(icon.frame) {
                // In icon mode the cell extends past the icon and its default
                // hit point can land on the name without opening the folder.
                icon.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
            } else {
                folder.tap()
            }
            let transitioned = XCTWaiter.wait(for: [XCTNSPredicateExpectation(
                predicate: NSPredicate { _, _ in opened() }, object: app
            )], timeout: 8)
            if transitioned == .completed { return }
        }
    }

    private func selectLocalExportFolder(_ app: XCUIApplication) {
        if atExportFolder(app) { return }
        let container = pickerItem("AresVK Test Host", in: app)
        let destination = pickerItem(exportFolder, in: app)
        if !destination.exists && !container.exists {
            // Start in Browse if a previous Files session left a different
            // provider open. Confirm each folder transition before acting again.
            let local = app.descendants(matching: .any).matching(NSPredicate(
                format: "identifier != %@ AND label == %@ AND (elementType == %d OR elementType == %d)",
                "BackButton", "On My iPhone", Int(XCUIElement.ElementType.cell.rawValue),
                Int(XCUIElement.ElementType.button.rawValue)
            )).firstMatch
            for _ in 0..<3 {
                if container.exists || destination.exists { break }
                if local.exists && local.isHittable {
                    local.tap()
                    _ = container.waitForExistence(timeout: 25)
                    break
                }
                let back = app.buttons["BackButton"].firstMatch
                if !back.exists || !back.isHittable { break }
                back.tap()
            }
        }
        if !destination.exists {
            let available = container.waitForExistence(timeout: 30)
            if !available { evidence(app, "files-container") }
            XCTAssertTrue(available, "The local AresVK Test Host container did not mount")
            guard available else { return }
            openFolderTile(container, in: app) {
                (destination.exists && destination.isHittable) || self.atExportFolder(app)
            }
        }
        let available = XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            (destination.exists && destination.isHittable) || self.atExportFolder(app)
        }, object: app)], timeout: 30)
        if atExportFolder(app) { return }
        if available != .completed { evidence(app, "files-container-contents") }
        XCTAssertEqual(available, .completed, "Files did not open the AresVK Test Host container")
        guard available == .completed else { return }
        openFolderTile(destination, in: app) { self.atExportFolder(app) }
        let selected = XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            self.atExportFolder(app)
        }, object: app)], timeout: 25)
        if selected != .completed { evidence(app, "files-destination") }
        XCTAssertEqual(selected, .completed, "The dedicated local fixture directory was not selected")
    }

    private func waitForFilesToClose(in app: XCUIApplication) {
        // The remote picker element can retain its previous snapshot after the
        // system sheet is gone. Query the application anew on every poll and
        // require the real host action to be reachable as well.
        let expectation = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            let current = app.otherElements["Browse View (Picker)"].firstMatch
            let verify = app.buttons["row.verify_export"]
            return !current.exists && verify.exists && verify.isEnabled && verify.isHittable
        }, object: app)
        let closed = XCTWaiter.wait(for: [expectation], timeout: 20)
        if closed != .completed { evidence(app, "files-dismiss") }
        XCTAssertEqual(closed, .completed, "Files remained open")
    }

    func testActualFilesSaveAndBytes() throws {
        let app = host(reset: true)
        tap("nav.music", app)
        let picker = openFiles(app)
        let save = picker.buttons.matching(NSPredicate(format: "identifier == %@ OR label == %@",
                                                       "DOCPicker.actionButton", "Save")).firstMatch
        let ready = save.waitForExistence(timeout: 50)
        if !ready { evidence(app, "files-save-button") }
        XCTAssertTrue(ready, "Files did not expose Save")
        selectLocalExportFolder(app)
        evidence(app, "files-selected-destination")
        // A restored folder title can exist before the File Provider enables
        // writing. Require the exact destination and an actionable native Save.
        let actionable = XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            self.atExportFolder(app) && save.exists && save.isEnabled && save.isHittable
        }, object: app)], timeout: 30)
        if actionable != .completed { evidence(app, "files-save-not-actionable") }
        XCTAssertEqual(actionable, .completed, "Files did not enable Save in the selected fixture directory")
        guard actionable == .completed else { return }
        evidence(app, "files-save-actionable")
        save.tap()
        waitForFilesToClose(in: app)
        status("Export verified", app)
        tap("row.verify_export", app)
        status("Saved WAV bytes verified", app)
        let savedIn = lifecycle(app.staticTexts["host.lifecycle"].label)["id"]
        XCTAssertNotNil(savedIn)
        app.launchArguments = ["--ares-interactive", "-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()
        XCTAssertTrue(app.staticTexts["host.heading"].waitForExistence(timeout:20))
        let checkedIn = lifecycle(app.staticTexts["host.lifecycle"].label)["id"]
        XCTAssertNotNil(checkedIn)
        XCTAssertNotEqual(checkedIn, savedIn, "The byte comparison must run after a cold launch")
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
        // Reopening proves the previous operation released the shared reservation.
        for _ in 0..<2 {
            let picker = openFiles(app)
            cancelFiles(picker, in: app)
            waitForFilesToClose(in: app)
            status("Export cancelled", app)
        }
        tap("row.verify_export", app)
        status("No saved WAV", app)
    }
}
