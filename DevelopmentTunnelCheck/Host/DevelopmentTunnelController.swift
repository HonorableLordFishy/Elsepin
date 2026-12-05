import Foundation
import Combine
import NetworkExtension

@MainActor
final class DevelopmentTunnelController: ObservableObject {
    static let shared = DevelopmentTunnelController()

    enum Activity { case idle, loading, starting, removing }
    @Published private(set) var activity = Activity.idle
    @Published private(set) var status: NEVPNStatus?
    @Published private(set) var hasConfiguration = false
    @Published private(set) var configurationKnown = false
    @Published private(set) var detail: String?

    private var manager: NETunnelProviderManager?
    private var operation: Task<Void, Never>?

    var canDisconnect: Bool {
        status == .connecting || status == .connected || status == .reasserting
    }
    var isInUse: Bool { canDisconnect || status == .disconnecting || activity == .starting }

    var statusText: String {
        if activity == .loading && status == nil { return "Checking…" }
        guard let status else { return configurationKnown && !hasConfiguration ? "Off" : "Unavailable" }
        switch status {
        case .invalid: return "Configuration unavailable"
        case .disconnected: return "Disconnected"
        case .connecting: return "Connecting…"
        case .connected: return "Connected for testing"
        case .reasserting: return "Reconnecting…"
        case .disconnecting: return "Disconnecting…"
        @unknown default: return "Unknown"
        }
    }

    private func loadOwnedConfiguration() async throws -> NETunnelProviderManager? {
        guard let identifier = Bundle.main.bundleIdentifier else { throw CheckError.configuration }
        let managers = try await NETunnelProviderManager.loadAllFromPreferences()
        let owned = managers.filter { manager in
            guard let tunnel = manager.protocolConfiguration as? NETunnelProviderProtocol else { return false }
            return tunnel.providerBundleIdentifier == identifier + SigningCheckReceipt.bundleSuffix
                && tunnel.providerConfiguration?["purpose"] as? String == SigningCheckReceipt.purpose
        }
        guard owned.count <= 1 else { throw CheckError.duplicates }
        return owned.first
    }

    private func use(_ manager: NETunnelProviderManager?) {
        self.manager = manager
        hasConfiguration = manager != nil
        configurationKnown = true
        updateStatus()
    }

    func updateStatus() {
        let previous = status
        let next = manager?.connection.status
        if previous != next { status = next }
        if next == .disconnected, detail == "Disconnect requested." { detail = "Disconnected." }
    }

    func refresh() {
        guard activity == .idle else { updateStatus(); return }
        activity = .loading
        Task {
            defer { activity = .idle }
            do { use(try await loadOwnedConfiguration()) }
            catch {
                use(nil)
                configurationKnown = false
                detail = errorMessage(error)
            }
        }
    }

