import SwiftUI

enum WelcomeGoal: String, CaseIterable {
    case places, routes, explore

    var title: String {
        switch self {
        case .places: "Save my places"
        case .routes: "Plan a route"
        case .explore: "Use the map controls"
        }
    }

    var symbol: String {
        switch self {
        case .places: "mappin"
        case .routes: "point.topleft.down.to.point.bottomright.curvepath"
        case .explore: "map"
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

private enum WelcomePreference {
    case features, price
}

private enum WelcomeSlide {
    case intro, goal, priority, comparison
}

struct FirstRunView: View {
    var onClose: (() -> Void)? = nil
    var colorScheme: ColorScheme? = nil
    var iconSelection = ElsepinIconSelection()
    let onFinish: (WelcomeGoal) -> Void
    @State private var slide = WelcomeSlide.intro
    @State private var goal: WelcomeGoal?
    @State private var preference: WelcomePreference?
    @State private var legalDocument: WelcomeLegalDocument?
    @Environment(\.elsepinVisualStyle) private var style
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize
    @AccessibilityFocusState private var titleFocus: Bool
    @ScaledMetric(relativeTo: .largeTitle) private var headingSize: CGFloat = 38
    @ScaledMetric(relativeTo: .largeTitle) private var wordmarkSize: CGFloat = 48

    private var isIntro: Bool { slide == .intro }
    private var accent: Color { ElsepinPalette.color(.accent, style: style) }
    private var ink: Color { ElsepinPalette.color(.text, style: style) }
    private var canvas: Color { ElsepinPalette.color(.canvas, style: style) }

    var body: some View {
        VStack(spacing: 0) {
            if !isIntro || onClose != nil { navigation }
            GeometryReader { proxy in
                ScrollView {
                    page
                        .padding(.horizontal, slide == .comparison ? 18 : 26)
                        .frame(maxWidth: 560)
                        .frame(maxWidth: .infinity, minHeight: proxy.size.height,
                               alignment: slide == .comparison ? .top : .center)
                }
                .id(slide)
                .scrollIndicators(.hidden)
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) { footer }
        .background {
            if isIntro { welcomeBackground }
            else { canvas.ignoresSafeArea() }
        }
        .tint(accent)
        .foregroundStyle(isIntro ? .white : ink)
        .preferredColorScheme(isIntro || onClose == nil ? .dark : colorScheme)
        .sensoryFeedback(.selection, trigger: goal)
        .sensoryFeedback(.selection, trigger: preference)
        .sheet(item: $legalDocument) { WelcomeLegalView(document: $0).preferredColorScheme(.dark) }
    }

    private var welcomeBackground: some View {
        GeometryReader { proxy in
            ZStack {
                LinearGradient(colors: [Color(red: 0.07, green: 0.09, blue: 0.15), .black],
                               startPoint: .top, endPoint: .bottom)
                Image("WelcomeHorizon")
                    .resizable()
                    .scaledToFill()
                    .frame(width: proxy.size.width, height: proxy.size.height)
                    .clipped()
                LinearGradient(stops: [
                    .init(color: .black.opacity(0.16), location: 0),
                    .init(color: .black.opacity(0.25), location: 0.43),
                    .init(color: .black.opacity(0.18), location: 0.62),
                    .init(color: .black.opacity(0.88), location: 1)
                ], startPoint: .top, endPoint: .bottom)
            }
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }

    private var navigation: some View {
        ZStack {
            if slide == .goal || slide == .priority {
                let number = slide == .goal ? 1 : 2
                HStack(spacing: 5) {
                    ForEach(1...2, id: \.self) { step in
                        Capsule()
                            .fill(step <= number ? accent : ink.opacity(0.16))
                            .frame(width: 24, height: 4)
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Question \(number) of 2")
            }
            HStack {
                if !isIntro {
                    Button(action: back) {
                        Image(systemName: "chevron.backward")
                            .font(.body.weight(.semibold))
                            .frame(width: 44, height: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(ElsepinSettingsPressStyle())
                    .accessibilityLabel("Back")
                    .accessibilityIdentifier("welcome.back")
                }
                Spacer()
                if let onClose {
                    Button(action: onClose) {
                        Image(systemName: "xmark")
                            .font(.body.weight(.semibold))
                            .frame(width: 44, height: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(ElsepinSettingsPressStyle())
                    .accessibilityLabel("Close Welcome Guide")
                    .accessibilityIdentifier("welcome.close")
                }
            }
        }
        .padding(.horizontal, 16)
        .frame(maxWidth: 560).frame(maxWidth: .infinity)
        .padding(.top, 4)
    }

    @ViewBuilder private var page: some View {
        switch slide {
        case .intro:
            HStack(spacing: 12) {
                ElsepinAppIconPreview(selection: iconSelection, size: typeSize.isAccessibilitySize ? 54 : 46)
                Text("Elsepin")
                    .font(.system(size: wordmarkSize, weight: .bold))
                    .tracking(-1.9)
                    .minimumScaleFactor(0.5)
                    .lineLimit(1)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("welcome.intro.title")
                    .accessibilityFocused($titleFocus)
            }
            .shadow(color: .black.opacity(0.6), radius: 16, y: 5)
            .padding(.top, 52)
            .padding(.bottom, 10)
        case .goal:
            question("Where do you want to start?", id: "welcome.goal.title") {
                ForEach(WelcomeGoal.allCases, id: \.self) { option in
                    if option != WelcomeGoal.allCases.first { Divider().padding(.horizontal, 16) }
                    answer(option.title, symbol: option.symbol, selected: goal == option,
                           id: "welcome.goal." + option.rawValue) {
                        if goal != option { preference = nil }
                        goal = option
                    }
                }
            }
        case .priority:
            question("What matters most?", id: "welcome.priority.title") {
                answer(goal?.feature ?? "Map and pin tools", symbol: goal?.symbol ?? "map",
                       selected: preference == .features, id: "welcome.priority.features") { preference = .features }
                Divider().padding(.horizontal, 16)
                answer("Cost and subscriptions", symbol: "creditcard", selected: preference == .price,
                       id: "welcome.priority.price") { preference = .price }
            }
        case .comparison:
            WelcomeComparisonView(priority: preference == .price ? .pricing : goal?.comparisonPriority ?? .pricing)
                .padding(.top, 10).padding(.bottom, 22)
        }
    }

    private func question<Answers: View>(_ title: String, id: String,
                                        @ViewBuilder answers: () -> Answers) -> some View {
        VStack(alignment: .leading, spacing: 24) {
            Text(title)
                .font(.system(size: headingSize, weight: .bold))
                .tracking(-0.9)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier(id)
                .accessibilityFocused($titleFocus)
            VStack(spacing: 0, content: answers)
                .background(ElsepinPalette.color(.surface, style: style), in: RoundedRectangle(cornerRadius: 20))
                .overlay {
                    RoundedRectangle(cornerRadius: 20).strokeBorder(ink.opacity(0.1))
                        .allowsHitTesting(false)
                }
        }
        .padding(.vertical, 24)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func answer(_ title: String, symbol: String, selected: Bool,
                        id: String, select: @escaping () -> Void) -> some View {
        Button(action: select) {
            HStack(spacing: 12) {
                Image(systemName: symbol)
                    .font(.body.weight(.medium))
                    .foregroundStyle(accent)
                    .frame(width: 26)
                    .accessibilityHidden(true)
                Text(title)
                    .font(.body.weight(.medium))
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(selected ? accent : ink.opacity(0.42))
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
            .frame(minHeight: 62)
            .contentShape(Rectangle())
        }
        .buttonStyle(ElsepinActionStyle(kind: .row))
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityIdentifier(id)
    }

    private var footer: some View {
        VStack(spacing: 4) {
            primaryAction
                .disabled((slide == .goal && goal == nil) || (slide == .priority && preference == nil))
                .accessibilityIdentifier(actionID)
            if isIntro { legalLinks }
        }
        .padding(.horizontal, 24)
        .padding(.top, 10)
        .padding(.bottom, isIntro ? 1 : 10)
        .frame(maxWidth: 560).frame(maxWidth: .infinity)
        .background { if !isIntro { canvas } }
    }

    @ViewBuilder private var primaryAction: some View {
        let button = Button(action: advance) {
            Text(actionTitle).font(.headline)
                .padding(.vertical, 12)
                .frame(maxWidth: .infinity, minHeight: 54)
                .contentShape(Capsule())
                .background { if isIntro { Capsule().fill(.white) } }
        }
        if isIntro {
            button.buttonStyle(ElsepinSettingsPressStyle())
                .foregroundStyle(Color(red: 0.09, green: 0.10, blue: 0.14))
        } else {
            button.buttonStyle(ElsepinActionStyle(immediatePress: true, cornerRadius: 28))
        }
    }

    private var legalLinks: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 19) {
                legalLink(.privacy).fixedSize(horizontal: true, vertical: false)
                legalLink(.terms).fixedSize(horizontal: true, vertical: false)
            }
            VStack(spacing: 0) {
                legalLink(.privacy)
                legalLink(.terms)
            }
        }
    }

    private func legalLink(_ document: WelcomeLegalDocument) -> some View {
        Button { legalDocument = document } label: {
            Text(document.title)
                .font(.footnote.weight(.medium))
                .multilineTextAlignment(.center)
                .foregroundStyle(.white.opacity(0.88))
                .frame(minWidth: 44, minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(ElsepinSettingsPressStyle())
        .accessibilityIdentifier("welcome." + document.rawValue)
    }

    private var actionTitle: String { slide == .comparison ? "Open Elsepin" : "Continue" }

    private var actionID: String {
        switch slide {
        case .intro: "welcome.begin"
        case .goal, .priority: "welcome.continue"
        case .comparison: "welcome.open"
        }
    }

    private func advance() {
        switch slide {
        case .intro: go(to: .goal)
        case .goal: if goal != nil { go(to: .priority) }
        case .priority: if preference != nil { go(to: .comparison) }
        case .comparison:
            if let goal, preference != nil { onFinish(goal) }
        }
    }

    private func back() {
        switch slide {
        case .intro: break
        case .goal: go(to: .intro)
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

private enum WelcomeLegalDocument: String, Identifiable {
    case privacy, terms

    var id: Self { self }
    var title: String { self == .privacy ? "Privacy Policy" : "Terms of Service" }
}

private struct WelcomeLegalView: View {
    let document: WelcomeLegalDocument
    @Environment(\.dismiss) private var dismiss
    @Environment(\.elsepinVisualStyle) private var style

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    Text(document.title)
                        .font(.largeTitle.bold())
                        .accessibilityAddTraits(.isHeader)
                        .accessibilityIdentifier("welcome.legal." + document.rawValue)
                    if document == .privacy { privacy }
                    else { terms }
                }
                .frame(maxWidth: 560, alignment: .leading)
                .padding(24)
                .frame(maxWidth: .infinity)
                .foregroundStyle(ElsepinPalette.color(.text, style: style))
            }
            .background { ElsepinCanvas() }
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                        .accessibilityIdentifier("welcome.legal.done")
                }
            }
        }
    }

    private var privacy: some View {
        VStack(alignment: .leading, spacing: 18) {
            policyTopic("On your iPhone", text: "Your saved places, routes, areas, history and settings stay on your device. Elsepin uses device authentication if you turn on app lock.")
            policyTopic("Maps and connections", text: "Apple Maps provides maps, search and directions. Pairing lets Elsepin send simulated-location commands to your iPhone. Optional helpers exchange authorized location reports when configured.")
            policyTopic("Exports", text: "Library exports contain readable location data and exclude pairing secrets and helper credentials. Diagnostic logs are shared only when you export and share them.")
            Link("Elsepin website privacy", destination: URL(string: "https://elsepin.onrender.com/privacy.html#app")!)
                .frame(minHeight: 44)
            Link("Full app data and privacy documentation", destination: URL(string: "https://github.com/HonorableLordFishy/Elsepin/blob/main/docs/PRIVACY.md")!)
                .frame(minHeight: 44)
        }
    }

    private var terms: some View {
        VStack(alignment: .leading, spacing: 18) {
            policyTopic("Software licenses and notices", text: "The published notices describe the license terms for Elsepin, Shift, Locus and the components bundled with the app.")
            NavigationLink { ElsepinAcknowledgmentsView() } label: {
                Label("Read the published license terms", systemImage: "doc.text")
                    .font(.headline)
                    .frame(minHeight: 44)
            }
            Link("Elsepin licenses and credits online", destination: URL(string: "https://elsepin.onrender.com/licenses.html#app-notices")!)
                .frame(minHeight: 44)
        }
    }

    private func policyTopic(_ title: String, text: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.headline).accessibilityAddTraits(.isHeader)
            Text(text).foregroundStyle(.secondary)
        }
        .fixedSize(horizontal: false, vertical: true)
    }
}
