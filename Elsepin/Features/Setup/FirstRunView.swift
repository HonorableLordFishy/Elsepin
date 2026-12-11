import AVFoundation
import SwiftUI
import UIKit

private enum WelcomeGoal: String, CaseIterable {
    case testing, fun, strictParents, cheating

    var title: String {
        switch self {
        case .testing: "Testing it out"
        case .fun: "Just for funsies"
        case .strictParents: "Strict Parents"
        case .cheating: "Cheating in relationships"
        }
    }

    var symbol: String {
        switch self {
        case .testing: "testtube.2"
        case .fun: "sparkles"
        case .strictParents: "person.2"
        case .cheating: "heart.slash"
        }
    }
}

@MainActor
final class WelcomeUseRestriction: ObservableObject {
    static let reason = "Elsepin does not support cheating."

    // This is the main app's own sandbox, outside its app group and preferences.
    private static let markerDirectory = URL.applicationSupportDirectory
        .appendingPathComponent("WelcomeUseRestriction", isDirectory: true)
    private static let marker = markerDirectory.appendingPathComponent("confirmed")
    private static let legacyMarker = markerDirectory.appendingPathComponent("locked")
    static var hasPersistedLock: Bool { FileManager.default.fileExists(atPath: marker.path) }
    @Published private(set) var isLocked = WelcomeUseRestriction.hasPersistedLock
    private var player: AVAudioPlayer?

    init() {
        // Build 118 set its marker on selection, before anyone could confirm.
        if !isLocked, FileManager.default.fileExists(atPath: Self.legacyMarker.path) {
            for key in [SetupGate.defaultsKey, SetupGate.inProgressKey, SetupGate.deferredKey] {
                UserDefaults.standard.removeObject(forKey: key)
            }
            try? FileManager.default.removeItem(at: Self.legacyMarker)
        }
    }

    func lock() {
        guard !isLocked else { return }
        do {
            var directory = Self.markerDirectory
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            var values = URLResourceValues()
            values.isExcludedFromBackup = true
            try directory.setResourceValues(values)
            try Data().write(to: Self.marker, options: [.atomic, .noFileProtection])
        } catch {
            DeveloperLogStore.shared.record("welcome_lock_write_failed", [:])
        }
        var transaction = Transaction(animation: nil)
        transaction.disablesAnimations = true
        withTransaction(transaction) {
            isLocked = true
        }
    }

    func playMessage() async {
        guard isLocked, let url = Bundle.main.url(forResource: "Elsepin audio file rejection", withExtension: "mp3") else { return }
        do {
            let clip = try AVAudioPlayer(contentsOf: url)
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, options: [.mixWithOthers])
            try session.setActive(true)
            player = clip
            defer { if player === clip { stopMessage() } }
            guard !Task.isCancelled, clip.play() else { return }
            try await Task.sleep(for: .seconds(clip.duration + 0.15))
        } catch is CancellationError {
            return
        } catch {
            DeveloperLogStore.shared.record("welcome_audio_failed", [:])
        }
    }

    func stopMessage() {
        guard let player else { return }
        player.stop()
        self.player = nil
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    #if ELSEPIN_UI_TESTING
    static func seedLegacyLockForValidation() throws {
        try FileManager.default.createDirectory(at: markerDirectory, withIntermediateDirectories: true)
        try Data().write(to: legacyMarker)
        SetupGate.markDeferred()
    }

    static func resetForValidation() throws {
        if FileManager.default.fileExists(atPath: markerDirectory.path) {
            try FileManager.default.removeItem(at: markerDirectory)
        }
    }
    #endif
}

struct WelcomeUseLockedView: View {
    @ObservedObject var restriction: WelcomeUseRestriction
    @Environment(\.scenePhase) private var phase
    @ScaledMetric(relativeTo: .largeTitle) private var headlineSize: CGFloat = 76

