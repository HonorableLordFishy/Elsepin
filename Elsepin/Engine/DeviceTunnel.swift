import Foundation
import CryptoKit
import Security
import ElsepinRouteIndexC

enum TunnelConfig {
    /// LocalDevVPN / SideStore-style loopback tunnel endpoint.
    static let defaultIP = "10.7.0.1"
    static let defaultsKey = "locus.targetDeviceIP"

    static var provider: DevelopmentProvider {
        DevelopmentProvider(rawValue: UserDefaults.standard.string(forKey: DevelopmentProvider.selectionKey) ?? "") ?? .localDevVPN
    }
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
        if provider == .wireGuard { return DevelopmentProvider.deviceIP }
        let stored = UserDefaults.standard.string(forKey: defaultsKey)?
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard let stored, !stored.isEmpty else { return defaultIP }
        return stored
    }

    static func setTargetIP(_ value: String) {
        guard provider == .localDevVPN else { return }
        UserDefaults.standard.set(value, forKey: defaultsKey)
    }
}


/// The app never reads the user's WireGuard installation or exports its own
/// server private key. One independent profile per installation, kept outside
/// the settings, library, backup and diagnostic paths.
enum PhoneLink {
    enum Failure: Error { case unavailable, invalid }
    private struct Identity {
        typealias PrivateKey = Curve25519.KeyAgreement.PrivateKey
        let server: PrivateKey
        let client: PrivateKey
    }

    private static func identity(create: Bool) throws -> Identity {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: (Bundle.main.bundleIdentifier ?? "Elsepin") + ".phone-link",
            kSecAttrAccount as String: "local-tunnel-v1",
            kSecAttrSynchronizable as String: false
        ]
        var lookup = query
        lookup[kSecReturnData as String] = true
        var item: CFTypeRef?
        let result = SecItemCopyMatching(lookup as CFDictionary, &item)
        if result == errSecSuccess {
            guard let bytes = item as? Data, bytes.count == 64 else { throw Failure.invalid }
            return try Identity(server: .init(rawRepresentation: bytes.prefix(32)),
                                client: .init(rawRepresentation: bytes.suffix(32)))
        }
        guard create, result == errSecItemNotFound else { throw Failure.unavailable }
        let pair = Identity(server: .init(), client: .init())
        var entry = query
        entry[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        entry[kSecValueData as String] = pair.server.rawRepresentation + pair.client.rawRepresentation
        guard SecItemAdd(entry as CFDictionary, nil) == errSecSuccess else { throw Failure.unavailable }
        return pair
    }

    static var hasIdentity: Bool { (try? identity(create: false)) != nil }

    static func profile() throws -> Data {
        let keys = try identity(create: true)
        let content = DevelopmentProvider.profile(
            clientKey: keys.client.rawRepresentation.base64EncodedString(),
            peerKey: keys.server.publicKey.rawRepresentation.base64EncodedString())
        return Data(content.utf8)
    }

    /// Called on the native engine queue before a new connection, including a
    /// fresh clear after relaunch. Ordinary commands reuse their live connection.
    static func prepare(for address: String) -> Bool {
        guard TunnelConfig.provider == .wireGuard else { return true }
        guard address == DevelopmentProvider.deviceIP,
              LocalDevVPN.hasWireGuardAddress,
              let keys = try? identity(create: false) else { return false }
        return keys.server.rawRepresentation.withUnsafeBytes { server in
            keys.client.publicKey.rawRepresentation.withUnsafeBytes { client in
                ep_phone_link_start(server.bindMemory(to: UInt8.self).baseAddress,
                                    client.bindMemory(to: UInt8.self).baseAddress) == 1
            }
        }
    }

    static func disconnect() {
        DispatchQueue.global(qos: .utility).async {
            if TunnelConfig.provider != .wireGuard { ep_phone_link_stop() }
        }
    }
}
