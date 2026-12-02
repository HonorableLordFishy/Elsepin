import Foundation

// Compile with -O alongside Shared/RouteGeometry.swift. The checksum keeps the
// lookups observable and makes it possible to compare equivalent implementations.
for count in [2_000, 80_000] {
    let points = (0..<count).map { i in
        RoutePoint(latitude: 37 + sin(Double(i) / 140) * 0.003,
                   longitude: -122 + Double(i) * 0.00001)
    }
    let track = RouteTrack(points)!
    var builds: [Double] = [], queries: [Double] = []
    var checksum = 0.0
    for pass in 0...5 {
        let start = DispatchTime.now().uptimeNanoseconds
        let index = RouteSnapIndex(track: track)
        let built = DispatchTime.now().uptimeNanoseconds
        for sample in 1...128 {
            let query = points[sample * (points.count - 1) / 129]
            checksum += index.nearest(to: query)!.metres
        }
        let finished = DispatchTime.now().uptimeNanoseconds
        if pass > 0 {
            builds.append(Double(built - start) / 1_000_000)
            queries.append(Double(finished - built) / 1_000_000)
        }
    }
    print(String(format: "%d points, median build %.2f ms, 128 queries %.2f ms, checksum %.3f",
                 count, builds.sorted()[2], queries.sorted()[2], checksum))
}
