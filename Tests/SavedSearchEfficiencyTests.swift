import XCTest
@testable import SessionPresentation

final class SavedSearchEfficiencyTests: XCTestCase {
    private struct Pin {
        let id: Int
        var point: RoutePoint
        var name: String
    }

    private func original(_ target: RoutePoint, in pins: [Pin]) -> Pin? {
        pins.first { $0.point.distance(to: target) <= 5 && !PlaceLabel.isCoordinate($0.name) }
    }

    private func prepared(_ target: RoutePoint, in pins: [Pin]) -> Pin? {
        SavedPlaceNameMatch.first(near: target, in: pins, point: { $0.point }, name: { $0.name })
    }

    private func offset(_ point: RoutePoint, metres: Double, bearing: Double) -> RoutePoint {
        let latitude = point.latitude * .pi / 180
        let longitude = point.longitude * .pi / 180
        let angle = metres / 6_371_000
        let direction = bearing * .pi / 180
        let movedLatitude = asin(sin(latitude) * cos(angle) + cos(latitude) * sin(angle) * cos(direction))
        let movedLongitude = longitude + atan2(sin(direction) * sin(angle) * cos(latitude),
                                               cos(angle) - sin(latitude) * sin(movedLatitude))
        return RoutePoint(latitude: movedLatitude * 180 / .pi,
                          longitude: RoutePoint.longitudeDelta(movedLongitude * 180 / .pi))
    }

    func testPreparedQueryKeepsWhitespaceAccentSubstringAndCrossFieldSemantics() {
        let fields = ["Café at Home", "Weekdays", "Library", "Interface Solid"]
        for query in ["", " \t\n ", "CAFE", "home library", "cafe airport", "week café", "face id", "é", "ry days"] {
            let tokens = query.split(whereSeparator: \.isWhitespace).map(String.init)
            let expected = tokens.allSatisfy { token in
                fields.contains { $0.range(of: token, options: [.caseInsensitive, .diacriticInsensitive], locale: .current) != nil }
            }
            XCTAssertEqual(SavedNameSearch.Query(query).matches(fields: fields), expected, query)
        }
        XCTAssertTrue(SavedNameSearch.Query("home library").matches(fields: fields))
        XCTAssertTrue(SavedNameSearch.Query("face id").matches(fields: fields),
                      "Saved-name substring matching is distinct from Settings word-prefix matching")
        XCTAssertFalse(SavedNameSearch.Query("cafe airport").matches(fields: fields))
        XCTAssertTrue(SavedNameSearch.Query(" \n").matches(fields: []))
        XCTAssertFalse(SavedNameSearch.Query("x").matches(fields: []))
    }

    func testPreparedTripQueryUsesCurrentStopsNamesEndpointsAndFolder() {
        var trip = fixtureTrip()
        trip.name = "Café ride"
        trip.originName = "Home"
        trip.destinationName = "College"
        trip.folder = "Weekdays"
        trip.stops = [RouteStop(name: "Library", metres: 10, waitSeconds: 0)]
        let query = SavedNameSearch.Query("home LIBRARY cafe weekdays")
        XCTAssertTrue(query.matches(trip: trip))
        trip.stops[0].name = "Park"
        XCTAssertFalse(query.matches(trip: trip))
        trip.stops[0].name = "Library"
        trip.folder = nil
        XCTAssertFalse(query.matches(trip: trip))
        XCTAssertTrue(SavedNameSearch.Query("").matches(trip: trip))
    }

    func testNameMatchKeepsFirstReadableCandidateRatherThanNearest() {
        let target = RoutePoint(latitude: 40, longitude: -73)
        var pins = [
            Pin(id: 1, point: target, name: "40, -73"),
            Pin(id: 2, point: offset(target, metres: 4, bearing: 0), name: "First saved name"),
            Pin(id: 3, point: offset(target, metres: 1, bearing: 180), name: "Closer saved name")
        ]
        XCTAssertEqual(prepared(target, in: pins)?.id, 2)
        pins[1].name = "Renamed"
        XCTAssertEqual(prepared(target, in: pins)?.name, "Renamed")
        pins.swapAt(1, 2)
        XCTAssertEqual(prepared(target, in: pins)?.id, 3)
        pins[1].name = ""
        XCTAssertEqual(prepared(target, in: pins)?.name, "",
                       "An empty legacy name must not acquire different matching semantics")
        XCTAssertNil(prepared(target, in: []))
    }

