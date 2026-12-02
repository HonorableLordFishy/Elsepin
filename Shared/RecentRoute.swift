import Foundation

/// History is optional, local-only and bounded independently of the saved library.
struct RecentRoute: Codable, Identifiable, Equatable {
    var trip: SavedTrip
    var visitedAt: Date
    var id: UUID { trip.id }

    private func isRetained(_ retention: RecentHistoryRetention, at now: Date) -> Bool {
        visitedAt.timeIntervalSince1970.isFinite && visitedAt <= now && retention.keeps(visitedAt: visitedAt, now: now)
    }

    /// Only for in-memory entries already admitted by kept(_:retention:enabled:now:).
    /// On foreground refresh, only the clock and the privacy settings can have changed.
    static func pruningValidated(_ values: [Self], retention: RecentHistoryRetention, enabled: Bool, now: Date = Date()) -> [Self] {
        guard enabled else { return [] }
        return values.filter { $0.isRetained(retention, at: now) }
    }

    static func kept(_ values: [Self], retention: RecentHistoryRetention, enabled: Bool, now: Date = Date()) -> [Self] {
        guard enabled else { return [] }
        var ids = Set<UUID>()
        var pointCount = 0
        return Array(values.sorted { $0.visitedAt > $1.visitedAt }.filter {
            guard $0.isRetained(retention, at: now), $0.trip.isValid,
                  ids.insert($0.id).inserted, pointCount + $0.trip.points.count <= 100_000 else { return false }
            pointCount += $0.trip.points.count
            return true
        }.prefix(10))
    }
}
