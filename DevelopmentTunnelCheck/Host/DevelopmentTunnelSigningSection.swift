import Foundation
import NetworkExtension
import SwiftUI

@MainActor
struct DevelopmentTunnelSigningSection: View {
    let canStart: () -> Bool
    @ObservedObject var controller: DevelopmentTunnelController
    @Environment(\.scenePhase) private var scenePhase
    @State private var confirmStart = false

    var body: some View {
        Section {
            LabeledContent("iOS VPN status", value: controller.statusText)
                .accessibilityIdentifier("developmentTunnel.systemStatus")
            if let detail = controller.detail {
                DisclosureGroup("Technical details") { Text(detail).font(.footnote).foregroundStyle(.secondary) }
            }
            if controller.activity == .starting {
                Button("Cancel connection test") { controller.disconnect() }.elsepinRowAction()
            } else if controller.canDisconnect {
                Button("Disconnect") { controller.disconnect() }.elsepinRowAction()
            } else {
                Button("Connect for one minute") { confirmStart = true }.elsepinRowAction()
                    .disabled(!canStart() || controller.activity != .idle || controller.isInUse)
                    .accessibilityIdentifier("developmentTunnel.connect")
            }
            if controller.hasConfiguration {
                Button("Remove test configuration") { controller.removeConfiguration() }.elsepinRowAction(destructive: true)
                    .disabled(controller.activity != .idle || controller.isInUse)
            }
        } header: {
            Text("Extension status")
        } footer: {
            Text(canStart()
                 ? "Tests VPN signing for one minute. Teleport keeps using the connection selected on the previous screen."
                 : "End your active session and disconnect LocalDevVPN before starting this test.")
        }
        .elsepinSettingsRows()
        .alert("Connect Elsepin’s test VPN?", isPresented: $confirmStart) {
            Button("Connect test VPN") {
                controller.connect { canStart() && !LocalDevVPN.hasMatchingInterface }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("iOS may ask to add a VPN or switch off another one. The test ends after one minute.")
        }
        .onAppear { controller.refresh() }
        .onChange(of: scenePhase) { _, phase in if phase == .active { controller.refresh() } }
        .onReceive(NotificationCenter.default.publisher(for: .NEVPNStatusDidChange)) { _ in
            controller.updateStatus()
        }
    }
}
