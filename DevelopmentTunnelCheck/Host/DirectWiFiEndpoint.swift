import Darwin
import Foundation

enum DirectWiFiEndpoint {
    static let interfaceKey = "elsepin.development.directWiFiInterface"

    /// The interface name comes from the satisfied Wi-Fi NWPath. Resolve only
    /// an IPv4 address the OS currently assigns to that local interface.
    static func address(on name: String) -> String? {
        #if ELSEPIN_UI_TESTING
        if ValidationFixture.directWiFiTest && name == "fixture-wifi" { return "192.0.2.40" }
        #endif
        guard !name.isEmpty else { return nil }
        var first: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&first) == 0, let first else { return nil }
        defer { freeifaddrs(first) }
        var entry: UnsafeMutablePointer<ifaddrs>? = first
        while let current = entry {
            let item = current.pointee
            entry = item.ifa_next
            guard String(cString: item.ifa_name) == name,
                  item.ifa_flags & UInt32(IFF_UP) != 0, item.ifa_flags & UInt32(IFF_LOOPBACK) == 0,
                  let addr = item.ifa_addr, addr.pointee.sa_family == UInt8(AF_INET) else { continue }
            var host = [CChar](repeating: 0, count: Int(NI_MAXHOST))
            if getnameinfo(addr, socklen_t(addr.pointee.sa_len), &host, socklen_t(host.count),
                           nil, 0, NI_NUMERICHOST) == 0 {
                return String(cString: host)
            }
        }
        return nil
    }
}
