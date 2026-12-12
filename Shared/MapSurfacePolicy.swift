import Foundation

/// Visual rules for Liquid Glass map surfaces. Liquid Glass map surfaces keep
/// the map visible through their center and add a restrained hairline edge
/// instead of an opaque theme fill with a bright native rim.
enum MapGlassPolicy {
    static let edgeWidth: Double = 0.5

    /// A dark surface needs slightly more edge separation than a light one.
    static func edgeOpacity(dark: Bool) -> Double {
        dark ? 0.08 : 0.06
    }
}
