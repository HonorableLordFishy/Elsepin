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

    private var serviceStatus: String {
        switch connection.lifecycle.state {
        case .idle: return "Unchecked"
        case .checking: return "Checking…"
        case .verified: return "Paired service reached"
        case .failed(let issue): return issue.title
        }
    }

    private var canCheck: Bool {
        !session.hasSession && !session.isBusy && !vpn.isInUse && !connection.tunnelDetected
            && connection.wifiAvailable == true && pairing.hasPairingFile && wifiAddress != nil
    }

    private var canUseForTeleport: Bool {
        guard canCheck, let address = wifiAddress else { return false }
        return connection.lifecycle.isVerified(now: Date(),
            prerequisite: connection.prerequisite(pairing: pairing, session: session),
            configuration: SetupConfiguration(pairingRevision: pairing.revision, tunnelAddress: address))
    }

    var body: some View {
        Section {
            LabeledContent("Teleport uses", value: selectedInterface == nil ? "LocalDevVPN" : "Direct Wi-Fi")
                .accessibilityIdentifier("developmentTunnel.teleportPath")
            LabeledContent("Pairing record", value: pairing.hasPairingFile ? "Present" : "Missing")
            LabeledContent("Direct developer service", value: serviceStatus)
                .accessibilityValue(serviceStatus)
                .accessibilityIdentifier("developmentTunnel.service")
            if connection.checking {
                Button("Cancel service check") { connection.cancelCheck() }
            } else {
                Button("Check direct Wi-Fi connection") {
                    guard canCheck else { return }
                    connection.startCheck(pairing: pairing, session: session, endpoint: { wifiAddress ?? "" })
                }
                .disabled(!canCheck || connection.nativeCheckOutstanding)
                .accessibilityIdentifier("developmentTunnel.checkService")
            }
            if canUseForTeleport && selectedInterface != connection.wifiInterfaceName {
                Button("Use direct Wi-Fi for Teleport") {
                    guard canUseForTeleport, let name = connection.wifiInterfaceName else { return }
                    selectedInterface = name
                }.accessibilityIdentifier("developmentTunnel.useDirect")
            }
            if selectedInterface != nil {
                Button("Use LocalDevVPN for Teleport") {
                    guard session.canChangeTunnelAddress else { return }
                    selectedInterface = nil
                }.disabled(!session.canChangeTunnelAddress)
            }
        } header: {
            Text("Direct Wi-Fi")
        } footer: {
            Text("Disconnect both VPNs, join Wi-Fi and check your existing pairing. If this iPhone accepts the direct connection, choose it for Teleport and return to the map.")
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
        .onChange(of: connection.tunnelDetected) { _, _ in connection.transportDidChange() }
        .onChange(of: session.hasSession) { _, active in if active { connection.transportDidChange() } }
    }
}
