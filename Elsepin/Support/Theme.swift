import SwiftUI

enum ElsepinTheme {
    static let accent = ElsepinPalette.accent
    static let onAccent = ElsepinPalette.onAccent
    static let accentSecondary = ElsepinPalette.secondary
    static let danger = ElsepinPalette.danger
    static let panelStroke = Color.primary.opacity(0.12)
    static let statusGood = ElsepinPalette.good
    static let statusWarn = ElsepinPalette.warning
    static let statusBad = ElsepinPalette.danger
}

enum ElsepinGlassStyle {
    case regular
    case clear
    case interactive
    case mapLabel
}

enum SurfaceMaterialPolicy {
    static func usesGlass(selected: Bool, reduceTransparency: Bool, increasedContrast: Bool,
                          lowPower: Bool = false, allowInLowPower: Bool = true) -> Bool {
        selected && !reduceTransparency && !increasedContrast && (!lowPower || allowInLowPower)
    }
}

/// Liquid Glass on iOS 26+; material fallback earlier.
struct ElsepinGlassModifier<S: Shape>: ViewModifier {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.colorScheme) private var colorScheme
    @EnvironmentObject private var session: SpoofSession
    @EnvironmentObject private var preferences: SessionPreferences
    var style: ElsepinGlassStyle
    var shape: S
    var tint: Color?
    var allowInLowPower = true

    func body(content: Content) -> some View {
        if reduceTransparency || contrast == .increased {
            let outline = ElsepinPalette.color(.muted, style: preferences.visualStyle)
            content
                .background(shape.fill(ElsepinPalette.color(.surface, style: preferences.visualStyle)))
                .overlay {
                    shape.stroke(outline.opacity(contrast == .increased ? 0.85 : 0.42), lineWidth: 1)
                        .allowsHitTesting(false)
                }
                .contentShape(shape)
        } else if !preferences.glassPanel || (session.lowPower && !allowInLowPower) {
            content
                .background(.regularMaterial, in: shape)
                .overlay { shape.stroke(ElsepinTheme.panelStroke, lineWidth: 1).allowsHitTesting(false) }
                .contentShape(shape)
        } else if #available(iOS 26.0, *) {
            content
                .background {
                    if style == .mapLabel {
                        // Keep map labels legible over imagery in either appearance.
                        shape.fill(ElsepinPalette.color(.surface, style: preferences.visualStyle)
                            .opacity(colorScheme == .dark ? 0.25 : 0.22))
                            .allowsHitTesting(false)
                    }
                }
                .glassEffect(glass, in: shape)
                // Glass draws outside the layout bounds; expand hit-testing to match.
                .contentShape(shape)
        } else {
            content
                .background {
                    shape.fill(.ultraThinMaterial)
                    if let tint {
                        shape.fill(tint.opacity(0.55))
                    }
                }
                .overlay(shape.stroke(ElsepinTheme.panelStroke, lineWidth: 1))
                .contentShape(shape)
        }
    }

    @available(iOS 26.0, *)
    private var glass: Glass {
        var g: Glass = .clear
        if style == .interactive || style == .mapLabel { g = g.interactive() }
        if let tint { g = g.tint(tint) }
        return g
    }
}

extension View {
    func elsepinGlass<S: Shape>(
        _ style: ElsepinGlassStyle = .regular,
        tint: Color? = nil,
        allowInLowPower: Bool = true,
        in shape: S
    ) -> some View {
        modifier(ElsepinGlassModifier(style: style, shape: shape, tint: tint, allowInLowPower: allowInLowPower))
    }

    func elsepinGlass(_ style: ElsepinGlassStyle = .regular, tint: Color? = nil) -> some View {
        elsepinGlass(style, tint: tint, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }
}
