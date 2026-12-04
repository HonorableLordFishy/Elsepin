import Foundation
import NetworkExtension

final class PacketTunnelProvider: NEPacketTunnelProvider {
    private let lifecycle = DispatchQueue(label: "com.n3mostudio.shift.tunnelcheck.lifecycle")
    private var currentAttempt: UUID?
    private var expiry: DispatchWorkItem?

    override func startTunnel(options: [String: NSObject]?,
                              completionHandler: @escaping (Error?) -> Void) {
        guard let raw = options?["attempt"] as? String, let attempt = UUID(uuidString: raw),
              let configuration = protocolConfiguration as? NETunnelProviderProtocol,
              configuration.providerConfiguration?["purpose"] as? String == SigningCheckReceipt.purpose else {
            completionHandler(NSError(domain: SigningCheckReceipt.purpose, code: 2))
            return
        }
        lifecycle.async {
            guard self.currentAttempt == nil else {
                completionHandler(NSError(domain: SigningCheckReceipt.purpose, code: 3))
                return
            }
            self.currentAttempt = attempt
            // Record entry even if this iOS version rejects a connection without IP routes.
            if let receipt = SigningCheckReceipt.url {
                try? Data(attempt.uuidString.utf8).write(to: receipt, options: .atomic)
            }
            let settings = NEPacketTunnelNetworkSettings(tunnelRemoteAddress: "127.0.0.1")
            // No IPv4, IPv6, DNS or proxy settings. This lifecycle test handles no packets.
            self.setTunnelNetworkSettings(settings) { error in
                self.lifecycle.async {
                    guard self.currentAttempt == attempt else {
                        completionHandler(NSError(domain: NSCocoaErrorDomain, code: NSUserCancelledError))
                        return
                    }
                    if let error {
                        self.currentAttempt = nil
                        completionHandler(error)
                        return
                    }
                    let expiry = DispatchWorkItem { [weak self] in
                        guard let self, self.currentAttempt == attempt else { return }
                        self.cancelTunnelWithError(nil)
                    }
                    self.expiry = expiry
                    self.lifecycle.asyncAfter(deadline: .now() + 60, execute: expiry)
                    completionHandler(nil)
                }
            }
        }
    }

    override func stopTunnel(with reason: NEProviderStopReason, completionHandler: @escaping () -> Void) {
        lifecycle.async {
            self.expiry?.cancel()
            self.expiry = nil
            self.currentAttempt = nil
            completionHandler()
        }
    }
}
