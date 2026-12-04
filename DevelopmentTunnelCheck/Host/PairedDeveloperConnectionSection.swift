import NetworkExtension
import SwiftUI

struct PairedDeveloperConnectionSection: View {
    @EnvironmentObject private var pairing: PairingStore
    @EnvironmentObject private var session: SpoofSession
    @Environment(\.scenePhase) private var scenePhase
    @StateObject private var connection = SetupConnectionModel()
    @ObservedObject private var vpn = DevelopmentTunnelController.shared

    private var serviceStatus: String {
        switch connection.lifecycle.state {
        case .idle: return "Unchecked"
        case .checking: return "Checking…"
        case .verified: return "Paired service reached"
        case .failed(let issue): return issue.title
        }
    }

    var body: some View {
        Section {
            LabeledContent("Pairing record", value: pairing.hasPairingFile ? "Present" : "Missing")
            LabeledContent("Developer service", value: serviceStatus)
                .accessibilityIdentifier("developmentTunnel.service")
            if connection.checking {
                Button("Cancel service check") { connection.cancelCheck() }
            } else {
                Button("Check paired connection") { connection.startCheck(pairing: pairing, session: session) }
                    .disabled(session.hasSession || session.isBusy || connection.nativeCheckOutstanding
                              || vpn.isInUse && vpn.status != .connected)
                    .accessibilityIdentifier("developmentTunnel.checkService")
            }
        } header: {
            Text("Paired iPhone")
        } footer: {
            Text("Checks the current path to the paired developer service without moving your location. A successful check does not identify which VPN carried it.")
        }
        .elsepinSettingsRows()
        .onAppear { if scenePhase == .active { connection.startMonitoring() } }
        .onDisappear { connection.leftForeground() }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { connection.startMonitoring() }
            else { connection.leftForeground() }
        }
        .onChange(of: pairing.revision) { _, _ in connection.pairingDidChange() }
        .onChange(of: vpn.status) { _, _ in connection.transportDidChange() }
        .onChange(of: session.hasSession) { _, active in if active { connection.transportDidChange() } }
    }
}
