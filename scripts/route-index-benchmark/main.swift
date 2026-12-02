import Foundation

// Compile with -O alongside Shared/RouteGeometry.swift. The checksum keeps the
// lookups observable and makes it possible to compare equivalent implementations.
func measure(_ name: String, points: [RoutePoint]) {
    let track = RouteTrack(points)!
    var builds: [Double] = [], queries: [Double] = [], cursorTimes: [Double] = []
    var checksum = 0.0, cursorChecksum = 0.0
    for pass in 0...5 {
        let start = DispatchTime.now().uptimeNanoseconds
        let index = RouteSnapIndex(track: track)
        let built = DispatchTime.now().uptimeNanoseconds
        for sample in 1...128 {
            let query = points[sample * (points.count - 1) / 129]
            checksum += index.nearest(to: query)!.metres
        }
        let finished = DispatchTime.now().uptimeNanoseconds
        for sample in 1...4096 {
            let cursor = track.point(at: track.length * Double(sample) / 4097)
            cursorChecksum += cursor.latitude + cursor.longitude
        }
        let sampled = DispatchTime.now().uptimeNanoseconds
        if pass > 0 {
            builds.append(Double(built - start) / 1_000_000)
            queries.append(Double(finished - built) / 1_000_000)
            cursorTimes.append(Double(sampled - finished) / 1_000_000)
        }
    }
    print(name, String(format: "%d points, median build %.2f ms, 128 queries %.2f ms, checksum %.3f, 4096 cursor samples %.2f ms, cursor checksum %.6f",
                       points.count, builds.sorted()[2], queries.sorted()[2], checksum, cursorTimes.sorted()[2], cursorChecksum))
}

for count in [2_000, 80_000] {
    measure("Rolling path", points: (0..<count).map { i in
        RoutePoint(latitude: 37 + sin(Double(i) / 140) * 0.003,
                   longitude: -122 + Double(i) * 0.00001)
    })
}

// Alternate direction on closely spaced, curved traverses so the index has
// to group neighboring branches from different portions of the route.
measure("Hairpins", points: (0..<80_000).map { i in
    let row = i / 240, offset = i % 240
    let column = Double(row.isMultiple(of: 2) ? offset : 239 - offset)
    return RoutePoint(latitude: 37 + Double(row) * 0.000035 + sin(column * 0.035) * 0.0004,
                      longitude: -122 + column * 0.00002)
})
