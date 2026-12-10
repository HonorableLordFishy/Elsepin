import SwiftUI

enum WelcomeGoal: String, CaseIterable {
    case places, routes, explore

    var title: String {
        switch self {
        case .places: "Save my places"
        case .routes: "Plan a route"
        case .explore: "Explore the map"
        }
    }

    var feature: String {
        switch self {
        case .places: "Organizing places"
        case .routes: "Route planning"
        case .explore: "Map and pin tools"
        }
    }

    var comparisonPriority: WelcomeComparisonPriority { self == .routes ? .routes : .places }
}

private enum WelcomePreference: String {
    case features, price
}

private enum WelcomeSlide {
    case intro, ready, goal, priority, comparison
}

struct FirstRunView: View {
    // Answers belong to this visit. The caller only receives the destination on completion.
    let onExplore: (WelcomeGoal?) -> Void
    @State private var slide = WelcomeSlide.intro
    @State private var goal: WelcomeGoal?
    @State private var preference: WelcomePreference?
    @Environment(\.elsepinVisualStyle) private var style
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize
    @AccessibilityFocusState private var titleFocus: Bool
    @ScaledMetric(relativeTo: .largeTitle) private var headingSize: CGFloat = 38

    private var accent: Color { ElsepinPalette.color(.accent, style: style) }
    private var secondaryInk: Color {
        slide == .ready ? .white.opacity(0.77) : ElsepinPalette.color(.muted, style: style)
    }
    private var navigationInk: Color { ElsepinPalette.color(.text, style: style) }
    private var navigationBackground: Color { ElsepinPalette.color(.canvas, style: style) }

    private var pageColor: Color {
        slide == .ready ? Color(red: 0.014, green: 0.016, blue: 0.16) : ElsepinPalette.color(.canvas, style: style)
    }

