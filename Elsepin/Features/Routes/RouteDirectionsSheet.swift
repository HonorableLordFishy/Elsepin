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
                        Button("Back to current") {
                            proxy.scrollTo(current, anchor: .top)
                            if voiceOver { focusedStep = current }
                        }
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
        let canReview = step.jumpAnchor(on: route.track, source: route.source, previousEnd: previousEnd) != nil
        return VStack(alignment: .leading, spacing: 6 + scale.extraTextSpacing) {
            Text(status).font(.caption.weight(.semibold)).foregroundStyle(.secondary).accessibilityHidden(true)
            if canReview {
                Button {
                    reviewingStep = DirectionStepReview(index: index, fromMetres: journey.travelledMetres)
                } label: {
                    HStack(spacing: 12) {
                        stepTitle(step.text, current: isCurrent)
                        Spacer(minLength: 0)
                        Image(systemName: "chevron.right").font(.footnote.weight(.semibold))
                            .accessibilityHidden(true)
                    }.frame(minHeight: 44, alignment: .leading).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text(step.text))
                .accessibilityValue(Text(status))
                .accessibilityHint("Review a jump before this step")
                .accessibilityFocused($focusedStep, equals: index)
                .accessibilityIdentifier(identifier)
            } else {
                stepTitle(step.text, current: isCurrent)
                    .foregroundStyle(index < current ? Color.secondary : .primary)
                    .accessibilityValue(Text(status))
                    .accessibilityFocused($focusedStep, equals: index)
                    .accessibilityIdentifier(identifier)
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

    private func stepTitle(_ title: String, current: Bool) -> some View {
        Text(title).font(current ? .title3.bold() : .body)
            .fixedSize(horizontal: false, vertical: true)
            .multilineTextAlignment(.leading)
    }
}

private struct DirectionStepReview: Hashable {
    let index: Int
    let fromMetres: Double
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

    var body: some View {
        let lead = preferences.turnJumpLeadSeconds
        let target = session.maneuverJumpTarget(routeID: route.id, generation: generation,
                                                stepIndex: review.index, leadSeconds: lead)
        let canConfirm = selected.map { selection in
            selection.lead == lead && target.map { abs($0 - selection.metres) < 0.01 } == true &&
                session.canReviewManeuverJump(to: selection.metres, direction: selection.direction)
        } ?? false
        Form {
            Section {
                Text(route.instructions[review.index].text).font(.headline)
                Stepper(value: $preferences.turnJumpLeadSeconds, in: TurnJumpLead.range) {
                    LabeledContent("Lead time", value: "\(lead) seconds")
                }
                .accessibilityIdentifier("directions.leadTime")
                if let selected, selected.lead == lead {
                    Text("\(JourneyText.distance(selected.metres)) from the route start")
                        .monospacedDigit()
                        .accessibilityIdentifier("directions.jumpPosition")
                    if selected.direction == .backward { Text("Earlier on the route").font(.subheadline) }
                }
                if !canConfirm {
                    Text("This point is no longer available. Choose another step or lead time.")
                        .font(.subheadline).foregroundStyle(.secondary)
                }
            }.elsepinSettingsRows()
            Section {
                Button("Jump \(lead) seconds before this step") {
                    guard canConfirm, let selected,
                          session.jumpBeforeManeuver(routeID: route.id, generation: generation, stepIndex: review.index,
                            leadSeconds: lead, reviewedMetres: selected.metres, direction: selected.direction,
                            pairing: pairing) else { return }
                    didJump()
                }
                .disabled(!canConfirm || !session.canEditRouteMovement || !session.isSpoofing || !pairing.hasPairingFile)
                .accessibilityIdentifier("directions.confirmJump")
            }.elsepinSettingsRows()
        }
        .elsepinSettingsScreen()
        .navigationTitle("Jump before step")
        .navigationBarTitleDisplayMode(.inline)
        .task(id: lead) {
            selected = nil
            guard let target, let direction = RouteSeekDirection(target: target, reviewedFrom: review.fromMetres) else { return }
            selected = (lead, target, direction)
        }
    }
}
