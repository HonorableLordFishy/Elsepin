import MapKit
import SwiftUI

/// Camera samples are deliberately not observable. Map motion must not invalidate
/// the whole screen every frame; views publish only a changed set of saved pins.
@MainActor final class SavedPinMapViewport {
    private(set) var rect: MKMapRect?
    private(set) var widthMeters: Double?
    private var cadence = SavedPinRefreshCadence()
    private var projection: FlatMapViewportProjection?

    func localPoint(for coordinate: CLLocationCoordinate2D, size: CGSize) -> CGPoint? {
        guard let projection, projection.size == size else { return nil }
        let point = MKMapPoint(coordinate)
        return projection.screenPoint(for: CGPoint(x: point.x, y: point.y))
    }

    func update(rect: MKMapRect, size: CGSize, heading: Double = 0, latitude: Double = 0, pitch: Double = 0, project: (CGPoint) -> CLLocationCoordinate2D?) {
        self.rect = rect
        projection = nil
        guard size.width.isFinite, size.height.isFinite, size.width > 0, size.height > 0 else { return }
        // A short sample avoids shortest-path wrapping at the date line and
        // world zoom levels. Pitch is disabled on both of these map surfaces.
        let halfSample = min(16, size.width / 4)
        let center = CGPoint(x: size.width / 2, y: size.height / 2)
        guard let left = project(CGPoint(x: center.x - halfSample, y: center.y)),
              let right = project(CGPoint(x: center.x + halfSample, y: center.y)),
              CLLocationCoordinate2DIsValid(left), CLLocationCoordinate2DIsValid(right) else {
            // Older MapKit versions can temporarily decline proxy conversion
            // while replacing their camera graph. The map is flat, so undo
            // the rotated bounding box using the actual viewport aspect ratio.
            let angle = heading * .pi / 180
            let expansion = abs(cos(angle)) + size.height / size.width * abs(sin(angle))
            let fallback = rect.width / expansion * MKMetersPerMapPointAtLatitude(latitude)
            widthMeters = fallback.isFinite && fallback > 0 ? fallback : nil
            return
        }
        let distance = CLLocation(latitude: left.latitude, longitude: left.longitude)
            .distance(from: CLLocation(latitude: right.latitude, longitude: right.longitude))
        widthMeters = SavedPinVisibility.mapWidthMeters(sampleMeters: distance,
            samplePoints: halfSample * 2, viewportPoints: size.width)
        if abs(pitch) < 0.001, abs(latitude) < 80, let widthMeters, widthMeters < 100_000 {
            let a = MKMapPoint(left), b = MKMapPoint(right)
            projection = FlatMapViewportProjection(left: CGPoint(x: a.x, y: a.y),
                right: CGPoint(x: b.x, y: b.y), sampleWidth: 2 * halfSample,
                size: size, worldWidth: MKMapRect.world.size.width)
        }
    }

    func isVisible(maximumMiles: Double) -> Bool {
        SavedPinVisibility.isVisible(mapWidthMeters: widthMeters, maximumMiles: maximumMiles)
    }

    func shouldRefresh(maximumMiles: Double, enabled: Bool = true, force: Bool = false) -> Bool {
        cadence.shouldRefresh(visible: enabled && isVisible(maximumMiles: maximumMiles),
            now: ProcessInfo.processInfo.systemUptime, force: force)
    }

    func contains(_ coordinate: CLLocationCoordinate2D) -> Bool {
        rect?.contains(MKMapPoint(coordinate)) ?? false
    }
}

/// Only the small legend observes rounded changes in the projected segment.
@MainActor final class MapLegendModel: ObservableObject {
    @Published private(set) var segment: MapDistanceLegend?

    func update(widthMeters: Double?, viewportPoints: CGFloat, unit: SpeedUnit) {
        let next = MapDistanceLegend.measure(widthMeters: widthMeters, viewportPoints: viewportPoints,
                                            metric: unit == .kilometersPerHour)
        // Panning at a fixed zoom produces tiny changes in projected ground
        // distance. Keep the glass scale still until its bar visibly changes.
        if let segment, let next, segment.unit == next.unit, segment.value == next.value,
           abs(segment.points - next.points) < 0.25 { return }
        if segment != next { segment = next }
    }
}

struct MapGroundScale: View {
    @ObservedObject var model: MapLegendModel

    var body: some View {
        if let segment = model.segment { MapScaleLabel(segment: segment) }
    }
}

struct MapScaleLabel: View {
    let segment: MapDistanceLegend

    var body: some View {
        let label = "\(segment.value.formatted(.number.precision(.fractionLength(0...3)))) \(segment.unit)"
        VStack(alignment: .leading, spacing: 2) {
            Text(label).font(.caption2.weight(.semibold)).monospacedDigit()
            HStack(spacing: 0) {
                Rectangle().fill(.primary)
                Rectangle().fill(.background)
            }
            .frame(width: segment.points, height: 3)
            .overlay(Rectangle().strokeBorder(.primary, lineWidth: 0.75))
        }
        .frame(width: MapDistanceLegend.maximumBarPoints, alignment: .leading)
        .padding(.horizontal, 6).padding(.vertical, 3)
        .elsepinGlass(.mapControl, allowInLowPower: false, in: RoundedRectangle(cornerRadius: 7))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Map scale")
        .accessibilityValue(label)
        .accessibilityIdentifier("map.distanceLegend")
    }
}
