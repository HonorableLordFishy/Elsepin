#if !ELSEPIN_UI_TESTING || !targetEnvironment(simulator)
#error("This fixture is for the isolated simulator app only")
#endif
import SwiftUI

struct ValidationJoystickPresets: View {
    @EnvironmentObject private var session: SpoofSession
    @EnvironmentObject private var pairing: PairingStore
    @State private var status = "Checking joystick speeds"

    var body: some View {
        Text(status).task {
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
            session.setUsualSpeedMPH(5, for: .walk)
            guard session.speedMPH(for: .walk) == 5 else { return }
            session.setUsualSpeedMPH(199, for: .drive)
            session.changeTravelMode(.drive)
            guard session.speedMPH(for: .drive) == 199 else { return }
            session.setSpeedMPH(200, for: .drive)
            guard session.speedMPH(for: .drive) == 200, session.usualSpeedMPH(for: .drive) == 199 else { return }
            guard await measureDriveOverride() else { return }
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
            status = "Joystick presets passed"
        }
    }

    private func measureDriveOverride() async -> Bool {
        let before = LocationEngine.confirmedPlaybackWrites().count
        session.updateJoystickMapHeading(0)
        session.updateJoystick(vector: CGVector(dx: 0, dy: -1))
        var writes: [LocationEngine.PlaybackWrite] = []
        for _ in 0..<100 {
            writes = Array(LocationEngine.confirmedPlaybackWrites().dropFirst(before))
            if writes.count >= 12 { break }
            try? await Task.sleep(for: .milliseconds(50))
        }
        session.updateJoystick(vector: .zero)
        guard let first = writes.first, let last = writes.last, writes.count >= 12 else {
            status = "Joystick movement did not complete twelve commands"
            return false
        }
        let start = RoutePoint(latitude: first.latitude, longitude: first.longitude)
        let end = RoutePoint(latitude: last.latitude, longitude: last.longitude)
        let speed = SpeedConversion.mph(metresPerSecond: start.distance(to: end) / (last.startedAt - first.startedAt))
        guard abs(speed - 200) <= 5, end.latitude > start.latitude,
              abs(start.longitude - end.longitude) < 0.000001 else {
            status = "Joystick moved at \(speed) mph from \(start) to \(end)"
            return false
        }
        // Allow an in-flight write to settle before checking for further movement.
        try? await Task.sleep(for: .milliseconds(300))
        let settled = LocationEngine.confirmedPlaybackWrites().count
        try? await Task.sleep(for: .milliseconds(400))
        guard LocationEngine.confirmedPlaybackWrites().count == settled else {
            status = "Joystick kept moving after release"
            return false
        }
        return true
    }
}
