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

    var symbol: String {
        switch self {
        case .places: "bookmark"
        case .routes: "point.topleft.down.to.point.bottomright.curvepath"
        case .explore: "map"
        }
    }

    var feature: String {
        switch self {
        case .places: "Saving and organizing places"
        case .routes: "Route planning tools"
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
                        .frame(maxWidth: .infinity, minHeight: proxy.size.height, alignment: .top)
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
                HStack(spacing: 8) {
                    Image(systemName: "mappin.and.ellipse")
                        .foregroundStyle(accent).accessibilityHidden(true)
                    Text("Elsepin").font(.headline)
                }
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
                    Text("\(number) of 2").font(.caption.weight(.medium)).monospacedDigit()
                        .foregroundStyle(secondaryInk)
                        .contentTransition(reduceMotion ? .identity : .numericText())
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
            VStack(alignment: .leading, spacing: 0) {
                Spacer(minLength: 12)
                WelcomeFoldedMap()
                    .aspectRatio(1.55, contentMode: .fit)
                    .frame(maxWidth: typeSize.isAccessibilitySize ? 230 : 430)
                    .frame(maxWidth: .infinity)
                    .accessibilityHidden(true)
                Spacer(minLength: 24)
                heading("Your places,\nyour routes.", id: "welcome.intro.title")
                Text("Save places on the map and plan routes between them.")
                    .font(.title3).foregroundStyle(secondaryInk)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 12)
                Spacer(minLength: 30)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        case .ready:
            VStack(spacing: 0) {
                Spacer(minLength: 12)
                readyArtwork
                Spacer(minLength: 15)
                heading("Ready to start?", id: "welcome.ready.title")
                Text("The full app is free. No account, trial, or subscription.")
                    .font(.title3).foregroundStyle(secondaryInk)
                    .fixedSize(horizontal: false, vertical: true).padding(.top, 12)
                Spacer(minLength: 24)
            }
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
        case .goal:
            question("What would you like to do first?", detail: "We’ll open the part of Elsepin you choose.", id: "welcome.goal.title") {
                ForEach(WelcomeGoal.allCases, id: \.self) { option in
                    answer(option.title, symbol: option.symbol, selected: goal == option,
                           id: "welcome.goal." + option.rawValue) { goal = option }
                    if option != WelcomeGoal.allCases.last { choiceDivider }
                }
            }
        case .priority:
            question("What matters most to you?", detail: "We’ll put it first in your comparison.", id: "welcome.priority.title") {
                answer(goal?.feature ?? "Map and pin tools", symbol: goal?.symbol ?? "map",
                       selected: preference == .features, id: "welcome.priority.features") { preference = .features }
                choiceDivider
                answer("Cost and subscriptions", symbol: "tag",
                       selected: preference == .price, id: "welcome.priority.price") { preference = .price }
            }
        case .comparison:
            WelcomeComparisonView(priority: preference == .price ? .pricing : goal?.comparisonPriority ?? .pricing)
                .padding(.top, 12).padding(.bottom, 22)
        }
    }

    private var readyArtwork: some View {
        // Reserve a measurable hero slot even inside a vertically unbounded ScrollView.
        let side: CGFloat = typeSize.isAccessibilitySize ? 160 : 280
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

    private func question<Answers: View>(_ title: String, detail: String, id: String,
                                        @ViewBuilder answers: () -> Answers) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            heading(title, id: id)
            Text(detail).font(.body).foregroundStyle(secondaryInk)
                .fixedSize(horizontal: false, vertical: true).padding(.top, 12)
            VStack(spacing: 0, content: answers)
                .background(ElsepinPalette.color(.surface, style: style),
                            in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                .padding(.top, 32)
        }
        .padding(.top, typeSize.isAccessibilitySize ? 18 : 42)
        .padding(.bottom, 24)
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

    private var choiceDivider: some View {
        Divider().padding(.leading, 56)
    }

    private func answer(_ title: String, symbol: String, selected: Bool,
                        id: String, select: @escaping () -> Void) -> some View {
        Button(action: select) {
            HStack(spacing: 14) {
                Image(systemName: symbol).font(.headline).foregroundStyle(accent)
                    .frame(width: 25).accessibilityHidden(true)
                Text(title).font(.body.weight(.medium))
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 2)
                Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                    .font(.title3).foregroundStyle(selected ? accent : secondaryInk.opacity(0.55))
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, 17).padding(.vertical, 14)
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
            HStack(spacing: 8) {
                Text(actionTitle).font(.headline)
                if slide != .comparison { Image(systemName: "arrow.right").accessibilityHidden(true) }
            }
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
