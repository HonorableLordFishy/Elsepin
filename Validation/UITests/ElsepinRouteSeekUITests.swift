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

    private enum CameraCheckpoint: String {
        case baseline, pending, forward, backward, failed, overviewFitted, overviewAccepted, overviewReturned
        case panned, panPreserved
    }

    private struct CameraReading {
        let revision: Int
        let startOffset: Double
        let acceptedOffset: Double
        let zoom: Double
        let acceptedStartOffset: Double

        init?(_ label: String) {
            let parts = label.split(separator: "|")
            guard parts.count == 5, let revision = Int(parts[0]), revision >= 0,
                  let start = Double(parts[1]), let accepted = Double(parts[2]), let zoom = Double(parts[3]),
                  let travelled = Double(parts[4]), [start, accepted, zoom, travelled].allSatisfy({ $0.isFinite }) else { return nil }
            self.revision = revision
            startOffset = start
            acceptedOffset = accepted
            self.zoom = zoom
            acceptedStartOffset = travelled
        }

        var diagnostic: String {
            ([String(revision)] + [startOffset, acceptedOffset, zoom, acceptedStartOffset].map {
                String(Int(min(50_000_000, max(0, $0.rounded()))))
            }).joined(separator: ",")
        }
    }

    private func waitForCamera(_ checkpoint: CameraCheckpoint,
                               _ condition: @escaping (CameraReading) -> Bool) throws -> CameraReading {
        let camera = app.staticTexts["validation.seekViewport"]
        let latest = app.staticTexts["validation.seekViewportLatest"]
        let predicate = NSPredicate { _, _ in
            guard camera.exists, let reading = CameraReading(camera.label) else { return false }
            return condition(reading)
        }
        let reading = XCTNSPredicateExpectation(predicate: predicate, object: camera)
        let result = XCTWaiter.wait(for: [reading], timeout: 10)
        let settled = camera.exists ? CameraReading(camera.label) : nil
        let current = latest.exists ? CameraReading(latest.label) : nil
        let passed = result == .completed
        let message = "ELSEPIN_UI_SEEK_CAMERA checkpoint=\(checkpoint.rawValue) outcome=\(passed ? "pass" : "fail")"
            + " settled=\(settled?.diagnostic ?? "unavailable") latest=\(current?.diagnostic ?? "unavailable")"
        FileHandle.standardError.write(Data((message + "\n").utf8))
        XCTAssertEqual(result, .completed, message)
        return try XCTUnwrap(settled, message)
    }

    private func baselineCamera() throws -> CameraReading {
        try waitForCamera(.baseline) { $0.startOffset < 150 && $0.acceptedOffset < 150
            && $0.acceptedStartOffset < 150 && (700...1500).contains($0.zoom) }
    }

    private func openPausedRoute(outcome: String) {
        launch("route-directions-step", environment: ["ELSEPIN_TEST_SEEK_RESULT": outcome])
        let pause = app.buttons["session.pause"]
        XCTAssertTrue(pause.waitForExistence(timeout: 10))
        pause.tap()
        let paused = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label == %@ AND enabled == true", "Resume"),
                                               object: pause)
        XCTAssertEqual(XCTWaiter.wait(for: [paused], timeout: 10), .completed)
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

    func testPausedJumpWaitsForAcknowledgementAndKeepsDetailZoom() throws {
        openPausedRoute(outcome: "accept")
        let start = try baselineCamera()
        let release = submitDistantJump()
        let pending = try waitForCamera(.pending) { abs($0.startOffset - start.startOffset) < 25
            && abs($0.zoom - start.zoom) < 25 && abs($0.acceptedStartOffset - start.acceptedStartOffset) < 25 }
        release.tap()
        _ = try waitForCamera(.forward) { $0.revision > pending.revision && $0.acceptedStartOffset > 700
            && $0.startOffset > 700 && $0.acceptedOffset < 80 && abs($0.zoom - start.zoom) < 50 }
        XCTAssertTrue(app.buttons["Undo last route jump"].exists)
    }

    func testBackwardJumpRefreshesChangedLeadAndRevealsEarlierPoint() throws {
        openPausedRoute(outcome: "accept")
        let start = try baselineCamera()
        submitDistantJump().tap()
        let later = try waitForCamera(.forward) { $0.revision > start.revision && $0.acceptedStartOffset > 700
            && $0.startOffset > 700 && $0.acceptedOffset < 80 }
        let directions = app.buttons["map.routeInstruction"]
        directions.tap()
        let earlier = app.buttons["map.fullRouteInstruction"]
        XCTAssertTrue(earlier.waitForExistence(timeout: 5))
        earlier.tap()
        XCTAssertTrue(app.staticTexts["Earlier on the route"].waitForExistence(timeout: 5))
        // SwiftUI exposes the Stepper as one adjustable accessibility element.
        // Exercise its trailing plus control without requiring a child button.
        let leadTime = app.steppers["directions.leadTime"]
        XCTAssertTrue(leadTime.waitForExistence(timeout: 5))
        XCTAssertTrue(leadTime.isHittable)
        leadTime.coordinate(withNormalizedOffset: CGVector(dx: 0.92, dy: 0.5)).tap()
        let confirm = app.buttons["directions.confirmJump"]
        let refreshed = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label == %@ AND enabled == true",
            "Jump 5 seconds before this step"), object: confirm)
        XCTAssertEqual(XCTWaiter.wait(for: [refreshed], timeout: 5), .completed,
                       "The lead-time control should refresh the backward jump to five seconds.")
        confirm.tap()
        _ = try waitForCamera(.backward) { $0.revision > later.revision
            && later.acceptedStartOffset - $0.acceptedStartOffset > 400
            && later.startOffset - $0.startOffset > 400 && $0.acceptedOffset < 80 && abs($0.zoom - later.zoom) < 50 }
    }

    func testFailedJumpLeavesTheCameraWhereItWas() throws {
        openPausedRoute(outcome: "fail")
        let start = try baselineCamera()
        let release = submitDistantJump()
        release.tap()
        XCTAssertTrue(release.waitForNonExistence(timeout: 10))
        if app.alerts.buttons["OK"].waitForExistence(timeout: 3) { app.alerts.buttons["OK"].tap() }
        _ = try waitForCamera(.failed) { abs($0.startOffset - start.startOffset) < 25
            && abs($0.zoom - start.zoom) < 25 && abs($0.acceptedStartOffset - start.acceptedStartOffset) < 25 }
        XCTAssertFalse(app.buttons["Undo last route jump"].exists)
    }

    func testJumpInOverviewKeepsFitAndReturnsToAcknowledgedPoint() throws {
        openPausedRoute(outcome: "accept")
        let detail = try baselineCamera()
        let overview = app.buttons["Route overview"]
        let ready = XCTNSPredicateExpectation(predicate: NSPredicate(format: "enabled == true"), object: overview)
        XCTAssertEqual(XCTWaiter.wait(for: [ready], timeout: 10), .completed)
        overview.tap()
        let fit = try waitForCamera(.overviewFitted) { $0.revision > detail.revision && $0.zoom > detail.zoom * 1.2 }
        submitDistantJump().tap()
        XCTAssertTrue(app.buttons["Undo last route jump"].waitForExistence(timeout: 10))
        _ = try waitForCamera(.overviewAccepted) { $0.acceptedStartOffset > 700
            && abs($0.startOffset - fit.startOffset) < 50 && abs($0.zoom - fit.zoom) < 50 }
        app.buttons["Return to route detail"].tap()
        _ = try waitForCamera(.overviewReturned) { $0.revision > fit.revision && $0.startOffset > 700
            && $0.acceptedOffset < 80 && abs($0.zoom - detail.zoom) < 50 }
    }

    func testNewMapPanWinsOverAcknowledgedJump() throws {
        openPausedRoute(outcome: "accept")
        let start = try baselineCamera()
        let release = submitDistantJump()
        let area = app.coordinate(withNormalizedOffset: CGVector(dx: 0.74, dy: 0.43))
        area.press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.27, dy: 0.43)))
        let browsed = try waitForCamera(.panned) { $0.revision > start.revision && abs($0.startOffset - start.startOffset) > 50 }
        release.tap()
        XCTAssertTrue(app.buttons["Undo last route jump"].waitForExistence(timeout: 10))
        _ = try waitForCamera(.panPreserved) { $0.acceptedStartOffset > 700 && $0.acceptedOffset > 400
            && abs($0.startOffset - browsed.startOffset) < 25 && abs($0.zoom - browsed.zoom) < 50 }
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
            try attachTightTurnMeasurement(capture.label, mph: fixture.mph, zoom: fixture.zoom, camera: cameraMode)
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

    private func attachTightTurnMeasurement(_ capture: String, mph: Int, zoom: String, camera: String) throws {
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
        XCTAssertTrue(writes.allSatisfy { $0[9] == mph && $0[10] == 0 }, "Writes must match this fixed-speed fixture")
        XCTAssertTrue(viewports.allSatisfy { $0[7] == (camera == "follow" ? 1 : 0) }, "Viewport samples must match this camera fixture")
        // Omit locations, diagnostic and route IDs, labels, and screenshots.
        let evidence: [String: Any] = ["mph": mph, "zoom": zoom, "camera": camera,
                                      "write": writes, "map": viewports]
        let json = try JSONSerialization.data(withJSONObject: evidence, options: [.sortedKeys])
        let attachment = XCTAttachment(data: json, uniformTypeIdentifier: "public.json")
        attachment.name = "tight-turn-measurement-\(mph)-\(zoom)-\(camera)"
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
