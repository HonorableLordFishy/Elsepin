import XCTest
@testable import SessionPresentation

final class MapViewportSafetyTests: XCTestCase {
    func testWorldAndStreetZoomSamplesRemainValid() {
        for distance in [10.0, 1_000, 40_000_000] {
            XCTAssertTrue(MapViewportSafety.validCamera(latitude: 33.7, longitude: -117.8,
                distance: distance, pitch: 0, heading: 359.9))
        }
    }
    func testInvalidTransientCameraSamplesCannotReachNativeCameraConstruction() {
        for invalid in [Double.nan, .infinity, -.infinity] {
            XCTAssertFalse(MapViewportSafety.validCamera(latitude: invalid, longitude: 0, distance: 100, pitch: 0, heading: 0))
            XCTAssertFalse(MapViewportSafety.validCamera(latitude: 0, longitude: invalid, distance: 100, pitch: 0, heading: 0))
            XCTAssertFalse(MapViewportSafety.validCamera(latitude: 0, longitude: 0, distance: invalid, pitch: 0, heading: 0))
            XCTAssertFalse(MapViewportSafety.validCamera(latitude: 0, longitude: 0, distance: 100, pitch: invalid, heading: 0))
            XCTAssertFalse(MapViewportSafety.validCamera(latitude: 0, longitude: 0, distance: 100, pitch: 0, heading: invalid))
        }
        XCTAssertFalse(MapViewportSafety.validCamera(latitude: 91, longitude: 0, distance: 100, pitch: 0, heading: 0))
        XCTAssertFalse(MapViewportSafety.validCamera(latitude: 0, longitude: 181, distance: 100, pitch: 0, heading: 0))
        XCTAssertFalse(MapViewportSafety.validCamera(latitude: 0, longitude: 0, distance: 0, pitch: 0, heading: 0))
    }
    func testJoystickAnticipatesAnEdgeFromConfirmedScreenMotion() {
        let size = CGSize(width: 400, height: 800)
        func target(_ point: CGPoint, from previous: CGPoint?) -> CGPoint? {
            MapViewportSafety.joystickFollowCenter(marker: point, previous: previous,
                size: size, toolbarHeight: 160, trayHeight: 180)
        }
        let point = CGPoint(x: 330, y: 500)
        XCTAssertNil(target(point, from: CGPoint(x: 328, y: 498)))
        XCTAssertNotNil(target(point, from: CGPoint(x: 294, y: 500)))
        XCTAssertNil(target(point, from: CGPoint(x: 354, y: 500)))
        // The joystick tray begins below the usable space. Advance the camera
        // before the next accepted point would fall behind it.
        let lower = CGPoint(x: 200, y: 548)
        let center = target(lower, from: CGPoint(x: 200, y: 515))
        XCTAssertEqual(center, CGPoint(x: 200, y: 573))
        XCTAssertNotNil(target(CGPoint(x: 200, y: 172), from: nil))
        XCTAssertNil(target(CGPoint(x: CGFloat.infinity, y: 0), from: nil))
        XCTAssertNil(MapViewportSafety.joystickFollowCenter(marker: lower, previous: nil, size: size,
            toolbarHeight: 300, trayHeight: 450))
    }

}
