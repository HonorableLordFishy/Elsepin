import Foundation
import NetworkExtension
import SwiftUI

@MainActor
struct DevelopmentTunnelSigningSection: View {
    let canStart: Bool
    @StateObject private var check = ProviderSigningCheck.shared
    @State private var confirmStart = false

    var body: some View {
        Section("On-device signing check") {
            Text(check.result).accessibilityIdentifier("developmentTunnel.signingResult")
            if check.activity == .checking {
                Button("Cancel check") { check.cancel() }
            } else if check.activity == .removing {
                ProgressView("Removing test configuration…")
            } else {
                Button("Check provider signing") { confirmStart = true }
                    .disabled(!canStart)
                Button("Remove test configuration") { check.removeConfiguration() }
            }
            if !canStart {
                Text("End your active session and disconnect LocalDevVPN before testing.")
                    .font(.footnote).foregroundStyle(.secondary)
            }
        }
        .confirmationDialog("Start VPN signing check?", isPresented: $confirmStart) {
            Button("Start check") { if canStart { check.start() } }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Disconnect any active VPN first. iOS may ask to add a test configuration. Elsepin will briefly launch its extension and then remove the configuration.")
        }
    }
}

@MainActor
private final class ProviderSigningCheck: ObservableObject {
    static let shared = ProviderSigningCheck()
    enum Activity { case idle, checking, removing }
    @Published private(set) var activity = Activity.idle
    @Published private(set) var result = "Check whether this iPhone can launch Elsepin’s signed VPN extension."
    private var operation: Task<Void, Never>?

    private var providerID: String? {
        Bundle.main.bundleIdentifier.map { $0 + SigningCheckReceipt.bundleSuffix }
    }

    private func ownedConfigurations() async throws -> [NETunnelProviderManager] {
        guard let providerID else { throw CheckError.configuration }
        let managers = try await NETunnelProviderManager.loadAllFromPreferences()
        return managers.filter {
            guard let tunnel = $0.protocolConfiguration as? NETunnelProviderProtocol else { return false }
            return tunnel.providerBundleIdentifier == providerID
                && tunnel.providerConfiguration?["purpose"] as? String == SigningCheckReceipt.purpose
        }
    }

    func start() {
        guard activity == .idle else { return }
        activity = .checking
        result = "Waiting for iOS to allow the test configuration…"
        operation = Task {
            defer {
                operation = nil
                activity = .idle
            }
            var saved: NETunnelProviderManager?
            let attempt = UUID()
            let receipt = SigningCheckReceipt.url
            defer { if let receipt { try? FileManager.default.removeItem(at: receipt) } }
            do {
                guard let receipt, let providerID else { throw CheckError.sharedGroup }
                let existing = try await ownedConfigurations()
                guard existing.count <= 1 else { throw CheckError.configuration }
                let manager = existing.first ?? NETunnelProviderManager()
                if existing.isEmpty {
                    let tunnel = NETunnelProviderProtocol()
                    tunnel.providerBundleIdentifier = providerID
                    tunnel.providerConfiguration = ["purpose": SigningCheckReceipt.purpose]
                    tunnel.serverAddress = "Elsepin signing check"
                    manager.protocolConfiguration = tunnel
                    manager.localizedDescription = "Elsepin signing check"
                }
                try Task.checkCancellation()
                manager.isEnabled = true
                try await manager.saveToPreferences()
                saved = manager
                try await manager.loadFromPreferences()
                try Task.checkCancellation()
                guard let session = manager.connection as? NETunnelProviderSession else { throw CheckError.configuration }
                result = "Waiting for the signed extension to answer…"
                try session.startTunnel(options: ["attempt": attempt.uuidString as NSString])
                let clock = ContinuousClock()
                let deadline = clock.now.advanced(by: .seconds(20))
                let expected = Data(attempt.uuidString.utf8)
                while (try? Data(contentsOf: receipt)) != expected {
                    try Task.checkCancellation()
                    guard clock.now < deadline else { throw CheckError.noReceipt }
                    try await Task.sleep(for: .milliseconds(250))
                }
                result = "iOS launched the signed extension. The local developer connection still needs its own test."
            } catch is CancellationError {
                result = "Signing check cancelled."
            } catch let error as CheckError {
                result = error.message
            } catch {
                result = "iOS did not complete the signing check. Check VPN consent and the signed app and extension profiles."
            }
            if let saved {
                saved.connection.stopVPNTunnel()
                do { try await saved.removeFromPreferences() }
                catch { result += " Use Remove test configuration to finish cleanup." }
            }
        }
    }

    func cancel() { operation?.cancel() }

    func removeConfiguration() {
        guard activity == .idle else { return }
        activity = .removing
        operation = Task {
            defer {
                operation = nil
                activity = .idle
            }
            do {
                for manager in try await ownedConfigurations() {
                    manager.connection.stopVPNTunnel()
                    try await manager.removeFromPreferences()
                }
                result = "Test configuration cleared."
            } catch {
                result = "iOS could not remove the test configuration. You can remove Elsepin signing check in iOS VPN settings."
            }
        }
    }

    private enum CheckError: Error {
        case sharedGroup, configuration, noReceipt

        var message: String {
            switch self {
            case .sharedGroup: "The signed app could not access its shared app group."
            case .configuration: "Check the provider configuration, or remove the previous test configuration and try again."
            case .noReceipt: "The extension did not confirm launch within 20 seconds. Check the app group and VPN permission in both signed profiles."
            }
        }
    }
}