    func connect(whileEligible eligible: @escaping @MainActor () -> Bool) {
        guard activity == .idle, !isInUse, eligible() else { return }
        activity = .starting
        detail = "Waiting for iOS VPN permission…"
        operation = Task {
            defer { operation = nil; activity = .idle; updateStatus() }
            var requestedStart = false
            var newlySaved: NETunnelProviderManager?
            var failureContext = "Couldn’t read the iOS VPN configuration."
            do {
                let existing = try await loadOwnedConfiguration()
                use(existing)
                try Task.checkCancellation()
                guard !canDisconnect, status != .disconnecting else {
                    detail = "iOS already has an active test connection."
                    return
                }
                guard eligible(), let id = Bundle.main.bundleIdentifier else { throw CheckError.conflict }
                let config = existing ?? NETunnelProviderManager()
                if existing == nil {
                    let tunnel = NETunnelProviderProtocol()
                    tunnel.providerBundleIdentifier = id + SigningCheckReceipt.bundleSuffix
                    tunnel.providerConfiguration = ["purpose": SigningCheckReceipt.purpose]
                    tunnel.serverAddress = "Elsepin on-device test"
                    config.protocolConfiguration = tunnel
                    config.localizedDescription = "Elsepin development tunnel test"
                }
                if existing == nil || !config.isEnabled {
                    config.isEnabled = true
                    failureContext = "iOS couldn’t save this VPN. Check VPN permission and the signed app profile."
                    try await config.saveToPreferences()
                    if existing == nil { newlySaved = config }
                    use(config)
                }
                failureContext = "Couldn’t reload the saved VPN. Reopen this test and try again."
                try await config.loadFromPreferences()
                use(config)
                try Task.checkCancellation()
                guard eligible() else { throw CheckError.conflict }
                guard let session = config.connection as? NETunnelProviderSession else { throw CheckError.configuration }
                let attempt = UUID()
                let expected = Data(attempt.uuidString.utf8)
                let receipt = SigningCheckReceipt.url
                failureContext = "iOS couldn’t start the VPN extension. Check its signed profile."
                try session.startTunnel(options: ["attempt": attempt.uuidString as NSString])
                requestedStart = true
                detail = "Waiting for the extension to start…"
                let clock = ContinuousClock()
                let deadline = clock.now.advanced(by: .seconds(20))
                var observedStart = false
                var enteredProvider = false
                repeat {
                    try Task.checkCancellation()
                    updateStatus()
                    if !enteredProvider, let receipt {
                        enteredProvider = (try? Data(contentsOf: receipt)) == expected
                    }
                    if status == .connected {
                        detail = enteredProvider
                            ? "iOS confirmed the extension started."
                            : "iOS reports connected. The extension receipt is unavailable."
                        return
                    }
                    if status == .connecting || status == .reasserting { observedStart = true }
                    if (observedStart || enteredProvider) && (status == .disconnected || status == .invalid) { break }
                    try await Task.sleep(for: .milliseconds(300))
                } while clock.now < deadline
                session.stopVPNTunnel()
                detail = enteredProvider
                    ? "The signed extension launched, but iOS did not establish the test connection."
                    : "iOS never confirmed startup. Check VPN permission and extension signing."
            } catch is CancellationError {
                if requestedStart { manager?.connection.stopVPNTunnel() }
                detail = "Connection test cancelled."
                if let newlySaved {
                    do { try await newlySaved.removeFromPreferences(); use(nil) }
                    catch { detail = "Connection test cancelled. Use Remove test configuration to finish cleanup." }
                }
            } catch {
                detail = errorMessage(error, fallback: failureContext)
            }
        }
    }

    func disconnect() {
        if activity == .starting { operation?.cancel() }
        if canDisconnect { manager?.connection.stopVPNTunnel() }
        if activity != .starting { detail = "Disconnect requested." }
        updateStatus()
    }

    func removeConfiguration() {
        guard activity == .idle, !isInUse else { return }
        activity = .removing
        Task {
            defer { activity = .idle }
            do {
                let owned = try await loadOwnedConfiguration()
                use(owned)
                guard !isInUse else { detail = "Disconnect the test VPN before removing it."; return }
                if let owned { try await owned.removeFromPreferences() }
                use(nil)
                if let receipt = SigningCheckReceipt.url { try? FileManager.default.removeItem(at: receipt) }
                detail = "Test configuration removed."
            } catch { detail = errorMessage(error) }
        }
    }

    private enum CheckError: Error { case duplicates, configuration, conflict }

    private func errorMessage(_ error: Error, fallback: String = "Check iOS VPN permission and extension signing.") -> String {
        if let check = error as? CheckError {
            switch check {
            case .duplicates: return "Multiple Elsepin test configurations exist. Remove the old test entries in iOS VPN settings, then reopen this page."
            case .configuration: return "The test VPN configuration is unavailable. Check the signed app and extension profiles."
            case .conflict: return "End your active Elsepin session and disconnect the other VPN before connecting."
            }
        }
        let nsError = error as NSError
        if nsError.domain == NEVPNErrorDomain {
            switch NEVPNError.Code(rawValue: nsError.code) {
            case .configurationStale: return "iOS changed the VPN configuration. Reopen this page and try again."
            case .configurationReadWriteFailed: return "iOS could not read or save the test configuration. Check VPN permission in Settings and try again."
            case .configurationDisabled: return "iOS disabled the test configuration. Try connecting again."
            default: break
            }
        }
        return fallback
    }
}