    func testNameMatchPreservesExactDistanceCutoffAtPolesAndDateLine() {
        let targets = [
            RoutePoint(latitude: 0, longitude: 0),
            RoutePoint(latitude: 40, longitude: -73),
            RoutePoint(latitude: 80, longitude: 179.99999),
            RoutePoint(latitude: -80, longitude: -179.99999),
            RoutePoint(latitude: 89.999, longitude: 20),
            RoutePoint(latitude: -89.999, longitude: -20),
            RoutePoint(latitude: 90, longitude: 179),
            RoutePoint(latitude: -90, longitude: -179)
        ]
        for target in targets {
            for distance in [0.0, 4.9, 5.0, 5.1, 5.9, 6.1, 100.0] {
                for bearing in [0.0, 45, 90, 180, 270] {
                    let pin = Pin(id: 1, point: offset(target, metres: distance, bearing: bearing), name: "Boundary")
                    XCTAssertEqual(prepared(target, in: [pin])?.id, original(target, in: [pin])?.id,
                                   "\(target) \(distance) \(bearing)")
                }
            }
        }
        let equator = targets[0]
        XCTAssertNotNil(prepared(equator, in: [Pin(id: 1, point: offset(equator, metres: 4.9, bearing: 0), name: "Inside")]))
        XCTAssertNil(prepared(equator, in: [Pin(id: 1, point: offset(equator, metres: 5.1, bearing: 0), name: "Outside")]))
    }

    func testNameMatchUsesLegacyPredicateForInvalidCoordinates() {
        let valid = RoutePoint(latitude: 40, longitude: -73)
        let values = [valid, RoutePoint(latitude: .nan, longitude: -73),
                      RoutePoint(latitude: .infinity, longitude: 0),
                      RoutePoint(latitude: 91, longitude: 0),
                      RoutePoint(latitude: 0, longitude: 181)]
        for target in values {
            for (index, point) in values.enumerated() {
                let pins = [Pin(id: index, point: point, name: "Legacy input"),
                            Pin(id: 10, point: valid, name: "Fallback")]
                XCTAssertEqual(prepared(target, in: pins)?.id, original(target, in: pins)?.id)
            }
        }
    }

    func testNameMatchAgreesWithOrderedScanAcrossDistributedCoordinates() {
        let pins = (0..<1_000).map { index in
            Pin(id: index,
                point: RoutePoint(latitude: -89 + Double((index * 37) % 17800) / 100,
                                  longitude: -180 + Double((index * 73) % 36000) / 100),
                name: index.isMultiple(of: 17) ? "0, 0" : "Saved \(index)")
        }
        for index in stride(from: 0, to: pins.count, by: 7) {
            for distance in [0.0, 4.8, 5.2, 20.0] {
                let target = offset(pins[index].point, metres: distance, bearing: Double(index % 360))
                XCTAssertEqual(prepared(target, in: pins)?.id, original(target, in: pins)?.id)
            }
        }
    }

