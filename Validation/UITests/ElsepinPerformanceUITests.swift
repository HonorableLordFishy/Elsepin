import XCTest

/// Baselines for the disposable validation host, not signed production startup.
/// Fixture preparation occurs before measured launches. Repeated launches are
/// fresh processes with warm simulator caches, not a reboot-cold launch or resume.
final class ElsepinPerformanceUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["--elsepin-ui-test"]
        app.launchEnvironment["ELSEPIN_TEST_SCENARIO"] = "home-professional-demo"
    }

    override func tearDownWithError() throws {
        app?.terminate()
        app = nil
    }

    private func seedFixture() {
        app.launch()
        XCTAssertTrue(app.tabBars.buttons["Map"].waitForExistence(timeout: 20))
        XCTAssertTrue(app.staticTexts["validation.banner"].exists)
    }

    func testWarmValidationLaunchToResponsiveBaseline() {
        seedFixture()
        app.terminate()
        app.launchArguments.append("--preserve-performance-fixture")
        let options = XCTMeasureOptions()
        options.iterationCount = 3
        measure(metrics: [XCTApplicationLaunchMetric(waitUntilResponsive: true)], options: options) {
            app.launch()
        }
        XCTAssertTrue(app.tabBars.buttons["Map"].isSelected)
        XCTAssertTrue(app.staticTexts["validation.banner"].exists)
        print("PERFORMANCE_BASELINE warm_validation_launch iterations=3 fixture_seed_excluded=true production_entrypoint=false")
    }

    func testRepeatedTabJourneyBaseline() {
        seedFixture()
        let tabs = app.tabBars.firstMatch
        let settings = tabs.buttons["Settings"]
        let library = tabs.buttons["Library"]
        let map = tabs.buttons["Map"]
        func journey() {
            settings.tap()
            XCTAssertTrue(app.navigationBars["Settings"].waitForExistence(timeout: 10))
            XCTAssertTrue(settings.isSelected)
            library.tap()
            XCTAssertTrue(app.navigationBars["Library"].waitForExistence(timeout: 10))
            XCTAssertTrue(library.isSelected)
            map.tap()
            XCTAssertTrue(app.staticTexts["Where to next?"].waitForExistence(timeout: 10))
            XCTAssertTrue(map.isSelected)
        }
        journey() // Measure warm repeats separately from first tab realization.
        let options = XCTMeasureOptions()
        options.iterationCount = 3
        measure(metrics: [XCTClockMetric(), XCTCPUMetric(application: app),
                          XCTMemoryMetric(application: app)], options: options) {
            journey()
        }
        print("PERFORMANCE_BASELINE warm_tab_journey iterations=3 clock_includes_automation_and_waits=true physical_device=false")
    }
}
