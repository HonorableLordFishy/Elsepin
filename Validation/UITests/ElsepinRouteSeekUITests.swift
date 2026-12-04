import CoreGraphics
import Foundation
import XCTest

final class ElsepinRouteSeekUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUpWithError() throws { continueAfterFailure = false }
    override func tearDownWithError() throws { app?.terminate() }

    private func launch(_ scenario: String, environment: [String: String], fixedCamera: Bool = false) {
        app = XCUIApplication()
        app.launchArguments = ["--elsepin-ui-test"]
        if fixedCamera { app.launchArguments.append("--fixed-camera") }
        app.launchEnvironment = environment
        app.launchEnvironment["ELSEPIN_TEST_SCENARIO"] = scenario
        app.launch()
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        for title in ["Allow", "Allow While Using App", "Allow Once"] {
            let button = springboard.buttons[title]
            if button.waitForExistence(timeout: 2) { button.tap() }
        }
        let start = app.buttons["validation.start"]
        XCTAssertTrue(start.waitForExistence(timeout: 10))
        let ready = XCTNSPredicateExpectation(predicate: NSPredicate(format: "enabled == true"), object: start)
        XCTAssertEqual(XCTWaiter.wait(for: [ready], timeout: 10), .completed)
        start.tap()
    }

    private func waitForCamera(_ condition: @escaping ([Double]) -> Bool) -> [Double] {
        let camera = app.staticTexts["validation.seekViewport"]
        let predicate = NSPredicate { _, _ in
            guard camera.exists else { return false }
            let values = camera.label.split(separator: ",").compactMap { Double($0) }
            return values.count == 3 && condition(values)
        }
        let reading = XCTNSPredicateExpectation(predicate: predicate, object: camera)
        XCTAssertEqual(XCTWaiter.wait(for: [reading], timeout: 10), .completed, "Camera reading: \(camera.label)")
        return camera.label.split(separator: ",").compactMap { Double($0) }
    }

    private func openPausedRoute(outcome: String) {
        launch("route-directions-step", environment: ["ELSEPIN_TEST_SEEK_RESULT": outcome])
        let pause = app.buttons["session.pause"]
        XCTAssertTrue(pause.waitForExistence(timeout: 10))
        pause.tap()
    }

    private func submitDistantJump() -> XCUIElement {
        let directions = app.buttons["map.routeInstruction"]
        XCTAssertTrue(directions.waitForExistence(timeout: 10))
        directions.tap()
        let origin = app.staticTexts["map.fullRouteInstruction"]
        XCTAssertTrue(origin.exists)
        XCTAssertTrue((origin.value as? String ?? "").contains("Start of route"))
        app.buttons["directions.step.2"].tap()
        let confirm = app.buttons["directions.confirmJump"]
        let enabled = XCTNSPredicateExpectation(predicate: NSPredicate(format: "enabled == true"), object: confirm)
        XCTAssertEqual(XCTWaiter.wait(for: [enabled], timeout: 10), .completed)
        confirm.tap()
        let release = app.buttons["validation.releaseRouteSeekWrite"]
        XCTAssertTrue(release.waitForExistence(timeout: 10))
        return release
    }

    func testPausedJumpWaitsForAcknowledgementAndKeepsDetailZoom() {
        openPausedRoute(outcome: "accept")
        let start = waitForCamera { $0[0] < 150 && $0[1] < 150 }
        let release = submitDistantJump()
        _ = waitForCamera { abs($0[0] - start[0]) < 25 && abs($0[2] - start[2]) < 25 }
        release.tap()
        _ = waitForCamera { $0[0] > 700 && $0[1] < 80 && abs($0[2] - start[2]) < 50 }
        XCTAssertTrue(app.buttons["Undo last route jump"].exists)
    }

    func testBackwardJumpRefreshesChangedLeadAndRevealsEarlierPoint() {
        openPausedRoute(outcome: "accept")
        submitDistantJump().tap()
        let later = waitForCamera { $0[0] > 700 && $0[1] < 80 }
        let directions = app.buttons["map.routeInstruction"]
        directions.tap()
        let earlier = app.buttons["map.fullRouteInstruction"]
        XCTAssertTrue(earlier.waitForExistence(timeout: 5))
        earlier.tap()
        XCTAssertTrue(app.staticTexts["Earlier on the route"].waitForExistence(timeout: 5))
        let increment = app.steppers["directions.leadTime"].buttons["Increment"]
        XCTAssertTrue(increment.waitForExistence(timeout: 5))
        increment.tap()
        let confirm = app.buttons["directions.confirmJump"]
        XCTAssertEqual(confirm.label, "Jump 5 seconds before this step")
        XCTAssertTrue(confirm.isEnabled)
        confirm.tap()
        _ = waitForCamera { later[0] - $0[0] > 400 && $0[1] < 80 && abs($0[2] - later[2]) < 50 }
    }

    func testFailedJumpLeavesTheCameraWhereItWas() {
        openPausedRoute(outcome: "fail")
        let start = waitForCamera { $0[0] < 150 && $0[1] < 150 }
        let release = submitDistantJump()
        release.tap()
        XCTAssertTrue(release.waitForNonExistence(timeout: 10))
        if app.alerts.buttons["OK"].waitForExistence(timeout: 3) { app.alerts.buttons["OK"].tap() }
        _ = waitForCamera { abs($0[0] - start[0]) < 25 && abs($0[2] - start[2]) < 25 }
        XCTAssertFalse(app.buttons["Undo last route jump"].exists)
    }

    func testJumpInOverviewKeepsFitAndReturnsToAcknowledgedPoint() {
        openPausedRoute(outcome: "accept")
        let detail = waitForCamera { $0[0] < 150 && $0[1] < 150 }
        app.buttons["Route overview"].tap()
        let fit = waitForCamera { $0[2] > detail[2] * 1.2 }
        submitDistantJump().tap()
        XCTAssertTrue(app.buttons["Undo last route jump"].waitForExistence(timeout: 10))
        _ = waitForCamera { abs($0[2] - fit[2]) < 50 }
        app.buttons["Return to route detail"].tap()
        _ = waitForCamera { $0[0] > 700 && $0[1] < 80 && abs($0[2] - detail[2]) < 50 }
    }

    func testNewMapPanWinsOverAcknowledgedJump() {
        openPausedRoute(outcome: "accept")
        let start = waitForCamera { $0[0] < 150 && $0[1] < 150 }
        let release = submitDistantJump()
        let area = app.coordinate(withNormalizedOffset: CGVector(dx: 0.46, dy: 0.50))
        area.press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.72, dy: 0.50)))
        let browsed = waitForCamera { abs($0[0] - start[0]) > 50 }
        release.tap()
        XCTAssertTrue(app.buttons["Undo last route jump"].waitForExistence(timeout: 10))
        _ = waitForCamera { abs($0[0] - browsed[0]) < 25 && $0[1] > 400 }
    }

    func testTightTurnFixtureRecordsLowerSpeedReference() throws {
        try exerciseTightTurns([(25, "close", true), (85, "close", true)])
    }

    func testTightTurnsAt185MPHWithFixedAndFollowingCamera() throws {
        try exerciseTightTurns(tightTurnCameraCases(mph: 185))
    }

    func testTightTurnsAt200MPHWithFixedAndFollowingCamera() throws {
        try exerciseTightTurns(tightTurnCameraCases(mph: 200))
    }

    private func tightTurnCameraCases(mph: Int) -> [(mph: Int, zoom: String, fixed: Bool)] {
        [(mph, "close", true), (mph, "close", false), (mph, "wide", true), (mph, "wide", false)]
    }

    private func exerciseTightTurns(_ fixtures: [(mph: Int, zoom: String, fixed: Bool)]) throws {
        struct Write: Decodable {
            let latitude: Double
            let longitude: Double
            let startedAt: Double
            let confirmedAt: Double
        }
        for fixture in fixtures {
            launch("route-tight-turns", environment: ["ELSEPIN_TEST_TIGHT_TURN_MPH": String(fixture.mph),
                "ELSEPIN_TEST_TIGHT_TURN_CAMERA": fixture.zoom], fixedCamera: fixture.fixed)
            let read = app.buttons["validation.readPlaybackTrace"]
            let value = app.staticTexts["validation.playbackTrace"]
            XCTAssertTrue(read.waitForExistence(timeout: 10))
            var writes: [Write] = []
            for _ in 0..<8 where writes.count < 8 {
                read.tap()
                writes = (try? JSONDecoder().decode([Write].self, from: Data(value.label.utf8))) ?? []
                if writes.count < 8 { RunLoop.current.run(until: Date().addingTimeInterval(0.5)) }
            }
            XCTAssertGreaterThanOrEqual(writes.count, 8)
            XCTAssertTrue(zip(writes, writes.dropFirst()).allSatisfy { pair in
                pair.0.confirmedAt <= pair.1.startedAt && pair.0.longitude <= pair.1.longitude + 0.00000001
            })
            guard let first = writes.first, let last = writes.last else { return XCTFail("Missing writes") }
            XCTAssertGreaterThan(last.longitude, first.longitude)
            let cameraMode = fixture.fixed ? "fixed" : "follow"
            let captureName = "tight-turns-\(fixture.mph)-\(fixture.zoom)-\(cameraMode)"
            let trace = XCTAttachment(string: value.label)
            trace.name = captureName + "-writes"
            trace.lifetime = .keepAlways
            add(trace)
            app.buttons["validation.readTurnCapture"].tap()
            let capture = app.staticTexts["validation.turnCapture"]
            let recorded = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label CONTAINS %@", "route_turn_capture_finished"),
                                                    object: capture)
            XCTAssertEqual(XCTWaiter.wait(for: [recorded], timeout: 10), .completed)
            XCTAssertTrue(capture.label.contains("map,"), "Expected projected marker/camera samples")
            XCTAssertTrue(capture.label.contains("write,"), "Expected acknowledged writes")
            try emitTightTurnMeasurement(capture.label, mph: fixture.mph, zoom: fixture.zoom, camera: cameraMode)
            let viewportTrace = XCTAttachment(string: capture.label)
            viewportTrace.name = captureName + "-viewport"
            viewportTrace.lifetime = .keepAlways
            add(viewportTrace)
            let screenshot = XCTAttachment(screenshot: app.screenshot())
            screenshot.name = captureName + "-map"
            screenshot.lifetime = .keepAlways
            add(screenshot)
            app.terminate()
        }
    }

    private func emitTightTurnMeasurement(_ capture: String, mph: Int, zoom: String, camera: String) throws {
        var writes: [[Int]] = [], viewports: [[Int]] = []
        for line in capture.split(separator: "\n") {
            guard let record = try JSONSerialization.jsonObject(with: Data(line.utf8)) as? [String: Any],
                  record["event"] as? String == "route_turn_capture_samples",
                  let details = record["details"] as? [String: String], let samples = details["samples"] else { continue }
            for sample in samples.split(separator: "\n") {
                let fields = sample.split(separator: ",")
                let numbers = fields.dropFirst().compactMap { Int($0) }
                if fields.first == "write", fields.count == 12, numbers.count == 11 { writes.append(numbers) }
                if fields.first == "map", fields.count == 9, numbers.count == 8 { viewports.append(numbers) }
            }
        }
        XCTAssertGreaterThanOrEqual(writes.count, 5)
        XCTAssertGreaterThanOrEqual(viewports.count, 2)
        // Omit locations, diagnostic and route IDs, labels, and screenshots.
        let evidence: [String: Any] = ["mph": mph, "zoom": zoom, "camera": camera,
                                      "write": writes, "map": viewports]
        let json = try JSONSerialization.data(withJSONObject: evidence, options: [.sortedKeys])
        FileHandle.standardError.write(Data("ELSEPIN_TIGHT_TURN ".utf8) + json + Data("\n".utf8))
    }
}
