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
    @State private var reviewingStep: Int?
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
                        .background { ShiftSettingsCanvas() }
                        .accessibilityIdentifier("directions.backToCurrent")
                    }
                }
            }
            .background { ShiftSettingsCanvas() }
            .tint(LocusTheme.accent)
            .modifier(AppearanceNavigationSurface())
            .navigationTitle(route.instructions.isEmpty ? "Route details" : "Directions")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }.accessibilityIdentifier("map.closeRouteInstruction")
                }
            }
            .navigationDestination(item: $reviewingStep) { index in
                ManeuverJumpReview(route: route, generation: generation, stepIndex: index, didJump: didJump)
            }
        }
    }

    private func stepRow(_ index: Int, current: Int, journey: JourneyProgress) -> some View {
        let step = route.instructions[index]
        let isCurrent = index == current
        let status = isCurrent ? "Current" : index < current ? "Past" : "Upcoming"
        let previousEnd = index == 0 ? 0 : route.instructions[index - 1].endDistance
        return VStack(alignment: .leading, spacing: 6 + scale.extraTextSpacing) {
            Text(status).font(.caption.weight(.semibold)).foregroundStyle(.secondary).accessibilityHidden(true)
            Text(step.text)
                .font(isCurrent ? .title3.bold() : .body)
                .foregroundStyle(index < current ? Color.secondary : .primary)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityValue(Text(status))
                .accessibilityFocused($focusedStep, equals: index)
                .accessibilityIdentifier(isCurrent ? "map.fullRouteInstruction" : "directions.step.\(index)")
            if isCurrent {
                let hasDistance = step.usesStepDistance(routeSource: route.source)
                let metres = hasDistance ? max(0, step.endDistance - journey.travelledMetres) : journey.remainingMetres
                Text(hasDistance ? "\(JourneyText.distance(metres)) left in this step" : "\(JourneyText.distance(metres)) remaining")
                    .font(.subheadline).monospacedDigit().foregroundStyle(.secondary)
                    .accessibilityIdentifier("map.fullRouteInstructionDistance")
            }
            if index >= current,
               let anchor = step.jumpAnchor(on: route.track, source: route.source, previousEnd: previousEnd),
               anchor.metres > journey.travelledMetres {
                Button {
                    reviewingStep = index
                } label: {
                    Label("Jump before this step", systemImage: "arrow.up.forward")
                        .font(.subheadline).frame(minHeight: 44)
                }
                .accessibilityHint(Text(step.text))
                .accessibilityIdentifier("directions.review.\(index)")
            }
        }
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct ManeuverJumpReview: View {
    let route: PlannedRoute
    let generation: Int
    let stepIndex: Int
    let didJump: () -> Void
    @EnvironmentObject private var session: SpoofSession
    @EnvironmentObject private var preferences: SessionPreferences
    @EnvironmentObject private var pairing: PairingStore

    var body: some View {
        let lead = preferences.turnJumpLeadSeconds
        let target = session.maneuverJumpTarget(routeID: route.id, generation: generation, stepIndex: stepIndex, leadSeconds: lead)
        Form {
            Section {
                Text(route.instructions[stepIndex].text).font(.headline)
                Stepper(value: $preferences.turnJumpLeadSeconds, in: TurnJumpLead.range) {
                    LabeledContent("Lead time", value: "\(lead) seconds")
                }
                .accessibilityIdentifier("directions.leadTime")
                if let target {
                    Text("\(JourneyText.distance(target)) from the route start")
                        .monospacedDigit()
                        .accessibilityIdentifier("directions.jumpPosition")
                } else {
                    Text("The jump point must be ahead of your current position.")
                        .font(.subheadline).foregroundStyle(.secondary)
                }
            } footer: {
                Text("Lead time estimates travel in motion. Speed changes and stop waits can affect when you reach the step.")
            }.shiftSettingsRows()
            Section {
                Button("Jump here") {
                    guard let target, session.jumpBeforeManeuver(routeID: route.id, generation: generation,
                        stepIndex: stepIndex, leadSeconds: lead, reviewedMetres: target, pairing: pairing) else { return }
                    didJump()
                }
                .disabled(target == nil || !session.canEditRouteMovement || !session.isSpoofing || !pairing.hasPairingFile)
                .accessibilityIdentifier("directions.confirmJump")
            }.shiftSettingsRows()
        }
        .shiftSettingsScreen()
        .navigationTitle("Jump before step")
        .navigationBarTitleDisplayMode(.inline)
    }
}
