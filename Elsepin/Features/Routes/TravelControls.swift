import SwiftUI

struct RouteModeMenu: View {
    @EnvironmentObject private var session: SpoofSession

    var body: some View {
        Menu {
            ForEach(TravelMode.allCases) { mode in
                Button {
                    guard mode != session.travelMode else { return }
                    session.changeTravelMode(mode, keepCurrentPath: true)
                } label: {
                    Label(mode.title, systemImage: mode == session.travelMode ? "checkmark" : mode.icon)
                }
            }
            if session.routeSectionSettingsEnabled {
                Divider()
                Button("Use \(session.travelMode.title.lowercased()) for the rest") {
                    session.changeTravelMode(session.travelMode, keepCurrentPath: true)
                }
            }
        } label: {
            HStack(spacing: 6) {
                Image(systemName: session.travelMode.icon)
                Text(session.travelMode.title)
                Image(systemName: "chevron.down").font(.caption2)
            }
            .font(.subheadline.weight(.semibold))
            .frame(minHeight: 44).contentShape(Rectangle())
        }
        .disabled(!session.canEditRouteMovement || (session.journey != nil && !session.isSpoofing))
        .accessibilityLabel("Change travel mode")
        .accessibilityValue(session.travelMode.title)
    }
}

struct MovementSpeedControl: View {
    @EnvironmentObject private var session: SpoofSession
    @EnvironmentObject private var preferences: SessionPreferences
    private var mode: TravelMode { session.travelMode }
    private var value: Binding<Double> {
        Binding(get: { preferences.speedUnit.value(fromMPH: session.speedMPH(for: mode)) },
                set: { session.setSpeedMPH(preferences.speedUnit.mph(from: $0), for: mode) })
    }
    var body: some View {
        let usualSpeed = preferences.speedUnit.formatted(mph: session.usualSpeedMPH(for: mode))
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Label("Target speed", systemImage: "speedometer")
                Spacer()
                Text(preferences.speedUnit.formatted(mph: session.speedMPH(for: mode))).monospacedDigit().bold()
                    .accessibilityIdentifier("movement.targetSpeed")
            }
            .font(.subheadline)
            HStack(spacing: 8) {
                Button { value.wrappedValue -= 1 } label: {
                    Image(systemName: "minus.circle").frame(width: 44, height: 44).contentShape(Rectangle())
                }
                .accessibilityLabel("Decrease speed")
                SpeedSlider(mph: Binding(get: { session.speedMPH(for: mode) }, set: { session.setSpeedMPH($0, for: mode) }), mode: mode)
                Button { value.wrappedValue += 1 } label: {
                    Image(systemName: "plus.circle").frame(width: 44, height: 44).contentShape(Rectangle())
                }
                .accessibilityLabel("Increase speed")
            }
            .buttonStyle(.borderless)
            Button {
                session.resetToUsualSpeed(for: mode)
            } label: {
                Label("Reset speed · \(usualSpeed)", systemImage: "arrow.counterclockwise")
                    .frame(maxWidth: .infinity, minHeight: 48, alignment: .leading).contentShape(Rectangle())
            }
            .buttonStyle(ElsepinActionStyle(kind: .secondary, immediatePress: true, compact: true))
            .disabled(!session.canEditRouteMovement)
            .accessibilityLabel("Reset speed")
            .accessibilityValue(usualSpeed)
            .accessibilityIdentifier("movement.resetSpeed")
            if session.journey != nil {
                Toggle("Smooth route movement", isOn: Binding(get: { session.currentSmoothMovement },
                    set: { session.setCurrentRouteSmoothing($0) }))
                    .font(.subheadline)
                    .disabled(!session.canEditRouteMovement)
                Text("This route only.").font(.caption).foregroundStyle(.secondary)
            }
            if session.routeSectionSettingsEnabled {
                Text("Speed applies to this section. Mode applies to the rest of the route.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            if session.journey != nil {
                Text("Recent sent speed: \(preferences.speedUnit.formatted(mph: SpeedConversion.mph(metresPerSecond: session.currentRouteSpeed)))")
                    .font(.caption).foregroundStyle(.secondary)
            } else if session.joystickActive {
                Text("Push farther for more speed, up to your target. Release to stop moving.")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
        .tint(ElsepinTheme.accent)
    }
}

struct MovementControlsSheet: View {
    @EnvironmentObject private var session: SpoofSession
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        NavigationStack {
            Form {
                Section { RouteModeMenu(); MovementSpeedControl() }.elsepinSettingsRows()
                if session.routeRerouting {
                    Section {
                        ProgressView("Finding your new route…")
                        Button("Cancel route change") { session.cancelReroute() }
                    }.elsepinSettingsRows()
                }
            }
            .elsepinScreen().loggedNavigationTitle("Mode & speed")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
        .presentationDetents([.medium, .large])
    }
}
