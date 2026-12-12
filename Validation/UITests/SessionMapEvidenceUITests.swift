import Foundation
import XCTest

/// The validation app uses the simulator adapter. Keep its test-data banner
/// in every capture and exercise the same map controls as a regular session.
final class SessionMapEvidenceUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    override func tearDownWithError() throws {
        app?.terminate()
    }

    func testSimpleRoute() {
        captureRoute(simple: true, moving: "M01-simple-moving", paused: "M02-simple-paused",
                     menu: "M07-simple-route-actions")
    }

    func testSimpleLocation() {
        captureHold(simple: true, name: "M03-simple-holding")
    }

    func testAdvancedRoute() {
        captureRoute(simple: false, moving: "M04-advanced-moving", paused: "M05-advanced-paused",
                     menu: "M08-advanced-route-actions")
    }

    func testAdvancedLocation() {
        captureHold(simple: false, name: "M06-advanced-holding")
    }

    private func launch(_ scenario: String) {
        app?.terminate()
        app = XCUIApplication()
        app.launchArguments = ["--elsepin-ui-test", "--dark", "--stop-wifi"]
        app.launchEnvironment["ELSEPIN_TEST_SCENARIO"] = scenario
        app.launch()
        let system = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        if scenario == "route-directions-demo" {
            let allow = system.alerts.buttons["Allow"]
            if allow.waitForExistence(timeout: 3) { allow.tap() }
        }
        for name in ["Allow While Using App", "Allow Once", "Allow", "Keep Only While Using"] {
            let button = system.alerts.buttons[name]
            if button.exists { button.tap() }
        }
        XCTAssertTrue(app.staticTexts["validation.banner"].waitForExistence(timeout: 20))
    }

    private func ready(_ button: XCUIElement) {
        let available = XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "exists == true AND enabled == true AND hittable == true"),
            object: button)
        XCTAssertEqual(XCTWaiter.wait(for: [available], timeout: 12), .completed)
    }

    private func playback(_ action: String) -> XCUIElement {
        let button = app.buttons.matching(NSPredicate(
            format: "identifier == 'session.pause' AND label == %@", action)).firstMatch
        ready(button)
        return button
    }

    private func selectSimple() {
        app.tabBars.buttons["Settings"].tap()
        let appearance = app.buttons["settings.appearance"]
        XCTAssertTrue(appearance.waitForExistence(timeout: 8))
        appearance.tap()
        XCTAssertTrue(app.navigationBars["Appearance"].waitForExistence(timeout: 8))
        let simple = app.segmentedControls["appearance.mapView"].buttons["Simple"]
        if !simple.isHittable { app.collectionViews.firstMatch.swipeUp() }
        ready(simple)
        simple.tap()
        XCTAssertTrue(simple.isSelected)
        app.tabBars.buttons["Map"].tap()
    }

    private func captureRoute(simple: Bool, moving: String, paused: String, menu: String) {
        launch("route-directions-demo")
        let start = app.buttons["validation.start"]
        ready(start)
        start.tap()

        // The native turn review jumps to the interior bend of Hudson
        // Greenway. Starting at the origin would give an empty progress bar.
        let instruction = app.buttons["map.routeInstruction"]
        ready(instruction)
        playback("Pause").tap()
        _ = playback("Resume")
        instruction.tap()
        let turn = app.buttons["directions.step.1"]
        ready(turn)
        turn.tap()
        let jump = app.buttons["directions.confirmJump"]
        ready(jump)
        jump.tap()
        let undo = app.buttons["Undo last route jump"]
        XCTAssertTrue(undo.waitForExistence(timeout: 8))
        if simple { selectSimple() }
        playback("Resume").tap()
        let pause = playback("Pause")
        XCTAssertTrue(undo.waitForNonExistence(timeout: 15))
        XCTAssertEqual(app.buttons["route.destinationName"].label, "Hudson Greenway")
        let actions = app.buttons["route.actions"]
        ready(actions)
        let progress = app.descendants(matching: .any)["Route progress"].firstMatch
        XCTAssertEqual(progress.exists, !simple)
        capture(moving, header: instruction, controls: [pause, actions])
        pause.tap()
        let resume = playback("Resume")
        capture(paused, header: instruction, controls: [resume, actions])

        actions.tap()
        let movement = app.buttons["Mode & speed"]
        XCTAssertTrue(movement.waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["End route and hold location"].exists)
        // Native menus temporarily block the map controls under them.
        Thread.sleep(forTimeInterval: 0.7)
        attachScreenshot(menu)
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.06, dy: 0.18)).tap()
        XCTAssertTrue(movement.waitForNonExistence(timeout: 5))
        ready(resume)
        ready(app.buttons["session.stop"])
    }

    private func captureHold(simple: Bool, name: String) {
        launch("held-location")
        if simple { selectSimple() }
        let teleport = app.buttons[simple ? "simple.teleport" : "Teleport"]
        ready(teleport)
        teleport.tap()
        let allow = XCUIApplication(bundleIdentifier: "com.apple.springboard").alerts.buttons["Allow"]
        if allow.waitForExistence(timeout: 2) { allow.tap() }
        XCTAssertTrue(app.staticTexts["Holding location"].waitForExistence(timeout: 12))
        let follow = app.buttons["map.follow"]
        ready(follow)
        follow.tap()
        let marker = app.descendants(matching: .any)["map.heldLocationMarker"].firstMatch
        XCTAssertTrue(marker.waitForExistence(timeout: 10))
        XCTAssertFalse(app.buttons["session.pause"].exists)
        XCTAssertEqual(app.descendants(matching: .any)["simple.holdingCard"].firstMatch.exists, simple)
        capture(name, header: app.buttons["map.whereTo"], controls: [follow, marker])
        app.buttons["map.connectionStatus"].tap()
        let details = app.navigationBars["Connection details"]
        XCTAssertTrue(details.waitForExistence(timeout: 5))
        details.buttons["Done"].tap()
        XCTAssertTrue(details.waitForNonExistence(timeout: 5))
        ready(app.buttons["session.stop"])
    }

    private func capture(_ name: String, header: XCUIElement, controls: [XCUIElement]) {
        let stop = app.buttons["session.stop"]
        let status = app.buttons["map.connectionStatus"]
        ready(stop)
        ready(status)
        // MapKit tile drawing and camera movement can outlast AX readiness.
        Thread.sleep(forTimeInterval: 2)
        XCTAssertTrue(app.staticTexts["validation.banner"].exists)
        XCTAssertTrue(app.tabBars.buttons["Map"].isSelected)
        XCTAssertFalse(app.alerts.firstMatch.exists)
        XCTAssertFalse(app.descendants(matching: .any)["map.distanceLegend"].firstMatch.exists)
        XCTAssertEqual(status.value as? String, "Latest location update accepted")
        XCTAssertEqual(status.frame.midY, header.frame.midY, accuracy: 1)
        XCTAssertGreaterThanOrEqual(status.frame.minX, header.frame.maxX - 1)
        let screen = app.frame
        for control in controls + [header, stop, status] {
            XCTAssertTrue(screen.contains(control.frame))
            XCTAssertFalse(control.frame.isEmpty)
            XCTAssertTrue(control.isHittable)
        }
        attachScreenshot(name)
    }

    private func attachScreenshot(_ name: String) {
        let attachment = XCTAttachment(data: app.screenshot().pngRepresentation,
                                      uniformTypeIdentifier: "public.png")
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
