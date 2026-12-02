import UIKit
import Vision
import XCTest

final class ElsepinLiveActivityUITests: XCTestCase {
    private let app = XCUIApplication()
    private let home = XCUIApplication(bundleIdentifier: "com.apple.springboard")

    override func setUpWithError() throws {
        continueAfterFailure = false
        app.launchArguments = ["--elsepin-ui-test"]
        app.launchEnvironment["ELSEPIN_TEST_SCENARIO"] = "system-live-activity"
        app.launch()
        XCTAssertTrue(app.staticTexts["Activity fixture ready"].waitForExistence(timeout: 12))
    }

    override func tearDownWithError() throws {
        app.activate()
        if app.buttons["End activity"].waitForExistence(timeout: 3) {
            app.buttons["End activity"].tap()
            _ = app.staticTexts["Activity fixture ready"].waitForExistence(timeout: 8)
        }
        app.terminate()
    }

    func testExpandedPairingShowsSyntheticCode() throws {
        // Both expected forms are fixed simulator fixtures. No real pairing is possible here.
        let digits = NSPredicate(format: "label CONTAINS %@ OR label CONTAINS %@", "0 0 1 2 3 4", "001234")
        try checkExpanded(button: "Show pairing", text: digits, printed: "001234", captureRoute: false)
    }

    func testExpandedIslandShowsRouteStatus() throws {
        try checkExpanded(button: "Show route",
                          text: NSPredicate(format: "label CONTAINS %@", "Following route"), printed: "Following route", captureRoute: true)
    }

    private func checkExpanded(button: String, text: NSPredicate, printed: String, captureRoute: Bool) throws {
        app.buttons[button].tap()
        let status = app.staticTexts["activity.fixture.status"]
        let accepted = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label == %@", "ActivityKit accepted"), object: status)
        XCTAssertEqual(XCTWaiter.wait(for: [accepted], timeout: 8), .completed, "ActivityKit setup: \(status.label)")
        XCUIDevice.shared.press(.home)
        let allow = home.buttons.matching(NSPredicate(format: "label IN %@", ["Allow", "Always Allow", "Allow Live Activities"])).firstMatch
        if allow.waitForExistence(timeout: 1),
           home.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS[c] %@", "live activit")).firstMatch.exists {
            allow.tap()
        }
        let content = home.descendants(matching: .any).matching(text).firstMatch
        if !content.waitForExistence(timeout: 1), try !reads(printed, in: XCUIScreen.main.screenshot()) {
            // iPhone 17's sensor housing is centered on the top status row in portrait.
            home.coordinate(withNormalizedOffset: .zero)
                .withOffset(CGVector(dx: home.frame.width / 2, dy: 30)).press(forDuration: 1.1)
        }
        // SpringBoard versions expose different accessibility trees for remote
        // views. Read the rendered pixels even when an AX label exists.
        let deadline = Date().addingTimeInterval(6)
        repeat {
            let screenshot = XCUIScreen.main.screenshot()
            if try reads(printed, in: screenshot) {
                if captureRoute {
                    let image = XCTAttachment(screenshot: screenshot)
                    image.name = "expanded-route-live-activity"
                    image.lifetime = .keepAlways
                    add(image)
                }
                return
            }
            RunLoop.current.run(until: Date().addingTimeInterval(0.25))
        } while Date() < deadline
        XCTFail("SpringBoard did not render the expected legible text in the expanded Island")
    }

    private func reads(_ expected: String, in screenshot: XCUIScreenshot) throws -> Bool {
        func normalized(_ string: String) -> String {
            string.lowercased().filter { !$0.isWhitespace }
        }
        let source = try XCTUnwrap(screenshot.image.cgImage)
        let body = CGRect(x: home.frame.width * 0.06, y: 48, width: home.frame.width * 0.88, height: 116)
        let scale = CGFloat(source.width) / home.frame.width
        let image = try XCTUnwrap(source.cropping(to: body.applying(CGAffineTransform(scaleX: scale, y: scale)).integral))
        let request = VNRecognizeTextRequest()
        request.usesLanguageCorrection = false
        request.recognitionLevel = .accurate
        try VNImageRequestHandler(cgImage: image, options: [:]).perform([request])
        let lines = (request.results ?? []).compactMap { $0.topCandidates(1).first?.string }
        return normalized(lines.joined()).contains(normalized(expected))
    }
}
