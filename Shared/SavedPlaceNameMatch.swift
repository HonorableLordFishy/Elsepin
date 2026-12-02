import Foundation

/// The first saved, human-readable name within the existing five-metre radius.
/// This is an ordered scan of the current snapshot, not a persistent result cache.
enum SavedPlaceNameMatch {
    // RoutePoint.distance uses a 6,371,000-metre sphere. Arc distance is at least
    // radius * absolute latitude difference. Six metres is deliberately wider
    // than the exact five-metre cutoff to keep rounding far from the boundary.
    private static let latitudeLimit = 6.0 / 6_371_000 * 180 / Double.pi

    static func first<Place>(near target: RoutePoint, in places: [Place],
                             point: (Place) -> RoutePoint, name: (Place) -> String) -> Place? {
        let targetIsValid = target.isValid
        return places.first { place in
            let candidate = point(place)
            if targetIsValid, candidate.isValid,
               abs(candidate.latitude - target.latitude) > latitudeLimit { return false }
            // Keep the original predicate for nearby and invalid coordinates,
            // and preserve array order rather than choosing the nearest name.
            return candidate.distance(to: target) <= 5 && !PlaceLabel.isCoordinate(name(place))
        }
    }
}
