import SwiftUI

struct RouteDirectionsSheet: View {
    let route: PlannedRoute
    let generation: Int
    let didJump: () -> Void
    @EnvironmentObject private var session: SpoofSession
    @Environment(\.interfaceScale) private var scale
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    @AccessibilityFocusState private var focusedStep: Int?
    @State private var reviewingStep: DirectionStepReview?
    @State private var openedAtCurrent = false
    @State private var visibleSteps: [Int] = []

    var body: some View {
        NavigationStack {
            ScrollViewReader { proxy in
                ScrollView {
                    if let journey = session.journey {
                        if let current = journey.instructionIndex(in: route.instructions) {
                            LazyVStack(alignment: .leading, spacing: 0) {
                                ForEach(route.instructions.indices, id: \.self) { index in
                                    VStack(alignment: .leading, spacing: 0) {
                                        stepRow(index, current: current, journey: journey)
                                        if index != route.instructions.indices.last { Divider() }
                                    }.id(index)
                                }
                            }
                            .scrollTargetLayout()
                            .padding(.horizontal)
                            .task {
                                guard !openedAtCurrent else { return }
                                openedAtCurrent = true
                                recordEarlyStepAvailability()
                                proxy.scrollTo(current, anchor: .top)
                                if voiceOver { focusedStep = current }
                            }
                        } else {
                            VStack(alignment: .leading, spacing: 12) {
                                Text(route.destination.name).font(.title3.weight(.semibold))
                                    .accessibilityIdentifier("map.fullRouteInstruction")
                                Text("\(JourneyText.distance(journey.remainingMetres)) remaining")
                                    .monospacedDigit().foregroundStyle(.secondary)
                                    .accessibilityIdentifier("map.fullRouteInstructionDistance")
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(24)
                        }
                    }
                }
                .onScrollTargetVisibilityChange(idType: Int.self, threshold: 0.15) { visibleSteps = $0 }
                .safeAreaInset(edge: .bottom) {
                    if let current = session.journey?.instructionIndex(in: route.instructions),
                       !visibleSteps.isEmpty, !visibleSteps.contains(current) {
                        Button("Back to current", systemImage: "scope") {
                            proxy.scrollTo(current, anchor: .top)
                            if voiceOver { focusedStep = current }
                        }
                        .buttonStyle(ElsepinActionStyle(kind: .secondary, compact: true))
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .background { ElsepinSettingsCanvas() }
                        .accessibilityIdentifier("directions.backToCurrent")
                    }
                }
            }
            .background { ElsepinSettingsCanvas() }
            .tint(ElsepinTheme.accent)
            .modifier(AppearanceNavigationSurface())
            .navigationTitle(route.instructions.isEmpty ? "Route details" : "Directions")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }.accessibilityIdentifier("map.closeRouteInstruction")
                }
            }
            .navigationDestination(item: $reviewingStep) { review in
                ManeuverJumpReview(route: route, generation: generation, review: review, didJump: didJump)
            }
        }
    }

    private func stepRow(_ index: Int, current: Int, journey: JourneyProgress) -> some View {
        let step = route.instructions[index]
        let isCurrent = index == current
        let status = isCurrent ? "Current" : index < current ? "Past" : "Upcoming"
        let identifier = isCurrent ? "map.fullRouteInstruction" : "directions.step.\(index)"
        let previousEnd = index == 0 ? 0 : route.instructions[index - 1].endDistance
        let availability = step.jumpAvailability(on: route.track, source: route.source, previousEnd: previousEnd)
        return VStack(alignment: .leading, spacing: 6 + scale.extraTextSpacing) {
            switch availability {
            case .available:
                Button {
                    reviewingStep = DirectionStepReview(index: index)
                } label: {
                    HStack(spacing: 12) {
                        VStack(alignment: .leading, spacing: 6 + scale.extraTextSpacing) {
                            statusLabel(status)
                            stepTitle(step.text, current: isCurrent).foregroundStyle(ElsepinTheme.accent)
                        }
                        Spacer(minLength: 0)
                        Image(systemName: "chevron.right").font(.footnote.weight(.semibold))
                            .foregroundStyle(ElsepinTheme.accent)
                            .accessibilityHidden(true)
                    }.frame(minHeight: 44, alignment: .leading).contentShape(Rectangle())
                }
                .buttonStyle(ElsepinActionStyle(kind: .row))
                .accessibilityLabel(Text(step.text))
                .accessibilityValue(Text(status))
                .accessibilityHint("Review a jump before this step")
                .accessibilityFocused($focusedStep, equals: index)
                .accessibilityIdentifier(identifier)
            case .unavailable(let reason):
                statusLabel(status)
                stepTitle(step.text, current: isCurrent)
                    .accessibilityValue(Text("\(status). \(reason.title)"))
                    .accessibilityFocused($focusedStep, equals: index)
                    .accessibilityIdentifier(identifier)
                Text(reason.title).font(.footnote).foregroundStyle(.secondary).accessibilityHidden(true)
            }
            if isCurrent {
                let hasDistance = step.usesStepDistance(routeSource: route.source)
                let metres = hasDistance ? max(0, step.endDistance - journey.travelledMetres) : journey.remainingMetres
                Text(hasDistance ? "\(JourneyText.distance(metres)) left in this step" : "\(JourneyText.distance(metres)) remaining")
                    .font(.subheadline).monospacedDigit().foregroundStyle(.secondary)
                    .accessibilityIdentifier("map.fullRouteInstructionDistance")
            }
        }
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func statusLabel(_ status: String) -> some View {
        Text(status).font(.caption.weight(.semibold)).foregroundStyle(.secondary).accessibilityHidden(true)
    }

    private func recordEarlyStepAvailability() {
        guard DeveloperLogStore.shared.enabled else { return }
        for index in route.instructions.indices.prefix(4) {
            let previousEnd = index == 0 ? 0 : route.instructions[index - 1].endDistance
            let availability = route.instructions[index].jumpAvailability(on: route.track, source: route.source,
                                                                          previousEnd: previousEnd)
            DeveloperLogStore.shared.record("directions_anchor_review", ["route": route.id.uuidString,
                "instruction": String(index), "availability": availability.diagnosticCode])
        }
    }

    private func stepTitle(_ title: String, current: Bool) -> some View {
        Text(title).font(current ? .title3.bold() : .body)
            .fixedSize(horizontal: false, vertical: true)
            .multilineTextAlignment(.leading)
    }
}

