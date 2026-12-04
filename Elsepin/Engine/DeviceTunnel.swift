import Foundation

enum TunnelConfig {
    /// LocalDevVPN / SideStore-style loopback tunnel endpoint.
    static let defaultIP = "10.7.0.1"
    static let defaultsKey = "locus.targetDeviceIP"

    static var targetIP: String {
        #if ELSEPIN_TUNNEL_SIGNING_CHECK
        if let selected = UserDefaults.standard.string(forKey: DirectWiFiEndpoint.interfaceKey) {
            // Never substitute a previously assigned address or another transport.
            return DirectWiFiEndpoint.address(on: selected) ?? ""
        }
        #endif
        return externalIP
    }

    static var externalIP: String {
        let stored = UserDefaults.standard.string(forKey: defaultsKey)?
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard let stored, !stored.isEmpty else { return defaultIP }
        return stored
    }

    static func setTargetIP(_ value: String) {
        UserDefaults.standard.set(value, forKey: defaultsKey)
    }
}
