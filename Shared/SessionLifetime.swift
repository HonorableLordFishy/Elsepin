import Foundation

/// Process-local command gate plus the existing durable unknown-location marker.
/// Termination is not evidence of a clear. UIKit may never deliver its callback.
final class SessionLifetime: @unchecked Sendable {
    private struct Evidence: Equatable {
        var unfinished: Bool
        var stopPending: Bool
    }

    static let shared = SessionLifetime(defaults: .standard,
        markerURL: FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first?
            .appendingPathComponent("SessionState/location-may-remain"))
    private let defaults: UserDefaults
    private static let stopKey = "elsepin.explicitStopPending"
    private static let unfinishedKey = "locus.unfinishedSession"
    private let lock = NSLock()
    private var terminating = false
    private var writeToken: UUID?
    private var clearToken: UUID?
    private var firstWriteDeadline: TimeInterval?
    private var evidence: Evidence
    private let markerURL: URL?
    private var markerPersisted = false

    init(defaults: UserDefaults, markerURL: URL? = nil) {
        self.defaults = defaults
        self.markerURL = markerURL
        evidence = Evidence(unfinished: defaults.bool(forKey: Self.unfinishedKey),
                            stopPending: defaults.bool(forKey: Self.stopKey))
        markerPersisted = markerURL.map { FileManager.default.fileExists(atPath: $0.path) } ?? false
    }

    var previousLocationMayRemain: Bool {
        lock.lock(); defer { lock.unlock() }
        return markerPersisted || evidence.unfinished
    }
    /// UserDefaults persists asynchronously. Before the native write, also
    /// acknowledge a tiny file on disk so an abrupt process exit cannot forget
    /// an attempted write. Only the first write in a session performs disk I/O.
    @discardableResult func locationMayRemain() -> Bool {
        let (savedMarker, needsPublication) = lock.withLock {
            let changed = !evidence.unfinished
            evidence.unfinished = true
            return (persistMarkerIfNeeded(), changed || markerURL == nil)
        }
        if needsPublication { publishEvidence() }
        return savedMarker
    }

    // Only called with the command gate held, so a concurrent clear cannot
    // remove or replace the marker while it is being synchronized.
    private func persistMarkerIfNeeded() -> Bool {
        guard let markerURL, !markerPersisted else { return true }
        do {
            try FileManager.default.createDirectory(at: markerURL.deletingLastPathComponent(), withIntermediateDirectories: true)
            try Data([1]).write(to: markerURL, options: .atomic)
            let file = try FileHandle(forWritingTo: markerURL)
            defer { try? file.close() }
            try file.synchronize()
            markerPersisted = true
            return true
        } catch { return false }
    }
    // Call only after an accepted clear, or proof no location was ever sent.
    func locationCleared() {
        let cleared = lock.withLock {
            if let markerURL, FileManager.default.fileExists(atPath: markerURL.path) {
                do { try FileManager.default.removeItem(at: markerURL) }
                catch { return false } // A cleanup failure preserves uncertainty on relaunch.
            }
            markerPersisted = false
            evidence = Evidence(unfinished: false, stopPending: false)
            return true
        }
        if cleared { publishEvidence() }
    }

    var stopPending: Bool {
        lock.lock(); defer { lock.unlock() }
        return evidence.stopPending
    }

    func beginWrites(deadline: TimeInterval? = nil) -> UUID {
        let token = lock.withLock {
            let token = UUID()
            clearToken = nil
            firstWriteDeadline = deadline
            writeToken = token
            evidence.stopPending = false
            return token
        }
        publishEvidence()
        return token
    }

    func acceptsWrite(_ token: UUID) -> Bool {
        lock.lock(); defer { lock.unlock() }
        return !terminating && writeToken == token && (firstWriteDeadline.map { ProcessInfo.processInfo.systemUptime < $0 } ?? true)
    }

    // Called on the serialized writer immediately before the native set.
    func admitWrite(_ token: UUID) -> Bool {
        lock.lock(); defer { lock.unlock() }
        guard !terminating, writeToken == token,
              firstWriteDeadline.map({ ProcessInfo.processInfo.systemUptime < $0 }) ?? true else { return false }
        firstWriteDeadline = nil
        return true
    }

    func revokeWrites(_ token: UUID) {
        lock.lock(); defer { lock.unlock() }
        if writeToken == token { writeToken = nil }
    }

    func acceptsClear(_ token: UUID) -> Bool {
        lock.lock(); defer { lock.unlock() }
        return !terminating && clearToken == token
    }

    @discardableResult func requestStop() -> UUID {
        let token = lock.withLock {
            writeToken = nil
            let token = UUID()
            clearToken = token
            evidence.stopPending = true
            return token
        }
        publishEvidence()
        defaults.synchronize()
        return token
    }

    private func publishEvidence() {
        // UserDefaults can synchronously notify SwiftUI while the caller is on
        // the route worker. An observer may need to read the command gate.
        // Recheck the state after publication to converge if an older writer
        // finished after a newer Stop, clear, or session start.
        while true {
            let snapshot = lock.withLock { evidence }
            if defaults.bool(forKey: Self.unfinishedKey) != snapshot.unfinished {
                defaults.set(snapshot.unfinished, forKey: Self.unfinishedKey)
            }
            if defaults.bool(forKey: Self.stopKey) != snapshot.stopPending {
                if snapshot.stopPending {
                    defaults.set(true, forKey: Self.stopKey)
                } else {
                    defaults.removeObject(forKey: Self.stopKey)
                }
            }
            if lock.withLock({ evidence == snapshot }) { return }
        }
    }

    func revokeClear(_ token: UUID) {
        lock.lock(); defer { lock.unlock() }
        if clearToken == token { clearToken = nil }
    }

    var acceptsCommands: Bool {
        lock.lock(); defer { lock.unlock() }
        return !terminating
    }

    /// Closes queued/new commands without blocking a vendor call already in flight.
    /// Closing the process preserves the user’s last location intent.
    func beginTermination() -> Bool {
        lock.lock(); defer { lock.unlock() }
        guard !terminating else { return false }
        terminating = true
        return true
    }
}

/// Workspace-specific evidence. A restored coordinate never grants a live status.
struct LastAcceptedLocation: Codable {
    var point: RoutePoint
    var acceptedAt: Date

    static let key = "elsepin.lastAcceptedLocation"

    static func load(from defaults: UserDefaults) -> Self? {
        guard let data = defaults.data(forKey: key),
              let value = try? JSONDecoder().decode(Self.self, from: data),
              value.point.isValid else { return nil }
        return value
    }

    func save(in defaults: UserDefaults) {
        guard point.isValid, let data = try? JSONEncoder().encode(self) else { return }
        defaults.set(data, forKey: Self.key)
    }
}
