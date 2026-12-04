#if !ELSEPIN_UI_TESTING || !targetEnvironment(simulator)
#error("This fixture is for the isolated simulator app only")
#endif
import SwiftUI

struct ValidationJoystickTrayProbe: ViewModifier {
    let point: RoutePoint?
    @State private var acceptedPointChanges = 0

    func body(content: Content) -> some View {
        if ValidationFixture.scenario == "held-location" {
            content
                .onChange(of: point) { previous, latest in
                    if previous != nil, latest != nil { acceptedPointChanges += 1 }
                }
                .overlay(alignment: .topLeading) {
                    Text(String(acceptedPointChanges))
                        .foregroundStyle(.clear)
                        .accessibilityIdentifier("validation.joystickTrayPointChanges")
                        .allowsHitTesting(false)
                }
        } else {
            content
        }
    }
}

struct ValidationJoystickPresets: View {
    @EnvironmentObject private var session: SpoofSession
    @EnvironmentObject private var pairing: PairingStore
    @State private var status = "Checking joystick speeds"
    @State private var measurementJSON = ""

    var body: some View {
        Text(status).accessibilityValue(measurementJSON).task {
            session.changeTravelMode(.walk)
            session.setSpeedMPH(2, for: .walk)
            session.setUsualSpeedMPH(4, for: .walk)
            guard session.teleport(to: ValidationFixture.points[0], pairing: pairing) else { return }
            for _ in 0..<100 where session.effectivePhase != .active || session.isBusy {
                try? await Task.sleep(for: .milliseconds(75))
            }
            guard session.startJoystick(pairing: pairing) == nil,
                  session.speedMPH(for: .walk) == 4 else { return }
            session.setSpeedMPH(3, for: .walk)
            guard session.speedMPH(for: .walk) == 3, session.usualSpeedMPH(for: .walk) == 4 else { return }
            guard let walking = await measure(speed: 3, tolerance: 0.15, heading: 90,
                stick: CGVector(dx: 0, dy: -1), direction: .east) else { return }
            session.setUsualSpeedMPH(5, for: .walk)
            guard session.speedMPH(for: .walk) == 5 else { return }
            session.setUsualSpeedMPH(199, for: .drive)
            session.changeTravelMode(.drive)
            guard session.speedMPH(for: .drive) == 199 else { return }
            session.setSpeedMPH(85, for: .drive)
            guard session.speedMPH(for: .drive) == 85,
                  let driving = await measure(speed: 85, tolerance: 3, heading: 90,
                    stick: CGVector(dx: 1, dy: 0), direction: .south) else { return }
            session.setSpeedMPH(200, for: .drive)
            guard session.speedMPH(for: .drive) == 200, session.usualSpeedMPH(for: .drive) == 199 else { return }
            guard let maximum = await measure(speed: 200, tolerance: 5, heading: 0,
                stick: CGVector(dx: 0, dy: -1), direction: .north) else { return }
            session.setSpeedMPH(201, for: .drive)
            guard session.speedMPH(for: .drive) == 200 else { return }
            session.changeTravelMode(.walk)
            guard session.speedMPH(for: .walk) == 5 else { return }
            session.changeTravelMode(.drive)
            guard session.speedMPH(for: .drive) == 199 else { return }
            session.setSpeedMPH(85, for: .drive)
            session.stopJoystick()
            guard session.startJoystick(pairing: pairing) == nil,
                  session.speedMPH(for: .drive) == 199 else { return }
            guard let data = try? JSONEncoder().encode([walking, driving, maximum]) else {
                status = "Joystick measurement encoding failed"
                return
            }
            measurementJSON = String(decoding: data, as: UTF8.self)
            status = "Joystick presets passed"
        }
    }

