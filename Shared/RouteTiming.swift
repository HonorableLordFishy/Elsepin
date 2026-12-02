import Foundation

/// Moving time only. Waits are added from RouteStopProgress so a seek, skipped
/// stop or partially completed wait cannot be counted twice. Uses the same
/// acceleration/corner rules as playback; it is not a real-road traffic ETA.
struct RouteTimingProfile {
    struct Sample { let metres: Double; let seconds: Double }
    let samples: [Sample]
    let approximatedTail: Bool
    private let restart: RestartApproach?
    var seconds: Double { samples.last?.seconds ?? 0 }

    init(track: RouteTrack, mode: TravelMode, speed: Double, smooth: Bool,
         stops: [RouteStop], sections: [RouteTravelSection]) {
        let speed = speed.isFinite && speed > 0 ? speed : mode.baseSpeed
        let sections = RouteTravelSection.valid(sections, length: track.length) ? sections : []
        let movementBoundaries: [Double] = zip(sections, sections.dropFirst()).compactMap { section, next in
            section.hasSameMovement(as: next) ? nil : section.endMetres
        }
        let boundaries = Array(Set(stops.filter { $0.isValid(length: track.length) }.map(\.metres)
            + movementBoundaries + [track.length])).filter { $0 > 0 && $0 <= track.length }.sorted()
        var output = [Sample(metres: 0, seconds: 0)]
        if !smooth {
            restart = nil
            // Exact piecewise distance/speed; changing display units never
            // changes the speed used here or in playback.
            var distance = 0.0, seconds = 0.0
            for boundary in boundaries {
                let section = RouteTravelSection.current(in: sections, at: distance)
                seconds += (boundary - distance) / (section?.metresPerSecond ?? speed)
                output.append(Sample(metres: boundary, seconds: seconds))
                distance = boundary
            }
            samples = output; approximatedTail = false
            return
        }
        let motion = RouteMotion(track: track)
        restart = RestartApproach(motion: motion, mode: mode, cruise: speed, sections: sections, boundaries: boundaries)
        var position = 0.0, elapsed = 0.0, velocity = 0.0
        var boundaryIndex = 0, turnIndex = 0
        // Bound work for pathological imported paths. Long straight sections
        // are integrated analytically; only acceleration/corners need ticks.
        for _ in 0..<12_000 {
            guard position < track.length - 0.001 else { break }
            while boundaryIndex < boundaries.count - 1, boundaries[boundaryIndex] <= position + 0.001 { boundaryIndex += 1 }
            let end = boundaries[boundaryIndex]
            let section = RouteTravelSection.current(in: sections, at: position)
            let currentMode = section?.mode ?? mode, cruise = section?.metresPerSecond ?? speed
            while turnIndex < motion.turns.count, motion.turns[turnIndex].metres < position - 10 { turnIndex += 1 }
            let lookAhead = max(25, cruise * cruise / (2 * RouteMotion.braking(for: currentMode)) + 10)
            let nextTurn = turnIndex < motion.turns.count ? motion.turns[turnIndex].metres : end
            let straight = min(end, nextTurn) - lookAhead - position
            if abs(velocity - cruise) < 0.000001, straight > cruise {
                elapsed += straight / cruise
                position += straight
            } else {
                let target = motion.target(cruise: cruise, position: position, stopAt: end, mode: currentMode)
                let step = RouteMotion.step(speed: velocity, target: target, remaining: end - position,
                                            mode: currentMode, smooth: true)
                guard step.metres > 0 else { break }
                elapsed += MovementPlaybackClock.routeInterval
                position = min(end, position + step.metres)
                velocity = step.speed
            }
            output.append(Sample(metres: position, seconds: elapsed))
        }
        let tail = position < track.length - 0.001
        if tail {
            let cruiseElapsed = sections.isEmpty ? position / speed
                : RouteTravelSection.remainingSeconds(sections, from: 0) - RouteTravelSection.remainingSeconds(sections, from: position)
            let ratio = cruiseElapsed > 0 ? max(1, elapsed / cruiseElapsed) : 1
            // Preserve section speeds in the bounded-work fallback too.
            for boundary in boundaries where boundary > position {
                let section = RouteTravelSection.current(in: sections, at: position)
                elapsed += (boundary - position) / (section?.metresPerSecond ?? speed) * ratio
                output.append(Sample(metres: boundary, seconds: elapsed))
                position = boundary
            }
        }
        samples = output; approximatedTail = tail
    }