private struct DirectionStepReview: Hashable {
    let index: Int
}

private struct ManeuverJumpReview: View {
    let route: PlannedRoute
    let generation: Int
    let review: DirectionStepReview
    let didJump: () -> Void
    @EnvironmentObject private var session: SpoofSession
    @EnvironmentObject private var preferences: SessionPreferences
    @EnvironmentObject private var pairing: PairingStore
    @State private var selected: (lead: Int, metres: Double, direction: RouteSeekDirection)?
    @State private var trace: RouteDiagnosticAttempt?
    @State private var rejected = false

    var body: some View {
        let lead = preferences.turnJumpLeadSeconds
        let target = session.maneuverJumpTarget(routeID: route.id, generation: generation,
                                                stepIndex: review.index, leadSeconds: lead)
        let reason = unavailableReason(lead: lead, target: target)
        Form {
            Section {
                Text(route.instructions[review.index].text).font(.headline)
                Stepper(value: $preferences.turnJumpLeadSeconds, in: TurnJumpLead.range) {
                    LabeledContent("Lead time", value: "\(lead) seconds")
                }
                .accessibilityIdentifier("directions.leadTime")
            }.elsepinSettingsRows()
            Section {
                if let selected, selected.lead == lead {
                    Text("\(JourneyText.distance(selected.metres)) from the route start")
                        .monospacedDigit()
                        .accessibilityIdentifier("directions.jumpPosition")
                    Text(selected.direction == .backward ? "Earlier on the route" : "Farther along the route")
                        .font(.subheadline)
                }
                if let reason {
                    Text(reason)
                        .font(.subheadline).foregroundStyle(.secondary)
                        .accessibilityIdentifier("directions.jumpUnavailable")
                }
                if target != nil, reason != nil {
                    Button("Refresh jump point", systemImage: "arrow.clockwise") {
                        refresh(lead: lead)
                    }
                    .buttonStyle(ElsepinActionStyle(kind: .secondary, compact: true))
                    .accessibilityIdentifier("directions.refreshJump")
                }
                Button("Jump \(lead) seconds before this step") {
                    guard reason == nil, let selected, let trace else { return }
                    guard session.jumpBeforeManeuver(routeID: route.id, generation: generation, stepIndex: review.index,
                        leadSeconds: lead, reviewedMetres: selected.metres, direction: selected.direction,
                        pairing: pairing, trace: trace) else { rejected = true; return }
                    didJump()
                }
                .buttonStyle(ElsepinActionStyle())
                .disabled(reason != nil)
                .accessibilityIdentifier("directions.confirmJump")
            }.elsepinSettingsRows()
        }
        .elsepinSettingsScreen()
        .navigationTitle("Jump before step")
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: lead, initial: true) { _, latest in refresh(lead: latest) }
        .onChange(of: session.journey?.travelledMetres) { _, cursor in
            guard !rejected, let cursor, let selected,
                  !selected.direction.allows(target: selected.metres, from: cursor) else { return }
            rejected = true
            trace?.record("review_stale", ["reason": "cursor_reached_or_crossed_target"])
        }
    }

    private func unavailableReason(lead: Int, target: Double?) -> String? {
        guard let target else { return "This point is no longer available." }
        guard pairing.hasPairingFile else { return "Pair this iPhone before jumping." }
        guard session.isSpoofing else { return "Reconnect before jumping." }
        guard session.canEditRouteMovement else { return "Wait for the current route command to finish." }
        guard let selected else { return "You are already at this point. Change the lead time or refresh after moving." }
        guard !rejected, selected.lead == lead, abs(selected.metres - target) < 0.01,
              session.canReviewManeuverJump(to: selected.metres, direction: selected.direction) else {
            return "Your route position or timing changed. Refresh the jump point to review it again."
        }
        return nil
    }

    private func refresh(lead: Int) {
        rejected = false
        selected = nil
        let attempt = RouteDiagnosticAttempt(kind: .maneuver, routeID: route.id)
        trace = attempt
        guard let cursor = session.journey?.travelledMetres,
              let target = session.maneuverJumpTarget(routeID: route.id, generation: generation,
                    stepIndex: review.index, leadSeconds: lead) else {
            attempt.record("review_unavailable", ["step": String(review.index), "reason": "unverified_target"])
            return
        }
        guard let direction = RouteSeekDirection(target: target, reviewedFrom: cursor) else {
            attempt.record("review_unavailable", ["step": String(review.index), "reason": "already_at_target"])
            return
        }
        selected = (lead, target, direction)
        attempt.record("reviewed", ["step": String(review.index), "lead_seconds": String(lead),
                                    "direction": direction == .backward ? "backward" : "forward"])
    }
}