    func testPairedBatchBenchmarksReportWorkWithoutMachineSpecificThresholds() {
        let fields = (0..<1_000).map { ["Saved café \($0)", $0.isMultiple(of: 2) ? "Weekdays" : "Weekend"] }
        let query = "saved CAFE weekdays"
        let pins = (0..<1_000).map { index in
            Pin(id: index, point: RoutePoint(latitude: 40 + Double(index) * 0.00007, longitude: -73),
                name: index.isMultiple(of: 17) ? "0, 0" : "Saved \(index)")
        }
        let targets = (0..<40).map { offset(pins[$0 * 23].point, metres: 2, bearing: 90) }
        let expectedNames = targets.map { original($0, in: pins)?.id ?? -1 }
        XCTAssertEqual(targets.map { prepared($0, in: pins)?.id ?? -1 }, expectedNames)
        // Same counts/names/matching IDs, but every candidate shares a latitude.
        // The latitude guard cannot reject any candidate in this comparison.
        let sameLatitudePins = pins.map {
            Pin(id: $0.id, point: RoutePoint(latitude: 40, longitude: -73 + Double($0.id) * 0.0001),
                name: $0.name)
        }
        let sameLatitudeTargets = (0..<40).map {
            offset(sameLatitudePins[$0 * 23].point, metres: 2, bearing: 90)
        }
        let expectedSameLatitudeNames = sameLatitudeTargets.map { original($0, in: sameLatitudePins)?.id ?? -1 }
        XCTAssertEqual(expectedSameLatitudeNames, expectedNames)
        XCTAssertEqual(sameLatitudeTargets.map { prepared($0, in: sameLatitudePins)?.id ?? -1 },
                       expectedSameLatitudeNames)
        let expectedCount = fields.filter { SavedNameSearch.matches(query, fields: $0) }.count
        XCTAssertEqual(expectedCount, 500)
        var repeatedQueryTimes: [Double] = [], preparedQueryTimes: [Double] = []
        var fullDistanceTimes: [Double] = [], latitudeFilterTimes: [Double] = []
        var sameLatitudeOriginalTimes: [Double] = [], sameLatitudePreparedTimes: [Double] = []
        var checksum = 0
        func elapsed(_ operation: () -> Void) -> Double {
            let start = ProcessInfo.processInfo.systemUptime
            operation()
            return (ProcessInfo.processInfo.systemUptime - start) * 1_000
        }
        func oldQueries() {
            for _ in 0..<3 {
                checksum += fields.filter { SavedNameSearch.matches(query, fields: $0) }.count
            }
        }
        func newQueries() {
            for _ in 0..<3 {
                let prepared = SavedNameSearch.Query(query)
                checksum += fields.filter { prepared.matches(fields: $0) }.count
            }
        }
        func oldNames() {
            for _ in 0..<3 {
                checksum += targets.map { original($0, in: pins)?.id ?? -1 }.reduce(0, +)
            }
        }
        func newNames() {
            for _ in 0..<3 {
                checksum += targets.map { prepared($0, in: pins)?.id ?? -1 }.reduce(0, +)
            }
        }
        func oldSameLatitudeNames() {
            for _ in 0..<3 {
                checksum += sameLatitudeTargets.map { original($0, in: sameLatitudePins)?.id ?? -1 }.reduce(0, +)
            }
        }
        func newSameLatitudeNames() {
            for _ in 0..<3 {
                checksum += sameLatitudeTargets.map { prepared($0, in: sameLatitudePins)?.id ?? -1 }.reduce(0, +)
            }
        }
        oldQueries(); newQueries(); oldNames(); newNames() // Untimed warm-up.
        oldSameLatitudeNames(); newSameLatitudeNames()
        for trial in 0..<3 {
            if trial.isMultiple(of: 2) {
                repeatedQueryTimes.append(elapsed(oldQueries)); preparedQueryTimes.append(elapsed(newQueries))
                fullDistanceTimes.append(elapsed(oldNames)); latitudeFilterTimes.append(elapsed(newNames))
                sameLatitudeOriginalTimes.append(elapsed(oldSameLatitudeNames)); sameLatitudePreparedTimes.append(elapsed(newSameLatitudeNames))
            } else {
                preparedQueryTimes.append(elapsed(newQueries)); repeatedQueryTimes.append(elapsed(oldQueries))
                latitudeFilterTimes.append(elapsed(newNames)); fullDistanceTimes.append(elapsed(oldNames))
                sameLatitudePreparedTimes.append(elapsed(newSameLatitudeNames)); sameLatitudeOriginalTimes.append(elapsed(oldSameLatitudeNames))
            }
        }
        XCTAssertEqual(checksum, 24 * (expectedCount + expectedNames.reduce(0, +) + expectedSameLatitudeNames.reduce(0, +)))
        print("SAVED_SEARCH_BENCH query pins=1000 batches_per_trial=3 trials=3 original_ms=\(repeatedQueryTimes) prepared_ms=\(preparedQueryTimes)")
        print("SAVED_SEARCH_BENCH naming pins=1000 results=40 batches_per_trial=3 trials=3 original_ms=\(fullDistanceTimes) latitude_filter_ms=\(latitudeFilterTimes)")
        print("SAVED_SEARCH_BENCH naming_same_latitude pins=1000 results=40 batches_per_trial=3 trials=3 original_ms=\(sameLatitudeOriginalTimes) latitude_filter_ms=\(sameLatitudePreparedTimes)")
    }
}