    var body: some View {
        VStack(spacing: 0) {
            navigation
                .foregroundStyle(navigationInk)
                .background { navigationBackground.ignoresSafeArea(edges: .top) }
            GeometryReader { proxy in
                ScrollView {
                    page
                        .padding(.horizontal, slide == .comparison ? 16 : 26)
                        .frame(maxWidth: 580)
                        .frame(maxWidth: .infinity, minHeight: proxy.size.height, alignment: slide == .comparison ? .top : .center)
                }
                .id(slide)
                .scrollIndicators(.hidden)
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) { footer }
        .background { pageColor.ignoresSafeArea() }
        .tint(accent)
        .foregroundStyle(slide == .ready ? .white : ElsepinPalette.color(.text, style: style))
        .sensoryFeedback(.selection, trigger: goal)
        .sensoryFeedback(.selection, trigger: preference)
    }

    private var navigation: some View {
        HStack(spacing: 8) {
            if slide == .intro {
                Text("Elsepin").font(.headline)
            } else {
                Button { back() } label: {
                    Image(systemName: "chevron.backward").font(.body.weight(.semibold))
                        .frame(width: 44, height: 44).contentShape(Circle())
                }
                .buttonStyle(.plain).accessibilityLabel("Back")
                .accessibilityIdentifier("welcome.back")
            }
            Spacer(minLength: 4)
            if slide == .goal || slide == .priority {
                let number = slide == .goal ? 1 : 2
                HStack(spacing: 6) {
                    ForEach(1...2, id: \.self) { step in
                        Capsule()
                            .fill(step <= number ? accent : secondaryInk.opacity(0.22))
                            .frame(width: 18, height: 3)
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Question \(number) of 2")
                Spacer(minLength: 4)
            }
            if slide != .comparison {
                Button { onExplore(nil) } label: { Text("Skip").frame(minWidth: 44, minHeight: 44).contentShape(Rectangle()) }
                    .font(.subheadline.weight(.medium)).foregroundStyle(ElsepinPalette.color(.muted, style: style))
                    .buttonStyle(.plain)
                    .accessibilityHint("Opens the map")
                    .accessibilityIdentifier("welcome.explore")
            }
        }
        .padding(.horizontal, slide == .intro ? 26 : 16)
        .frame(maxWidth: 580).frame(maxWidth: .infinity)
        .padding(.top, 8)
    }

    @ViewBuilder private var page: some View {
        switch slide {
        case .intro:
            VStack(spacing: 24) {
                WelcomeFoldedMap()
                    .aspectRatio(1.55, contentMode: .fit)
                    .frame(maxWidth: typeSize.isAccessibilitySize ? 210 : 350)
                    .accessibilityHidden(true)
                heading("Save places.\nPlan routes.", id: "welcome.intro.title")
            }
            .multilineTextAlignment(.center)
            .padding(.vertical, 24)
        case .ready:
            VStack(spacing: 20) {
                readyArtwork
                VStack(spacing: 8) {
                    heading("Ready to start?", id: "welcome.ready.title")
                    Text("Free. No account needed.")
                        .font(.body).foregroundStyle(secondaryInk)
                }
            }
            .multilineTextAlignment(.center)
            .padding(.vertical, 24)
        case .goal:
            question("Where do you want to start?", id: "welcome.goal.title") {
                ForEach(WelcomeGoal.allCases, id: \.self) { option in
                    answer(option.title, selected: goal == option,
                           id: "welcome.goal." + option.rawValue) { goal = option }
                    if option != WelcomeGoal.allCases.last { Divider() }
                }
            }
        case .priority:
            question("What matters most?", id: "welcome.priority.title") {
                answer(goal?.feature ?? "Map and pin tools",
                       selected: preference == .features, id: "welcome.priority.features") { preference = .features }
                Divider()
                answer("Cost and subscriptions",
                       selected: preference == .price, id: "welcome.priority.price") { preference = .price }
            }
        case .comparison:
            WelcomeComparisonView(priority: preference == .price ? .pricing : goal?.comparisonPriority ?? .pricing)
                .padding(.top, 12).padding(.bottom, 22)
        }
    }

    private var readyArtwork: some View {
        // Reserve a measurable hero slot even inside a vertically unbounded ScrollView.
        let side: CGFloat = typeSize.isAccessibilitySize ? 128 : 212
        return Color.clear
            .frame(height: side)
            .overlay {
                if let artwork = UIImage(named: "WelcomePrism") {
                    Image(uiImage: artwork)
                        .resizable().interpolation(.high).scaledToFit()
                } else {
                    ElsepinMark(design: .prismJumpgate)
                        .fill(LinearGradient(colors: [.cyan, .white, .pink],
                                             startPoint: .topLeading, endPoint: .bottomTrailing))
                        .padding(22)
                }
            }
            .frame(maxWidth: side)
            .accessibilityHidden(true)
    }

    private func question<Answers: View>(_ title: String, id: String,
                                        @ViewBuilder answers: () -> Answers) -> some View {
        VStack(alignment: .leading, spacing: 32) {
            heading(title, id: id)
            VStack(spacing: 0, content: answers)
        }
        .padding(.vertical, 24)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func heading(_ title: String, id: String) -> some View {
        Text(title)
            .font(.system(size: headingSize, weight: .bold))
            .tracking(-0.9).lineSpacing(0)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.isHeader)
            .accessibilityIdentifier(id)
            .accessibilityFocused($titleFocus)
    }

    private func answer(_ title: String, selected: Bool,
                        id: String, select: @escaping () -> Void) -> some View {
        Button(action: select) {
            HStack(spacing: 14) {
                Text(title).font(.body.weight(.medium))
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 2)
                Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                    .font(.title3).foregroundStyle(selected ? accent : secondaryInk.opacity(0.55))
                    .accessibilityHidden(true)
            }
            .padding(.vertical, 14)
            .frame(maxWidth: .infinity, minHeight: 66, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityIdentifier(id)
    }

    private var footer: some View {
        primaryAction
            .disabled((slide == .goal && goal == nil) || (slide == .priority && preference == nil))
            .accessibilityIdentifier(actionID)
            .padding(.horizontal, 24).padding(.vertical, 10)
            .frame(maxWidth: 580).frame(maxWidth: .infinity)
            .background(pageColor)
    }

    @ViewBuilder private var primaryAction: some View {
        let button = Button(action: advance) {
            Text(actionTitle).font(.headline)
                .frame(maxWidth: .infinity, minHeight: 54)
                .contentShape(Capsule())
        }
        if slide == .ready {
            button.buttonStyle(.plain)
                .foregroundStyle(pageColor)
                .background(.white, in: Capsule())
        } else {
            button.buttonStyle(ElsepinActionStyle(immediatePress: true, cornerRadius: 28))
        }
    }

    private var actionTitle: String {
        switch slide {
        case .intro: "Get started"
        case .ready: "Start the quiz"
        case .goal: "Continue"
        case .priority: "See comparison"
        case .comparison: "Open Elsepin"
        }
    }

    private var actionID: String {
        switch slide {
        case .intro: "welcome.begin"
        case .ready: "welcome.ready.continue"
        case .goal, .priority: "welcome.continue"
        case .comparison: "welcome.open"
        }
    }

    private func advance() {
        switch slide {
        case .intro: go(to: .ready)
        case .ready: go(to: .goal)
        case .goal: if goal != nil { go(to: .priority) }
        case .priority: if preference != nil { go(to: .comparison) }
        case .comparison: onExplore(goal)
        }
    }

    private func back() {
        switch slide {
        case .intro: break
        case .ready: go(to: .intro)
        case .goal: go(to: .ready)
        case .priority: go(to: .goal)
        case .comparison: go(to: .priority)
        }
    }

    private func go(to destination: WelcomeSlide) {
        titleFocus = false
        withAnimation(reduceMotion ? nil : .easeOut(duration: 0.18)) { slide = destination }
        DispatchQueue.main.async {
            if destination == .comparison {
                UIAccessibility.post(notification: .screenChanged, argument: nil)
            } else {
                titleFocus = true
            }
        }
    }
}