    private func measure(speed: Double, tolerance: Double, heading: Double, stick: CGVector,
                         direction: Direction) async -> Measurement? {
        let before = LocationEngine.confirmedPlaybackWrites().count
        session.updateJoystickMapHeading(heading)
        session.updateJoystick(vector: stick)
        var writes: [LocationEngine.PlaybackWrite] = []
        for _ in 0..<100 {
            writes = Array(LocationEngine.confirmedPlaybackWrites().dropFirst(before))
            if writes.count >= 12 { break }
            try? await Task.sleep(for: .milliseconds(50))
        }
        session.updateJoystick(vector: .zero)
        guard let first = writes.first, let last = writes.last, writes.count >= 12 else {
            status = "Joystick movement at \(speed) mph did not complete twelve commands"
            return nil
        }
        let start = RoutePoint(latitude: first.latitude, longitude: first.longitude)
        let end = RoutePoint(latitude: last.latitude, longitude: last.longitude)
        let dispatchIntervals = zip(writes, writes.dropFirst()).map { prior, next in next.startedAt - prior.startedAt }
        let latencies = writes.map { $0.confirmedAt - $0.startedAt }
        let dispatchSpan = last.startedAt - first.startedAt
        let confirmedSpan = last.confirmedAt - first.confirmedAt
        guard dispatchSpan.isFinite, dispatchSpan > 0, confirmedSpan.isFinite, confirmedSpan > 0,
              dispatchIntervals.allSatisfy({ $0.isFinite && $0 > 0 }),
              latencies.allSatisfy({ $0.isFinite && $0 > 0 }) else {
            status = "Invalid joystick command timing at \(speed) mph"
            return nil
        }
        let acceptedSpeed = SpeedConversion.mph(metresPerSecond: start.distance(to: end) / dispatchSpan)
        guard abs(acceptedSpeed - speed) <= tolerance, direction.matches(from: start, to: end) else {
            status = "Joystick at \(speed) mph measured \(acceptedSpeed) mph or moved along an unexpected axis"
            return nil
        }
        // Allow an in-flight write to settle before checking for further movement.
        try? await Task.sleep(for: .milliseconds(300))
        let settled = LocationEngine.confirmedPlaybackWrites().count
        try? await Task.sleep(for: .milliseconds(400))
        guard LocationEngine.confirmedPlaybackWrites().count == settled else {
            status = "Joystick kept moving after release at \(speed) mph"
            return nil
        }
        return Measurement(targetMPH: speed, acceptedMPH: acceptedSpeed, acceptedWriteCount: writes.count,
            acceptedWritesPerSecond: Double(writes.count - 1) / confirmedSpan,
            medianWriteIntervalMilliseconds: median(dispatchIntervals) * 1_000,
            medianAdapterLatencyMilliseconds: median(latencies) * 1_000,
            headingDegrees: heading, stickRight: Double(stick.dx), stickDown: Double(stick.dy))
    }

    private func median(_ values: [Double]) -> Double {
        let sorted = values.sorted()
        let middle = sorted.count / 2
        return sorted.count.isMultiple(of: 2) ? (sorted[middle - 1] + sorted[middle]) / 2 : sorted[middle]
    }

    private enum Direction {
        case north, east, south

        func matches(from start: RoutePoint, to end: RoutePoint) -> Bool {
            switch self {
            case .north: return end.latitude > start.latitude && abs(end.longitude - start.longitude) < 0.000001
            case .east: return end.longitude > start.longitude && abs(end.latitude - start.latitude) < 0.000001
            case .south: return end.latitude < start.latitude && abs(end.longitude - start.longitude) < 0.000001
            }
        }
    }

    private struct Measurement: Encodable {
        let targetMPH: Double
        let acceptedMPH: Double
        let acceptedWriteCount: Int
        let acceptedWritesPerSecond: Double
        let medianWriteIntervalMilliseconds: Double
        let medianAdapterLatencyMilliseconds: Double
        let headingDegrees: Double
        let stickRight: Double
        let stickDown: Double
    }
}
