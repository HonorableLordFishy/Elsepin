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

    func testInspectPlaces() {
        maps.launch()
        handleIntro()
        record("01-first-launch")
        for landmark in ["Ferry Building", "Coit Tower"] {
            if host.state == .notRunning { host.launch() } else { host.activate() }
            host.links[landmark].tap()
            guard maps.wait(for: .runningForeground, timeout: 10) else { break }
            handleIntro()
            record("02-landmark-" + landmark)
            let saveLabels = ["Add to Places", "Add to Library", "Save to Places", "Save Place", "Pin", "Add to Favorites"]
            if !tap(saveLabels, in: maps) {
                if tap(["More", "More actions", "More options"], in: maps) {
                    record("03-landmark-actions-" + landmark)
                    _ = tap(saveLabels, in: maps)
                }
            }
            _ = tap(["Done", "Close", "Close Place Card"], in: maps)
        }
        maps.terminate()
        maps.launch()
        handleIntro()
        record("04-back-to-map")
        for index in 0..<4 {
            if tap(["Places", "Saved Places", "All Places", "View Places"], in: maps) ||
                tap(["Saved Places", "All Places"], in: maps, contains: true) {
                record("06-opened-places")
                return
            }
            if tap(["Library", "More in Library", "My Library"], in: maps) {
                record("05-library")
                continue
            }
            let from = maps.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.81))
            from.press(forDuration: 0.1, thenDragTo: maps.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.28)))
            record("05-expand-" + String(index))
        }
        XCTFail("Could not verify an opened Places list. Inspect the recorded hierarchies.")
    }
}
