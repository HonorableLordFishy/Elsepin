import Foundation

/// Validate transient camera samples before building another native map camera.
/// This affects drawing/magnifier presentation, never location commands or speed.
enum MapViewportSafety {
    static func validCamera(latitude: Double, longitude: Double, distance: Double,
                            pitch: Double, heading: Double) -> Bool {
        latitude.isFinite && longitude.isFinite && (-90...90).contains(latitude)
            && (-180...180).contains(longitude) && distance.isFinite && distance > 0
            && pitch.isFinite && (0...90).contains(pitch) && heading.isFinite
    }

    /// Map-local points account for the current heading and zoom. Look one
    /// delivered movement ahead so the camera recenters before a fast marker
    /// reaches the reserved space, including at close zoom.
    static func joystickFollowCenter(marker: CGPoint, previous: CGPoint?, size: CGSize,
                                     toolbarHeight: CGFloat, trayHeight: CGFloat) -> CGPoint? {
        let top = toolbarHeight + 28
        let bottom = size.height - trayHeight - 58
        guard marker.x.isFinite, marker.y.isFinite, size.width.isFinite, size.height.isFinite,
              size.width > 96, top.isFinite, bottom.isFinite, bottom - top > 50 else { return nil }
        let safe = CGRect(x: 44, y: top, width: size.width - 88, height: bottom - top)
        var next = marker
        if let previous, previous.x.isFinite, previous.y.isFinite {
            next.x += marker.x - previous.x
            next.y += marker.y - previous.y
        }
        guard !safe.contains(marker) || !safe.contains(next) else { return nil }
        // Recenter the camera so the *confirmed* marker lands between the
        // overlays. The projected next point is used only to trigger the move.
        return CGPoint(x: marker.x, y: marker.y + size.height / 2 - safe.midY)
    }

}
