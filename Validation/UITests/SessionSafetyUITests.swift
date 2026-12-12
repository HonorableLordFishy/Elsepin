import XCTest

@MainActor
final class SessionSafetyUITests: XCTestCase {
    private let app = XCUIApplication()

    override func setUpWithError() throws { continueAfterFailure = false }

    private func launch(_ flags: [String], scenario: String = "empty") {
        app.launchArguments = ["--elsepin-ui-test", "--dark", "--stop-wifi", "--guided-capture"] + flags
        app.launchEnvironment["ELSEPIN_TEST_SCENARIO"] = scenario
        app.launch()
        dismissPermission()
        let ready = flags.contains("--start-spotlight") ? app.buttons["tour.next"] : app.tabBars.buttons["Settings"]
        XCTAssertTrue(ready.waitForExistence(timeout: 18))
    }

    private func dismissPermission() {
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        for name in ["Allow While Using App", "Allow Once", "Allow", "Keep Only While Using"] {
            let button = springboard.alerts.buttons[name]
            if button.exists && button.isHittable { button.tap() }
        }
    }

    private func ready(_ element: XCUIElement, timeout: TimeInterval = 12) {
        let predicate = NSPredicate(format: "exists == true AND hittable == true")
        let wait = XCTNSPredicateExpectation(predicate: predicate, object: element)
        XCTAssertEqual(XCTWaiter.wait(for: [wait], timeout: timeout), .completed, element.description)
    }

    private func capture(_ name: String) {
        Thread.sleep(forTimeInterval: 0.7)
        let shot = XCTAttachment(data: app.screenshot().pngRepresentation, uniformTypeIdentifier: "public.png")
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }

    private func tour(simple: Bool) {
        launch(["--start-spotlight"] + (simple ? ["--tour-simple"] : []))
        let prefix = simple ? "S" : "A"
        let next = app.buttons["tour.next"].firstMatch
        for i in 1...6 {
            let step = app.staticTexts["tour.step.\(i)"].firstMatch
            ready(step)
            if i == 1 {
                Thread.sleep(forTimeInterval: 1.4)
                dismissPermission()
            }
            if i >= 4 {
                let title = ["Appearance", "Connection", "Session safety"][i - 4]
                capture(prefix + "0\(i)-a-find-" + title)
                ready(next)
                next.tap()
                XCTAssertTrue(app.navigationBars[title].waitForExistence(timeout: 10))
                ready(step)
                if i == 4 {
                    let picker = app.segmentedControls["appearance.mapView"]
                    let option = picker.buttons[simple ? "Simple" : "Advanced"]
                    ready(option)
                    XCTAssertTrue(option.isSelected)
                    XCTAssertLessThan(picker.frame.maxY, step.frame.minY)
                }
            }
            capture(prefix + "0\(i)-b-step")
            ready(next)
            next.tap()
        }
        XCTAssertTrue(next.waitForNonExistence(timeout: 6))
        ready(app.tabBars.buttons["Settings"])
        app.tabBars.buttons["Settings"].tap()
        let replay = app.buttons["settings.replayTour"]
        ready(replay)
        replay.tap()
        ready(app.buttons["tour.skip"])
        app.buttons["tour.skip"].tap()
        XCTAssertTrue(next.waitForNonExistence(timeout: 6))
    }

    func testSimpleTour() { tour(simple: true) }
    func testAdvancedTour() { tour(simple: false) }

    private func startHold(_ args: String...) {
        launch(args, scenario: "held-location")
        let teleport = app.buttons["Teleport"].firstMatch
        ready(teleport)
        teleport.tap()
        let allow = XCUIApplication(bundleIdentifier: "com.apple.springboard").alerts.buttons["Allow"]
        if allow.waitForExistence(timeout: args.contains("--wait-clear") ? 1 : 3) { allow.tap() }
        dismissPermission()
    }

