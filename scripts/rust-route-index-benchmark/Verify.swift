import Foundation

private func verifyRustIndex() {
    var seed: UInt64 = 107
    func fraction() -> Double {
        seed = seed &* 6_364_136_223_846_793_005 &+ 1
        return Double(seed >> 32) / Double(UInt32.max)
    }
    let scattered = (0..<1025).map { _ in
        RoutePoint(latitude: 37 + fraction() * 0.05, longitude: -122 + fraction() * 0.08)
    }
    let outward = (0...80).map { i in
        RoutePoint(latitude: 32 + sin(Double(i) / 5) * 0.001, longitude: -110 + Double(i) * 0.0001)
    }
    let center = RoutePoint(latitude: 0, longitude: 0)
    let east = RoutePoint(latitude: 0, longitude: 0.002)
    let north = RoutePoint(latitude: 0.002, longitude: 0)
    let west = RoutePoint(latitude: 0, longitude: -0.002)
    let south = RoutePoint(latitude: -0.002, longitude: 0)
    let fixtures: [[RoutePoint]] = [
        scattered,
        outward + outward.dropLast().reversed(),
        [center, east, north, west, center, south, west, north, east, center],
        [center, center, east, east, north],
        (0..<257).map { i in RoutePoint(latitude: 1 + Double(i) * 0.001,
                                       longitude: i.isMultiple(of: 2) ? 179.99 : -179.99) },
        [RoutePoint(latitude: 86, longitude: 179), RoutePoint(latitude: 87, longitude: -179),
         RoutePoint(latitude: 83, longitude: -177)],
        (0..<1000).map { i in
            let row = i / 40, offset = i % 40
            let column = Double(row.isMultiple(of: 2) ? offset : 39 - offset)
            return RoutePoint(latitude: 37 + Double(row) * 0.000035 + sin(column * 0.035) * 0.0004,
                              longitude: -122 + column * 0.00002)
        }
    ]
    var checks = 0
    for points in fixtures {
        let track = RouteTrack(points)!
        let native = RouteSnapIndex(track: track)
        let foreign = RustRouteIndex(track: track)
        func compare(_ query: RoutePoint, preference: Double, range: ClosedRange<Double>? = nil) {
            let a = native.nearest(to: query, preferredDistance: preference, within: range)
            let b = foreign.nearest(to: query, preferredDistance: preference, within: range)
            checks += 1
            precondition((a == nil) == (b == nil), "Rust/Swift nil mismatch")
            if let a, let b {
                precondition(abs(a.metres - b.metres) < 0.00001 &&
                             a.segmentIndex == b.segmentIndex,
                             "Rust/Swift nearest mismatch: \(a) vs \(b)")
            }
        }
        for end in stride(from: 1, to: track.points.count, by: max(1, track.points.count / 40)) {
            let start = track.cumulative[end - 1]
            let length = track.cumulative[end] - start
            for t in [0.0, 0.25, 0.65, 1.0] {
                let query = track.points[end - 1].interpolated(to: track.points[end], fraction: t)
                for preference in [0, start, track.length] {
                    compare(query, preference: preference)
                    compare(query, preference: preference, range: (start + length * 0.2)...(start + length * 0.4))
                    compare(query, preference: preference, range: start...start)
                }
                compare(RoutePoint(latitude: query.latitude + 0.001, longitude: query.longitude),
                        preference: 0)
            }
        }
        compare(track.points[0], preference: 0, range: (track.length + 1)...(track.length + 2))
        for invalid in [RoutePoint(latitude: .nan, longitude: 0),
                        RoutePoint(latitude: .infinity, longitude: 0),
                        RoutePoint(latitude: 91, longitude: 0),
                        RoutePoint(latitude: 0, longitude: 181)] {
            compare(invalid, preference: 0)
        }
    }
    print("Rust/Swift correctness checks passed:", checks)
}

if CommandLine.arguments.contains("--verify") {
    verifyRustIndex()
    exit(0)
}
