import Foundation

struct RouteManeuverAnchor: Codable, Equatable {
    let metres: Double
    let point: RoutePoint

    func matches(_ track: RouteTrack, endingAt end: Double) -> Bool {
        metres.isFinite && metres > 0 && metres <= track.length && metres <= end
            && point.isValid && point.distance(to: track.point(at: metres)) <= 1
    }
}

/// Verifies each MapKit step in travel order, including steps without instruction
/// text. An intersection may appear several times on the same route.
struct RouteStepGeometry {
    let track: RouteTrack
    private var vertex: Int? = 0

    init(track: RouteTrack) { self.track = track }

    mutating func consume(_ shape: [RoutePoint], reportedDistance: Double) -> ClosedRange<Double>? {
        guard let start = vertex else { return nil }
        guard reportedDistance.isFinite, reportedDistance >= 0 else { vertex = nil; return nil }
        guard let first = shape.first else {
            if reportedDistance != 0 { vertex = nil }
            return nil
        }
        vertex = nil
        guard first.isValid, track.points[start].distance(to: first) <= 1 else { return nil }
        var index = start
        var previous = first
        for next in shape.dropFirst() {
            guard next.isValid else { return nil }
            let length = previous.distance(to: next)
            let expected = track.cumulative[index] + length
            // All source vertices survive route sampling. Limit the search to
            // this segment's length so a later visit cannot satisfy a mismatch.
            let tolerance = max(1, length * 0.0001)
            while index + 1 < track.points.count,
                  abs(track.cumulative[index + 1] - expected) < abs(track.cumulative[index] - expected) {
                index += 1
            }
            guard abs(track.cumulative[index] - expected) <= tolerance,
                  track.points[index].distance(to: next) <= 1 else { return nil }
            previous = next
        }
        guard index != start || reportedDistance <= 1 else { return nil }
        vertex = index
        return track.cumulative[start]...track.cumulative[index]
    }
}

enum TurnJumpLead {
    static let range = 2...8
    static let defaultSeconds = 4
    static let defaultsKey = "locus.turnJumpLeadSeconds"

    static func bounded(_ seconds: Int) -> Int {
        min(range.upperBound, max(range.lowerBound, seconds))
    }

    static func stored(in defaults: UserDefaults) -> Int {
        bounded(defaults.object(forKey: defaultsKey) as? Int ?? defaultSeconds)
    }
}
