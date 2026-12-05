import NetworkExtension
import SwiftUI

struct PairedDeveloperConnectionSection: View {
    @EnvironmentObject private var pairing: PairingStore
    @EnvironmentObject private var session: SpoofSession
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage(DirectWiFiEndpoint.interfaceKey) private var selectedInterface: String?
    @StateObject private var connection = SetupConnectionModel()
    @ObservedObject private var vpn = DevelopmentTunnelController.shared

    private var wifiAddress: String? {
        guard let name = connection.wifiInterfaceName else { return nil }
        return DirectWiFiEndpoint.address(on: name)
    }

    private var prerequisite: String? {
        if session.hasSession || session.isBusy { return "Stop the active session first." }
        if connection.wifiAvailable == nil { return "Checking Wi-Fi…" }
        if connection.wifiAvailable == false || wifiAddress == nil { return "Join Wi-Fi on this iPhone." }
        if !pairing.hasPairingFile { return "Pair this iPhone in Setup." }
        if connection.tunnelDetected { return "Disconnect LocalDevVPN to try direct Wi-Fi." }
        if vpn.isInUse && vpn.status != .connected { return "Wait for the VPN to finish changing." }
        return nil
    }

    private var serviceStatus: String {
        if let prerequisite { return prerequisite }
        switch connection.lifecycle.state {
        case .idle: return "Unchecked"
        case .checking: return "Checking…"
        case .verified: return "Paired service reached"
        case .failed(.tunnelUnavailable): return "iPhone unreachable on direct Wi-Fi"
        case .failed(let issue): return issue.title
        }
    }

    var body: some View {
        Section {
            LabeledContent("Teleport uses", value: selectedInterface == nil ? "LocalDevVPN" : "Direct Wi-Fi")
                .accessibilityIdentifier("developmentTunnel.teleportPath")
            LabeledContent("Direct Wi-Fi", value: serviceStatus)
                .accessibilityValue(serviceStatus)
                .accessibilityIdentifier("developmentTunnel.service")
            if connection.checking {
                Button("Cancel check") { connection.cancelCheck() }
            } else {
                Button(selectedInterface == nil ? "Check and use direct Wi-Fi" : "Check direct Wi-Fi again") {
                    guard prerequisite == nil, let interface = connection.wifiInterfaceName else { return }
                    connection.startCheck(pairing: pairing, session: session, endpoint: { wifiAddress ?? "" }) { verified in
                        guard prerequisite == nil, interface == connection.wifiInterfaceName,
                              wifiAddress == verified.tunnelAddress else { return }
                        selectedInterface = interface
                    }
                }
                .disabled(prerequisite != nil || connection.nativeCheckOutstanding)
                .accessibilityIdentifier("developmentTunnel.checkService")
            }
            if selectedInterface != nil {
                Button("Use LocalDevVPN for Teleport") {
                    guard session.canChangeTunnelAddress else { return }
                    selectedInterface = nil
                    connection.transportDidChange()
                }.disabled(!session.canChangeTunnelAddress)
            }
        } header: {
            Text("Teleport connection")
        } footer: {
            if prerequisite == nil {
                if connection.issue == .tunnelUnavailable || connection.issue == .serviceUnavailable {
                    Text("Check Developer Mode and pairing. If this iPhone still won’t connect directly, use LocalDevVPN.")
                } else if connection.issue == .pairingRejected {
                    Text("Pair this iPhone again, then retry.")
                } else if case .verified = connection.lifecycle.state, selectedInterface != nil {
                    Text("Return to the map and tap Teleport.")
                } else {
                    Text("Use your existing pairing to check this iPhone. A successful check selects direct Wi-Fi for Teleport.")
                }
            }
        }
        .elsepinSettingsRows()
        .onAppear { if scenePhase == .active { connection.startMonitoring() } }
        .onDisappear { connection.leftForeground() }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { connection.startMonitoring() }
            else { connection.leftForeground() }
        }
        .onChange(of: pairing.revision) { _, _ in connection.pairingDidChange() }
        .onChange(of: vpn.status) { _, _ in
            if vpn.isInUse && vpn.status != .connected { connection.transportDidChange() }
        }
        .onChange(of: connection.tunnelDetected) { _, _ in connection.transportDidChange() }
        .onChange(of: session.hasSession) { _, active in if active { connection.transportDidChange() } }
    }
}
