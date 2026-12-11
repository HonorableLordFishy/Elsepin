import Foundation

/// A choice belongs to the place being travelled to, so reordering stops keeps
/// their incoming choices. A leg editor creates overrides without a hidden toggle.
struct RouteLegChoice: Codable, Equatable {
    var mode: TravelMode
    var speedMPH: Double
    var isValid: Bool { speedMPH.isFinite && mode.speedRangeMPH.contains(speedMPH) }
    static let destinationID = UUID(uuidString: "A6000000-0000-0000-0000-000000000001")!
}

struct RouteTravelSection: Identifiable, Codable, Equatable {
    var id: UUID
    var startMetres: Double
    var endMetres: Double
    var mode: TravelMode
    var speedMPH: Double
    var metresPerSecond: Double { SpeedConversion.metresPerSecond(mph: mode.clampedSpeedMPH(speedMPH)) }

    static func valid(_ sections: [Self], length: Double) -> Bool {
        guard !sections.isEmpty, sections.count <= 21, length.isFinite, length > 0,
              Set(sections.map(\.id)).count == sections.count else { return false }
        var cursor = 0.0
        for section in sections {
            guard section.startMetres.isFinite, section.endMetres.isFinite,
                  abs(section.startMetres - cursor) <= 0.05, section.endMetres > section.startMetres,
                  section.endMetres <= length + 0.05,
                  RouteLegChoice(mode: section.mode, speedMPH: section.speedMPH).isValid else { return false }
            cursor = section.endMetres
        }
        return abs(cursor - length) <= 0.05
    }
    static func current(in sections: [Self], at metres: Double) -> Self? {
        guard let index = currentIndex(in: sections, at: metres) else { return nil }
        return sections[index]
    }
    private static func currentIndex(in sections: [Self], at metres: Double) -> Int? {
        guard metres.isFinite else { return nil }
        return sections.firstIndex { metres < $0.endMetres - 0.001 } ?? sections.indices.last
    }
    func hasSameMovement(as other: Self) -> Bool {
        mode == other.mode && speedMPH == other.speedMPH
    }
    static func movementEnd(in sections: [Self], at metres: Double, length: Double) -> Double {
        guard let current = currentIndex(in: sections, at: metres) else { return length }
        for index in current..<(sections.count - 1) {
            let section = sections[index]
            if !section.hasSameMovement(as: sections[index + 1]) { return min(length, section.endMetres) }
        }
        // Saved sections allow a small rounding difference at the destination.
        return length
    }
    /// Editors describe the incoming fragment of a leg, not the fragment that
    /// playback will enter after crossing its endpoint.
    static func incoming(in sections: [Self], endingAt metres: Double) -> Self? {
        guard metres.isFinite, metres > 0 else { return nil }
        return sections.last { $0.startMetres < metres }
    }
    static func remainingSeconds(_ sections: [Self], from metres: Double,
                                 overrides: [UUID: Double] = [:]) -> Double {
        sections.reduce(0) { total, section in
            let remaining = max(0, section.endMetres - max(section.startMetres, metres))
            let speed = SpeedConversion.metresPerSecond(mph: section.mode.clampedSpeedMPH(overrides[section.id] ?? section.speedMPH))
            return total + remaining / speed
        }
    }
}

/// UI-only rehearsal. It has no device engine, connection, or session dependency.
/// Explicit time steps make pausing/background behavior independent of wall time.
struct RouteRehearsal {
    private(set) var metres = 0.0
    private(set) var waitingSeconds = 0.0
    private(set) var completedStops: Set<UUID> = []
    private(set) var waitingID: UUID?
    var isPlaying = false
    var rate = 10.0

    mutating func reset() { self = RouteRehearsal() }
    /// Seeking is a rehearsal-only action and always pauses playback. Stops
    /// before the cursor are complete; landing on a stop restores its full wait.
    mutating func seek(to requestedMetres: Double, length: Double, stops: [RouteStop],
                       sampleSignalWait: () -> Double = SimulatedTrafficLight.sampleWait) {
        guard requestedMetres.isFinite, length.isFinite, length > 0 else { return }
        metres = min(length, max(0, requestedMetres))
        isPlaying = false
        completedStops = Set(stops.filter { $0.metres < metres - 0.001 }.map(\.id))
        waitingID = nil
        waitingSeconds = 0
        for stop in stops where abs(stop.metres - metres) <= 0.001 {
            arrive(stop, sampleSignalWait: sampleSignalWait)
            if waitingID != nil { break }
        }
    }
    private mutating func arrive(_ stop: RouteStop, sampleSignalWait: () -> Double = SimulatedTrafficLight.sampleWait) {
        waitingSeconds = stop.visitWait(sample: sampleSignalWait)
        if waitingSeconds > 0 {
            waitingID = stop.id
        } else {
            completedStops.insert(stop.id)
        }
    }
    mutating func skipWait() {
        if let waitingID { completedStops.insert(waitingID) }
        waitingID = nil
        waitingSeconds = 0
    }
    mutating func advance(seconds: Double, length: Double, speed: Double,
                          sections: [RouteTravelSection], stops: [RouteStop]) {
        guard isPlaying, seconds.isFinite, seconds > 0, length.isFinite, length > 0,
              speed.isFinite, speed > 0, rate.isFinite else { return }
        // Never fast-forward through time spent backgrounded or suspended.
        var remainingTime = min(0.25, seconds) * min(100, max(1, rate))
        for _ in 0..<64 {
            if let waitingID {
                let consumed = min(waitingSeconds, remainingTime)
                waitingSeconds -= consumed
                remainingTime -= consumed
                if waitingSeconds <= 0 {
                    completedStops.insert(waitingID)
                    self.waitingID = nil
                } else { return }
            }
            if let stop = stops.first(where: { !completedStops.contains($0.id) }), stop.metres <= metres + 0.001 {
                arrive(stop)
                continue
            }
            if metres >= length - 0.001 { metres = length; isPlaying = false; return }
            guard remainingTime > 0 else { return }
            let section = RouteTravelSection.current(in: sections, at: metres)
            let boundary = min(length, stops.first(where: { !completedStops.contains($0.id) })?.metres ?? length,
                                RouteTravelSection.movementEnd(in: sections, at: metres, length: length))
            let velocity = section?.metresPerSecond ?? speed
            let movement = min(boundary - metres, remainingTime * velocity)
            guard movement > 0 else { return }
            metres += movement
            remainingTime -= movement / velocity
        }
    }
}

extension RouteLegChoice {
    init(from decoder: Decoder) throws {
        let fields = try decoder.container(keyedBy: CodingKeys.self)
        mode = try fields.decode(TravelMode.self, forKey: .mode)
        speedMPH = mode.migratedStoredSpeed(try fields.decode(Double.self, forKey: .speedMPH))
    }
}

extension RouteTravelSection {
    init(from decoder: Decoder) throws {
        let fields = try decoder.container(keyedBy: CodingKeys.self)
        id = try fields.decode(UUID.self, forKey: .id)
        startMetres = try fields.decode(Double.self, forKey: .startMetres)
        endMetres = try fields.decode(Double.self, forKey: .endMetres)
        mode = try fields.decode(TravelMode.self, forKey: .mode)
        speedMPH = mode.migratedStoredSpeed(try fields.decode(Double.self, forKey: .speedMPH))
    }
}
