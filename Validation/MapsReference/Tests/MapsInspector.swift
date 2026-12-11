import XCTest

final class MapsInspector: XCTestCase {
    private let maps = XCUIApplication(bundleIdentifier: "com.apple.Maps")
    private let host = XCUIApplication()

    private func record(_ name: String) {
        let screenshot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        screenshot.name = name
        screenshot.lifetime = .keepAlways
        add(screenshot)
        let tree = XCTAttachment(string: maps.debugDescription)
        tree.name = name + "-hierarchy"
        tree.lifetime = .keepAlways
        add(tree)
    }

    private func tap(_ names: [String], in app: XCUIApplication, contains: Bool = false) -> Bool {
        for name in names {
            let predicate = contains ? NSPredicate(format: "label CONTAINS[c] %@", name) : NSPredicate(format: "label ==[c] %@", name)
            let elements = app.descendants(matching: .any).matching(predicate)
            for element in elements.allElementsBoundByIndex where element.isHittable {
                element.tap()
                Thread.sleep(forTimeInterval: 0.6)
                return true
            }
        }
        return false
    }

    private func handleIntro() {
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        for _ in 0..<4 {
            if springboard.alerts.firstMatch.exists,
               tap(["Allow While Using App", "Allow Once", "Don’t Allow", "OK"], in: springboard) { continue }
            if !tap(["Continue", "Not Now", "Continue to Maps", "Get Started"], in: maps) { break }
        }
    }

    private func openPlaces() -> Bool {
        let header = maps.buttons.matching(identifier: "SectionHeader").matching(NSPredicate(format: "label == %@", "Places")).firstMatch
        if !header.isHittable {
            let from = maps.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.8))
            from.press(forDuration: 0.07, thenDragTo: maps.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.28)))
        }
        guard header.isHittable else { return false }
        header.tap()
        Thread.sleep(forTimeInterval: 2)
        return !header.isHittable || maps.navigationBars.firstMatch.exists || maps.buttons["Close"].isHittable
    }

    func testInspectPlaces() {
        maps.launch()
        handleIntro()
        record("01-map")
        let opened = openPlaces()
        record("02-inside-places")
        if tap(["Saved Places", "Saved", "All Places", "All Saved Places", "Places you saved"], in: maps)
            || tap(["Saved Places"], in: maps, contains: true) {
            Thread.sleep(forTimeInterval: 1.5)
            record("03-inside-saved")
        }
        if tap(["Pinned", "Pinned Places"], in: maps) {
            Thread.sleep(forTimeInterval: 1)
            record("04-inside-pinned")
        }
        // Record the real empty-state UI first. Where Maps exposes Add, try a public landmark.
        if tap(["Add", "Add Places", "Add a place", "Add Place", "Add to Places"], in: maps) {
            record("05-add")
            let field = maps.searchFields.firstMatch.exists ? maps.searchFields.firstMatch : maps.textFields.firstMatch
            if field.isHittable {
                field.tap()
                field.typeText("Ferry Building")
                Thread.sleep(forTimeInterval: 3)
                record("06-results")
                if tap(["Ferry Building"], in: maps, contains: true) {
                    Thread.sleep(forTimeInterval: 1)
                    record("07-landmark")
                    _ = tap(["Add", "Save", "Done", "Add to Places", "Add to Library"], in: maps)
                    Thread.sleep(forTimeInterval: 1)
                    record("08-saved")
                }
            }
        }
        XCTAssertTrue(opened, "Check the screenshots and accessibility trees to verify a real list.")
    }
}
