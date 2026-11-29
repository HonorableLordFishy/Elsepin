import XCTest
@testable import SessionPresentation

final class MapLocationSymbolTests: XCTestCase {
    func testAutomaticSymbolFollowsModeAndExplicitChoiceDoesNot() {
        XCTAssertEqual(MapLocationSymbol.automatic.icon(travelMode: .walk), TravelMode.walk.icon)
        XCTAssertEqual(MapLocationSymbol.automatic.icon(travelMode: .drive), TravelMode.drive.icon)
        for mode in TravelMode.allCases {
            XCTAssertEqual(MapLocationSymbol.star.icon(travelMode: mode), "star.fill")
        }
    }

    func testStoredSymbolUsesItsDefaultsSuiteAndResetsWithSettings() throws {
        let personalName = UUID().uuidString
        let demoName = UUID().uuidString
        let personal = try XCTUnwrap(UserDefaults(suiteName: personalName))
        let demo = try XCTUnwrap(UserDefaults(suiteName: demoName))
        defer {
            personal.removePersistentDomain(forName: personalName)
            demo.removePersistentDomain(forName: demoName)
        }

        XCTAssertEqual(MapLocationSymbol.stored(.held, in: personal), .automatic)
        personal.set(MapLocationSymbol.person.rawValue, forKey: MapLocationSymbol.Usage.held.rawValue)
        demo.set("invalid", forKey: MapLocationSymbol.Usage.held.rawValue)
        XCTAssertEqual(MapLocationSymbol.stored(.held, in: personal), .person)
        XCTAssertEqual(MapLocationSymbol.stored(.held, in: demo), .automatic)

        personal.set(MapLocationSymbol.suv.rawValue, forKey: MapLocationSymbol.Usage.moving.rawValue)
        XCTAssertEqual(MapLocationSymbol.stored(.moving, in: personal), .suv)
        XCTAssertEqual(MapLocationSymbol.stored(.held, in: personal), .person)
        XCTAssertEqual(MapLocationSymbol.stored(.moving, in: demo), .automatic)

        AppResetRules.clearPreferences(in: personal, scope: .settings)
        XCTAssertEqual(MapLocationSymbol.stored(.moving, in: personal), .automatic)
        XCTAssertNil(personal.object(forKey: MapLocationSymbol.Usage.held.rawValue))
        XCTAssertEqual(MapLocationSymbol.stored(.held, in: personal), .automatic)
    }
}
