import Foundation
import NetworkExtension

final class PacketTunnelProvider: NEPacketTunnelProvider {
    override func startTunnel(options: [String: NSObject]?,
                              completionHandler: @escaping (Error?) -> Void) {
        // The host requests a one-shot execution receipt. End startup before
        // installing any network settings, changing DNS, or handling packets.
        guard let raw = options?["attempt"] as? String,
              let attempt = UUID(uuidString: raw),
              let receipt = SigningCheckReceipt.url else {
            completionHandler(NSError(domain: SigningCheckReceipt.purpose, code: 2))
            return
        }
        do {
            try Data(attempt.uuidString.utf8).write(to: receipt, options: .atomic)
            completionHandler(NSError(domain: SigningCheckReceipt.purpose, code: 1))
        } catch {
            completionHandler(error)
        }
    }

    override func stopTunnel(with reason: NEProviderStopReason, completionHandler: @escaping () -> Void) {
        completionHandler()
    }
}