    var body: some View {
        GeometryReader { proxy in
            ScrollView {
                VStack(spacing: 14) {
                    Text("NO")
                        .font(.system(size: headlineSize, weight: .black, design: .rounded))
                        .monospacedDigit()
                        .accessibilityAddTraits(.isHeader)
                        .accessibilityIdentifier("welcome.lock.title")
                    Text(WelcomeUseRestriction.reason)
                        .font(.title3)
                        .multilineTextAlignment(.center)
                        .accessibilityIdentifier("welcome.lock.reason")
                }
                .padding(24)
                .frame(maxWidth: 560)
                .frame(maxWidth: .infinity, minHeight: proxy.size.height)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .foregroundStyle(.white)
        .background { Color.black.ignoresSafeArea() }
        .preferredColorScheme(.dark)
        .statusBarHidden()
        .task(id: phase) {
            if phase == .active { await restriction.playMessage() }
            else { restriction.stopMessage() }
        }
    }
}

private enum WelcomeSlide {
    case intro, goal, priority, comparison
}

struct FirstRunView: View {
    let onOpenMap: () -> Void
    @AppStorage(SetupGate.inProgressKey) private var setupInProgress = false
    @EnvironmentObject private var pairing: PairingStore
    @EnvironmentObject private var preferences: SessionPreferences

    var body: some View {
        if setupInProgress {
            SetupFlowView(initialStep: SetupGate.initialStep(hasPairingFile: pairing.hasPairingFile), onFinished: {
                onOpenMap()
                SetupGate.markComplete()
            }, onSkip: {
                onOpenMap()
                SetupGate.markDeferred()
            })
            .preferredColorScheme(preferences.colorScheme)
        } else {
            WelcomeQuizView { setupInProgress = true }
        }
    }
}

private struct WelcomeQuizView: View {
    let onFinish: () -> Void
    @State private var slide = WelcomeSlide.intro
    @Environment(\.scenePhase) private var scenePhase
    @State private var goalWait = 0
    @State private var goal: WelcomeGoal?
    @State private var preference: WelcomeComparisonPriority?
    @State private var legalDocument: WelcomeLegalDocument?
    @EnvironmentObject private var useRestriction: WelcomeUseRestriction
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
            if !isIntro { navigation }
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
        .preferredColorScheme(.dark)
        .task(id: slide == .goal && goal == .cheating && scenePhase == .active) {
            guard slide == .goal, goal == .cheating else { return }
            goalWait = 3
            guard scenePhase == .active else { return }
            while goalWait > 0 {
                do { try await Task.sleep(for: .seconds(1)) } catch { return }
                goalWait -= 1
            }
        }
        .sensoryFeedback(.selection, trigger: goal)
        .sensoryFeedback(.selection, trigger: preference)
        .sheet(item: $legalDocument) { WelcomeLegalView(document: $0).preferredColorScheme(.dark) }
    }

    private var welcomeBackground: some View {
        GeometryReader { proxy in
            ZStack {
                LinearGradient(colors: [Color(red: 0.07, green: 0.09, blue: 0.15), .black],
                               startPoint: .top, endPoint: .bottom)
                Image("WelcomeCoast")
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
                ElsepinAppIconPreview(selection: ElsepinIconSelection(), size: typeSize.isAccessibilitySize ? 54 : 46)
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
            question("What do you want to use this app for?", id: "welcome.goal.title") {
                ForEach(WelcomeGoal.allCases, id: \.self) { option in
                    if option != WelcomeGoal.allCases.first { Divider().padding(.horizontal, 16) }
                    answer(option.title, symbol: option.symbol, selected: goal == option,
                           id: "welcome.goal." + option.rawValue) {
                        guard option != goal else { return }
                        goalWait = option == .cheating ? 3 : 0
                        goal = option
                    }
                }
            }
        case .priority:
            question("What matters most?", id: "welcome.priority.title") {
                answer("Cost and subscriptions", symbol: "creditcard", selected: preference == .pricing,
                       id: "welcome.priority.price") { preference = .pricing }
                Divider().padding(.horizontal, 16)
                answer("Ease of use", symbol: "hand.tap", selected: preference == .easeOfUse,
                       id: "welcome.priority.ease") { preference = .easeOfUse }
                Divider().padding(.horizontal, 16)
                answer("Advanced features", symbol: "slider.horizontal.3", selected: preference == .advancedFeatures,
                       id: "welcome.priority.advanced") { preference = .advancedFeatures }
            }
        case .comparison:
            WelcomeComparisonView(priority: preference ?? .pricing)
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
                .disabled((slide == .goal && (goal == nil || goalWait > 0)) || (slide == .priority && preference == nil))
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
            Text(slide == .goal && goalWait > 0 ? String(goalWait) : actionTitle).font(.headline).monospacedDigit()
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

    private var actionTitle: String { slide == .comparison ? "Continue to setup" : "Continue" }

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
        case .goal:
            guard let goal, goalWait == 0, scenePhase == .active else { return }
            if goal == .cheating { useRestriction.lock() }
            else { go(to: .priority) }
        case .priority: if preference != nil { go(to: .comparison) }
        case .comparison:
            if goal != nil, preference != nil { onFinish() }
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
        goalWait = destination == .goal && goal == .cheating ? 3 : 0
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
            legalRows {
                externalLink("Elsepin website privacy", url: "https://elsepin.onrender.com/privacy.html#app",
                             id: "welcome.legal.privacy.website")
                Divider().padding(.horizontal, 16)
                externalLink("Full app data and privacy documentation",
                             url: "https://github.com/HonorableLordFishy/Elsepin/blob/main/docs/PRIVACY.md",
                             id: "welcome.legal.privacy.documentation")
            }
        }
    }

    private var terms: some View {
        VStack(alignment: .leading, spacing: 18) {
            policyTopic("Software licenses and notices", text: "The published notices describe the license terms for Elsepin, Shift, Locus and the components bundled with the app.")
            legalRows {
                NavigationLink { ElsepinAcknowledgmentsView() } label: {
                    legalRow("Read the published license terms", arrow: "chevron.forward")
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("welcome.legal.terms.license")
                Divider().padding(.horizontal, 16)
                externalLink("Elsepin licenses and credits online", url: "https://elsepin.onrender.com/licenses.html#app-notices",
                             id: "welcome.legal.terms.website")
            }
        }
    }

    private func legalRows<Rows: View>(@ViewBuilder rows: () -> Rows) -> some View {
        VStack(spacing: 0, content: rows)
            .background(ElsepinPalette.color(.surface, style: style), in: RoundedRectangle(cornerRadius: 16))
    }

    private func externalLink(_ title: String, url: String, id: String) -> some View {
        Link(destination: URL(string: url)!) {
            legalRow(title, arrow: "arrow.up.right")
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(id)
    }

    private func legalRow(_ title: String, arrow: String) -> some View {
        HStack(spacing: 12) {
            Text(title)
                .font(.body.weight(.semibold))
                .underline()
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 4)
            Image(systemName: arrow)
                .font(.footnote.weight(.semibold))
                .accessibilityHidden(true)
        }
        .foregroundStyle(ElsepinPalette.color(.accent, style: style))
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .frame(minHeight: 48)
        .contentShape(Rectangle())
    }

    private func policyTopic(_ title: String, text: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.headline).accessibilityAddTraits(.isHeader)
            Text(text).foregroundStyle(.secondary)
        }
        .fixedSize(horizontal: false, vertical: true)
    }
}
