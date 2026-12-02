import XCTest
@testable import SessionPresentation

final class RouteManeuverTests: XCTestCase {
    private let a = RoutePoint(latitude: 0, longitude: 0)
    private let b = RoutePoint(latitude: 0, longitude: 0.001)
    private let c = RoutePoint(latitude: 0.001, longitude: 0.001)

    func testOrderedStepGeometryIncludesSilentStepsAndSecondVisitToIntersection() throws {
        let track = try XCTUnwrap(RouteTrack([a, b, c, b, a]))
        var geometry = RouteStepGeometry(track: track)
        XCTAssertNil(geometry.consume([], reportedDistance: 0))
        let first = try XCTUnwrap(geometry.consume([a, b], reportedDistance: 111))
        let loop = try XCTUnwrap(geometry.consume([b, c, b], reportedDistance: 222))
        let returning = try XCTUnwrap(geometry.consume([b, a], reportedDistance: 111))
        XCTAssertEqual(first.lowerBound, 0)
        XCTAssertEqual(first.upperBound, loop.lowerBound)
        XCTAssertEqual(returning.lowerBound, track.cumulative[3])
        XCTAssertEqual(returning.upperBound, track.length)
        XCTAssertEqual(geometry.consume([a], reportedDistance: 0), track.length...track.length)
    }

    func testSampledVerticesAndGeometryDiscontinuity() throws {
        let track = try XCTUnwrap(RouteTrack([a, a.interpolated(to: b, fraction: 0.5), b, c]))
        var geometry = RouteStepGeometry(track: track)
        XCTAssertEqual(geometry.consume([a, b], reportedDistance: 112)?.upperBound, track.cumulative[2])
        XCTAssertNil(geometry.consume([c, b], reportedDistance: 111))
        XCTAssertNil(geometry.consume([b, c], reportedDistance: 111))
        var missing = RouteStepGeometry(track: track)
        XCTAssertNil(missing.consume([], reportedDistance: 111))
        XCTAssertNil(missing.consume([a, b], reportedDistance: 111))
    }

    func testRoundTripRebaseAndUnverifiedSteps() throws {
        let track = try XCTUnwrap(RouteTrack([a, b, c]))
        let metres = track.cumulative[1]
        let anchor = RouteManeuverAnchor(metres: metres, point: b)
        let step = RouteInstruction(id: 3, text: "Turn left", endDistance: track.length, isTurnByTurn: true, maneuver: anchor)
        let saved = try JSONDecoder().decode(RouteInstruction.self, from: JSONEncoder().encode(step))
        XCTAssertEqual(saved.jumpAnchor(on: track, source: .apple(.walking), previousEnd: metres), anchor)
        XCTAssertNil(saved.jumpAnchor(on: track, source: .gpx, previousEnd: 0))
        XCTAssertNil(saved.jumpAnchor(on: track, source: .apple(.walking), previousEnd: metres + 2))
        XCTAssertFalse(RouteManeuverAnchor(metres: metres, point: a).matches(track, endingAt: track.length))
        let legacy = try JSONDecoder().decode(RouteInstruction.self, from: Data(#"{"id":2,"text":"Old turn","endDistance":10,"isTurnByTurn":true}"#.utf8))
        XCTAssertNil(legacy.jumpAnchor(on: track, source: .apple(.walking), previousEnd: 0))
        let repeatSteps = RouteInstruction.forRepeat(original: [step], source: .apple(.walking),
            connector: ([step], .apple(.walking)), initialGap: 5, offset: 300, totalDistance: 600)
        XCTAssertEqual(repeatSteps.first?.maneuver?.metres, metres + 5)
        XCTAssertEqual(repeatSteps.last?.maneuver?.metres, metres + 300)
        XCTAssertEqual(repeatSteps.last?.maneuver?.point, b)
    }

    func testOnlyManeuverJumpRejectsAWriteOvertakingItsTarget() throws {
        let id = UUID(), now = Date()
        let target = RouteSeek(routeID: id, metres: 98, expiresAt: now.addingTimeInterval(30))
        let forward = try XCTUnwrap(AcceptedRouteSeek(target, routeID: id, now: now, forwardOnly: true))
        XCTAssertTrue(forward.canDispatch(from: 96))
        XCTAssertFalse(forward.canDispatch(from: 98))
        XCTAssertFalse(forward.canDispatch(from: 100))
        XCTAssertFalse(forward.belongs(to: UUID()))
        let manual = try XCTUnwrap(AcceptedRouteSeek(target, routeID: id, now: now))
        XCTAssertTrue(manual.canDispatch(from: 100))
    }
}
