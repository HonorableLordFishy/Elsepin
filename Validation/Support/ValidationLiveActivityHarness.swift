#if !ELSEPIN_UI_TESTING || !targetEnvironment(simulator)
#error("Live Activity fixtures must never compile into a device app")
#endif
import ActivityKit
import SwiftUI

/// The app supplies synthetic content only. SpringBoard renders the installed
/// extension, and no session, pairing service or notification is started.
struct ValidationLiveActivityHarness: View {
    @State private var owner = UUID()
    @State private var status = "Preparing activity fixture"
    @State private var ready = false

    var body: some View {
        VStack(spacing: 18) {
            Text(status).accessibilityIdentifier("activity.fixture.status")
            Button("Show pairing") { Task { await publish(pairing: true) } }.disabled(!ready)
            Button("Show route") { Task { await publish(pairing: false) } }.disabled(!ready)
            Button("End activity") { Task { await reset() } }
        }.task { await reset() }
    }

    @MainActor private func reset() async {
        ready = false
        SessionActivityController.shared.endPairing(owner: owner)
        SessionActivityController.shared.sync(id: owner, snapshot: nil)
        for _ in 0..<50 {
            let live = Activity<LocusActivityAttributes>.activities.contains { $0.activityState == .active || $0.activityState == .stale }
            if !live {
                owner = UUID()
                status = "Activity fixture ready"
                ready = true
                return
            }
            try? await Task.sleep(for: .milliseconds(100))
        }
        status = "The previous test activity is still present"
    }

    @MainActor private func publish(pairing: Bool) async {
        ready = false
        let controller = SessionActivityController.shared
        let now = Date()
        if pairing {
            controller.beginPairing(owner: owner, state: PairingActivity(stage: .waiting, now: now),
                                    style: ShiftVisualStyle.bloom.rawValue, icon: ShiftIconSelection().design.rawValue)
            controller.updatePairing(owner: owner, state: PairingActivity(stage: .code, code: "001234", now: now))
        } else {
            let journey = JourneyActivity(state: .moving, progress: 0.42, remainingMetres: 960, estimatedArrival: nil)
            let snapshot = SessionSnapshot(phase: .active, startedAt: now, lastConfirmedAt: now,
                expiresAt: now.addingTimeInterval(SessionTiming.evidenceLifetime(checkSeconds: 15)), lowPower: false,
                journey: journey, connectionCheckSeconds: 15, visualStyle: ShiftVisualStyle.ion.rawValue)
            controller.sync(id: owner, snapshot: snapshot)
        }
        // ActivityKit acceptance is only the prerequisite for the external UI test.
        for _ in 0..<50 {
            if let issue = controller.availabilityIssue {
                status = issue
                return
            }
            if Activity<LocusActivityAttributes>.activities.contains(where: {
                $0.attributes.sessionID == owner && (pairing ? $0.content.state.pairing?.stage == .code : $0.content.state.journey?.state == .moving)
            }) {
                status = "ActivityKit accepted"
                ready = true
                return
            }
            try? await Task.sleep(for: .milliseconds(100))
        }
        status = "ActivityKit did not accept the fixture"
    }
}
