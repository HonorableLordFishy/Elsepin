import SwiftUI

/// The first three steps explain the map without issuing device commands.
/// For the remaining steps the user navigates the actual Settings directory.
enum SpotlightStep: Int, Identifiable {
    case search = 1, place, travel, appearance, connection, safety
    var id: Int { rawValue }

    var destination: SettingsDestination? {
        switch self {
        case .appearance: .appearance
        case .connection: .connection
        case .safety: .sessionSafety
        default: nil
        }
    }

    static var offerAfterWelcome: Bool {
        #if ELSEPIN_UI_TESTING
        ProcessInfo.processInfo.arguments.contains("--spotlight-tour")
        #else
        true
        #endif
    }
}

struct TourSearchBounds: PreferenceKey {
    static var defaultValue: Anchor<CGRect>? { nil }
    static func reduce(value: inout Anchor<CGRect>?, nextValue: () -> Anchor<CGRect>?) {
        value = nextValue() ?? value
    }
}

struct SpotlightCard: View {
    var step: SpotlightStep
    var title: String
    var message: String
    var actionTitle: String
    var skip: () -> Void
    var advance: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack {
                Text("Quick tour · \(step.rawValue) of 6").font(.subheadline.weight(.semibold))
                    .foregroundStyle(ElsepinTheme.accent)
                Spacer()
                Button("Skip tour", action: skip)
                    .font(.subheadline.weight(.medium)).frame(minHeight: 44)
                    .accessibilityIdentifier("tour.skip")
            }
            Text(title).font(.title3.bold()).accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("tour.step.\(step.rawValue)")
            Text(message).font(.subheadline).fixedSize(horizontal: false, vertical: true)
            Button(action: advance) {
                Text(actionTitle).frame(maxWidth: .infinity, minHeight: 44)
            }.buttonStyle(ElsepinActionStyle(compact: true))
                .accessibilityIdentifier("tour.next")
                .padding(.top, 7)
        }
        .padding(.horizontal, 18).padding(.top, 4).padding(.bottom, 16)
        .background(ElsepinPalette.surface, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .shadow(color: .black.opacity(0.18), radius: 16, y: 5)
        .frame(maxWidth: 460)
        .padding(.horizontal, 16).padding(.vertical, 10)
    }
}

struct MapSpotlight: View {
    let step: SpotlightStep
    let search: Anchor<CGRect>?
    let skip: () -> Void
    let advance: () -> Void
    @EnvironmentObject private var preferences: SessionPreferences

    private var simple: Bool { preferences.mapInterface.isSimple }

    var body: some View {
        GeometryReader { proxy in
            let rect = search.map { proxy[$0] }
            ZStack {
                Color.black.opacity(0.56).ignoresSafeArea()
                    .overlay {
                        if step == .search, let rect, rect.width > 0 {
                            RoundedRectangle(cornerRadius: 26)
                                .frame(width: rect.width, height: rect.height)
                                .position(x: rect.midX, y: rect.midY).blendMode(.destinationOut)
                        }
                    }.compositingGroup()
                VStack(spacing: 0) {
                    if step == .search {
                        Color.clear.frame(height: min(proxy.size.height * 0.32, max(68, (rect?.maxY ?? 68) + 6)))
                    }
                    if step == .place { Spacer(minLength: 0) }
                    if step == .travel {
                        example
                    }
                    card
                    if step == .place {
                        example
                        Color.clear.frame(height: 82)
                    }
                    if step != .place { Spacer(minLength: 0) }
                }
                .frame(width: proxy.size.width, height: proxy.size.height)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
    }

    private var card: some View {
        let heading: String
        let message: String
        switch step {
        case .search:
            heading = "Find a place"
            message = "Search for an address or tap the map to drop a pin. This tour won’t change your location."
        case .place:
            heading = simple ? "Choose how to get there" : "Plan a route"
            message = simple
                ? "Route here previews the trip. If you need a starting point, the planner opens. Teleport here moves you right away."
                : "Choose Plan route from a search result to set stops and speed. Tap Show route to preview it before starting."
        default:
            heading = "Follow your route"
            message = "A green check means your iPhone accepted the latest simulated location. Tap it for connection details. Tap the turn for directions or ••• for speed and route options. Pause holds your position. Stop requests a clear."
        }
        return SpotlightCard(step: step, title: heading, message: message,
                             actionTitle: step == .travel ? "Open Settings" : "Next",
                             skip: skip, advance: advance)
    }

    /// Sample data stays separate from the map selection and the real route planner.
    private var example: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Example").font(.caption.weight(.medium)).foregroundStyle(.secondary)
            if step == .travel {
                HStack(spacing: 14) {
                    Image(systemName: "arrow.turn.up.left").font(.title2)
                    VStack(alignment: .leading, spacing: 3) {
                        Text("0.3 mi").font(.headline)
                        Text("Left on Riverside Walk").font(.subheadline)
                    }
                    Spacer()
                    Image(systemName: "chevron.right").foregroundStyle(.secondary)
                    Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
                        .accessibilityLabel("Example of an accepted update")
                        .accessibilityIdentifier("tour.updateAccepted")
                }
            } else {
                Text("Grand Central Terminal").font(.headline)
                HStack {
                    if simple {
                        Label("Route here", systemImage: "point.topleft.down.curvedto.point.bottomright.up")
                        Spacer()
                        Label("Teleport here", systemImage: "location.fill")
                    } else {
                        Text("Show pin")
                        Spacer()
                        Text("Plan route").fontWeight(.bold)
                        Spacer()
                        Text("Save pin")
                    }
                }.foregroundStyle(ElsepinTheme.accent).font(.subheadline)
            }
        }
        .padding(18).frame(maxWidth: 424, alignment: .leading)
        .background(ElsepinPalette.surface, in: RoundedRectangle(cornerRadius: 23))
        .padding(.horizontal, 16).padding(.top, 8)
    }
}

struct SettingsSpotlight: View {
    let step: SpotlightStep
    var directory: Bool
    var skip: () -> Void
    var advance: () -> Void
    @EnvironmentObject private var pairing: PairingStore
    @EnvironmentObject private var session: SpoofSession

    var body: some View {
        if let destination = step.destination {
            SpotlightCard(step: step,
                          title: directory ? "Open \(destination.title)" : heading,
                          message: directory ? instruction : detail,
                          actionTitle: directory ? "Open \(destination.title)" : step == .safety ? "Done" : "Next",
                          skip: skip, advance: advance)
        }
    }

    private var instruction: String {
        switch step {
        case .appearance: "Tap Appearance at the top of Settings to find your map view."
        case .connection: "In Device connections, tap Connection to read your iPhone’s status."
        default: "Tap Session safety to set a time limit and choose how often to check in."
        }
    }

    private var heading: String {
        switch step {
        case .appearance: "Switch views anytime"
        case .connection: "Read the last update"
        default: "Set your limits"
        }
    }

    private var detail: String {
        switch step {
        case .appearance: return "Under Map view, choose Simple or Advanced. Your theme and saved layout stay the same."
        case .connection:
            if !pairing.hasPairingFile && !session.hasSession {
                return "Pair your iPhone here when you’re ready. During a session, Last location update shows when iOS last responded."
            }
            return "Last location update shows when iOS last responded. A saved pairing alone doesn’t mean your location is updating."
        default: return "Auto-stop starts off. Check-ins remind you to stop or keep going. If a clear isn’t confirmed, reopen Elsepin and tap Retry clear."
        }
    }
}
