import Foundation

/// Benchmark-only owner. Construction includes packing the Swift input and the
/// Rust-owned copy. The borrowed buffer never outlives withUnsafeBufferPointer.
final class RustRouteIndex {
    private let handle: OpaquePointer

    init(track: RouteTrack) {
        let vertices = track.points.indices.map { i in
            EPRouteVertex(longitude_degrees: track.points[i].longitude,
                          mercator_y: track.projectedY[i],
                          cumulative_metres: track.cumulative[i])
        }
        var created: OpaquePointer?
        let status = vertices.withUnsafeBufferPointer {
            ep_index_create($0.baseAddress, $0.count, &created)
        }
        precondition(status == 0 && created != nil, "Rust index construction failed: \(status)")
        handle = created!
    }

    deinit { precondition(ep_index_destroy(handle) == 0, "Rust index cleanup failed") }

    func nearest(to point: RoutePoint, preferredDistance: Double = 0,
                 within range: ClosedRange<Double>? = nil) -> (metres: Double, segmentIndex: Int)? {
        var result = EPNearestResult(metres: 0, segment_index: 0)
        let status = ep_index_nearest(handle, point.latitude, point.longitude, preferredDistance,
                                      range == nil ? 0 : 1, range?.lowerBound ?? 0,
                                      range?.upperBound ?? 0, &result)
        if status == 1 || status == 2 { return nil }
        precondition(status == 0, "Rust nearest failed: \(status)")
        return (result.metres, Int(result.segment_index))
    }
}

enum BenchmarkIndex {
    case native(RouteSnapIndex)
    case foreign(RustRouteIndex)

    init(track: RouteTrack) {
        if CommandLine.arguments.contains("--rust") { self = .foreign(RustRouteIndex(track: track)) }
        else { self = .native(RouteSnapIndex(track: track)) }
    }

    func nearest(to point: RoutePoint) -> (metres: Double, segmentIndex: Int)? {
        switch self {
        case .native(let index): return index.nearest(to: point)
        case .foreign(let index): return index.nearest(to: point)
        }
    }
}