    func testCheckInAndSafetySettings() {
        startHold("--check-in-due")
        ready(app.buttons["safety.keep"])
        XCTAssertTrue(app.staticTexts["safety.noLimit"].exists)
        capture("T01-hourly-sheet")
        app.buttons["safety.keep"].tap()
        ready(app.buttons["session.stop"])
        app.tabBars.buttons["Settings"].tap()
        let entry = app.buttons["settings.sessionSafety"]
        ready(entry)
        entry.tap()
        XCTAssertTrue(app.navigationBars["Session safety"].waitForExistence(timeout: 7))
        capture("T02-active-without-limit")
        let limit = app.buttons["safety.limit"].firstMatch
        ready(limit)
        limit.tap()
        let two = app.buttons["2 hours"].firstMatch
        ready(two)
        capture("T03-auto-stop-options")
        two.tap()
        capture("T04-active-deadline")
        let check = app.buttons["safety.interval"].firstMatch
        ready(check)
        check.tap()
        let half = app.buttons["30 minutes"].firstMatch
        ready(half)
        XCTAssertFalse(app.buttons["Off"].isHittable)
        capture("T05-check-in-options")
        half.tap()
    }

    func testReviewSafetyNotice() {
        launch([])
        let settings = app.tabBars.buttons["Settings"]
        ready(settings)
        dismissPermission()
        settings.tap()
        let limits = app.buttons["settings.sessionSafety"]
        if !limits.waitForExistence(timeout: 5), !settings.isSelected {
            dismissPermission()
            settings.tap()
        }
        ready(limits)
        capture("settings-safety-directory")
        // NavigationLink may be exposed as a cell, a link or its text by iOS.
        let notice = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label CONTAINS[c] %@", "Safety notice")).firstMatch
        if notice.waitForExistence(timeout: 4), notice.isHittable {
            notice.tap()
        } else {
            // The visible notice is the middle row between these two controls.
            let replay = app.buttons["settings.replayTour"]
            ready(replay)
            let point = CGPoint(x: limits.frame.midX, y: (limits.frame.maxY + replay.frame.minY) / 2)
            app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: point.x, dy: point.y)).tap()
        }
        ready(app.staticTexts["safety.title"])
        XCTAssertFalse(app.buttons["safety.acknowledge"].exists)
        XCTAssertFalse(app.buttons["safety.continue"].exists)
        capture("T10-review-notice")
        app.buttons["safety.terms"].tap()
        XCTAssertTrue(app.staticTexts["welcome.legal.terms"].waitForExistence(timeout: 8))
    }

    func testCheckInWithDeadline() {
        startHold("--check-in-due", "--check-in-with-limit")
        ready(app.buttons["safety.promptStop"])
        XCTAssertTrue(app.staticTexts["safety.limitTime"].exists)
        XCTAssertFalse(app.staticTexts["safety.noLimit"].exists)
        capture("T07-check-in-deadline")
        app.buttons["safety.promptStop"].tap()
        XCTAssertTrue(app.buttons["session.stop"].waitForNonExistence(timeout: 6))
    }

    func testUnconfirmedClear() {
        startHold("--auto-stop-due", "--wait-clear", "--fail-clear")
        XCTAssertTrue(app.staticTexts["Time limit reached"].waitForExistence(timeout: 5))
        capture("T08-checking")
        XCTAssertTrue(app.buttons["safety.retry"].waitForExistence(timeout: 14))
        XCTAssertFalse(app.staticTexts["safety.cleared"].exists)
        capture("T09-unconfirmed")
    }

    func testAutoStopClears() {
        startHold("--auto-stop-due")
        XCTAssertTrue(app.staticTexts["safety.cleared"].waitForExistence(timeout: 14))
        capture("T06-limit-reached")
        app.buttons["Done"].firstMatch.tap()
        XCTAssertTrue(app.buttons["session.stop"].waitForNonExistence(timeout: 6))
    }
}