    func remaining(from metres: Double) -> Double {
        guard metres.isFinite, let end = samples.last else { return seconds }
        if metres <= 0 { return seconds }
        if metres >= end.metres { return 0 }
        let upper = upperSample(at: metres, by: \.metres)
        let a = samples[upper - 1], b = samples[upper]
        let fraction = (metres - a.metres) / (b.metres - a.metres)
        return max(0, seconds - (a.seconds + (b.seconds - a.seconds) * fraction))
    }

    /// Invert the same moving-time profile used for the route estimate. Stop
    /// waits are independent. A short approach is clamped to the route start.
    func metres(before maneuver: Double, leadSeconds: Int) -> Double? {
        guard maneuver.isFinite, maneuver > 0, let end = samples.last,
              maneuver <= end.metres + 0.001, TurnJumpLead.range.contains(leadSeconds) else { return nil }
        if let restart { return restart.start(before: maneuver, seconds: leadSeconds) }
        let elapsed = seconds - remaining(from: maneuver) - Double(leadSeconds)
        guard elapsed > 0 else { return 0 }
        let upper = upperSample(at: elapsed, by: \.seconds)
        let a = samples[upper - 1], b = samples[upper]
        guard b.seconds > a.seconds else { return nil }
        return a.metres + (b.metres - a.metres) * (elapsed - a.seconds) / (b.seconds - a.seconds)
    }

    private func upperSample(at value: Double, by field: KeyPath<Sample, Double>) -> Int {
        var low = 1, high = samples.count - 1
        while low < high {
            let middle = (low + high) / 2
            if samples[middle][keyPath: field] < value { low = middle + 1 } else { high = middle }
        }
        return low
    }

    /// Playback resets velocity to zero after a confirmed seek. Reusing the
    /// cruising velocity from the middle of the profile would place a smooth
    /// highway approach much too far from the turn.
    private final class RestartApproach {
        let motion: RouteMotion
        let mode: TravelMode
        let cruise: Double
        let sections: [RouteTravelSection]
        let boundaries: [Double]
        private let lock = NSLock()
        private var last: (maneuver: Double, seconds: Int, start: Double)?

        init(motion: RouteMotion, mode: TravelMode, cruise: Double, sections: [RouteTravelSection], boundaries: [Double]) {
            self.motion = motion
            self.mode = mode
            self.cruise = cruise
            self.sections = sections
            self.boundaries = boundaries
        }

        func start(before maneuver: Double, seconds: Int) -> Double {
            lock.lock()
            defer { lock.unlock() }
            if let last, last.maneuver == maneuver, last.seconds == seconds { return last.start }
            let fastest = max(cruise, sections.map(\.metresPerSecond).max() ?? 0)
            var lower = max(0, maneuver - Double(seconds) * fastest)
            var upper = maneuver
            let ticks = Int(Double(seconds) / MovementPlaybackClock.routeInterval)
            while upper - lower > 0.005 {
                let trial = (lower + upper) / 2
                var position = trial, velocity = 0.0
                for _ in 0..<ticks {
                    guard position < maneuver,
                          let end = boundaries.first(where: { $0 > position }) else { break }
                    let section = RouteTravelSection.current(in: sections, at: position)
                    let mode = section?.mode ?? self.mode
                    let target = motion.target(cruise: section?.metresPerSecond ?? cruise,
                                               position: position, stopAt: end, mode: mode)
                    let step = RouteMotion.step(speed: velocity, target: target, remaining: end - position,
                                                mode: mode, smooth: true)
                    position = min(end, position + step.metres)
                    velocity = step.speed
                }
                if position >= maneuver { upper = trial } else { lower = trial }
            }
            last = (maneuver, seconds, lower)
            return lower
        }
    }
}

/// One entry per immutable PlannedRoute. Repeated UI/Activity updates only do
/// a key comparison and binary lookup, not a simulation on every refresh.
final class RouteTimingCache {
    private struct Key: Equatable {
        let routeID: UUID
        let mode: TravelMode
        let speed: Double
        let smooth: Bool
        let stops: [RouteStop]
        let sections: [RouteTravelSection]
    }
    private var stored: (key: Key, profile: RouteTimingProfile)?
    private let lock = NSLock()
    func profile(routeID: UUID, track: RouteTrack, mode: TravelMode, speed: Double,
                 smooth: Bool, stops: [RouteStop], sections: [RouteTravelSection]) -> RouteTimingProfile {
        let key = Key(routeID: routeID, mode: mode, speed: speed, smooth: smooth, stops: stops, sections: sections)
        lock.lock()
        if let stored, stored.key == key { lock.unlock(); return stored.profile }
        lock.unlock()
        let profile = RouteTimingProfile(track: track, mode: mode, speed: speed, smooth: smooth, stops: stops, sections: sections)
        lock.lock(); stored = (key, profile); lock.unlock()
        return profile
    }
}
