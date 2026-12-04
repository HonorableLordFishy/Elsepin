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
                Text(detail).font(.footnote).foregroundStyle(.secondary)
            }
            if controller.activity == .starting {
                Button("Cancel connection test") { controller.disconnect() }
            } else if controller.canDisconnect {
                Button("Disconnect") { controller.disconnect() }
            } else {
                Button("Connect for one minute") { confirmStart = true }
                    .disabled(!canStart() || controller.activity != .idle || controller.isInUse)
                    .accessibilityIdentifier("developmentTunnel.connect")
            }
            if controller.hasConfiguration {
                Button("Remove test configuration") { controller.removeConfiguration() }
                    .disabled(controller.activity != .idle || controller.isInUse)
            }
        } header: {
            Text("Built-in VPN test")
        } footer: {
            Text(canStart()
                 ? "Tests whether iOS can start and stop Elsepin’s extension. Developer traffic still uses LocalDevVPN."
                 : "End your active session and disconnect LocalDevVPN before starting this test.")
        }
        .elsepinSettingsRows()
        .confirmationDialog("Connect Elsepin’s test VPN?", isPresented: $confirmStart, titleVisibility: .visible) {
            Button("Connect test VPN") {
                controller.connect { canStart() && !LocalDevVPN.hasMatchingInterface }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Disconnect other VPNs first. iOS may switch away from an active VPN and ask to add Elsepin’s configuration. The test ends after one minute. It requests no traffic routes or DNS changes.")
        }
        .onAppear { controller.refresh() }
        .onChange(of: scenePhase) { _, phase in if phase == .active { controller.refresh() } }
        .onReceive(NotificationCenter.default.publisher(for: .NEVPNStatusDidChange)) { _ in
            controller.updateStatus()
        }
    }
}
