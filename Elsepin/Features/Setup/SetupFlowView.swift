import SwiftUI

/// An unfinished checklist resumes directly, including on upgrades from versions
/// that predate the welcome screen. Verification and deferral still have separate exits.
struct FirstRunView: View {
    @AppStorage(SetupGate.inProgressKey) private var setupInProgress = false
    @AppStorage(SetupGate.lastStepKey) private var legacyStep: Int?
    @EnvironmentObject private var pairing: PairingStore
    @EnvironmentObject private var session: SpoofSession
    let onFinished: () -> Void
    let onExplore: () -> Void

    var body: some View {
        if SetupReadiness.resumesChecklist(inProgress: setupInProgress, savedStep: legacyStep,
                hasPairing: pairing.hasPairingFile, sessionInUse: session.hasSession || session.isBusy) {
            SetupFlowView(initialStep: SetupGate.initialStep(hasPairingFile: pairing.hasPairingFile),
                          onFinished: onFinished, onSkip: onExplore)
        } else {
            WelcomeView(onExplore: onExplore, onSetup: { SetupGate.markInProgress() })
        }
    }
}

private enum WelcomeExample: String, CaseIterable {
    case pin = "Pin"
    case route = "Route"

    var instructions: String {
        switch self {
        case .pin: return "Find a place and review its pin. After pairing, tap Teleport to use that location."
        case .route: return "Choose your stops and preview the path. After pairing, tap Start route to travel it."
        }
    }
}

private struct WelcomeView: View {
    @EnvironmentObject private var preferences: SessionPreferences
    @Environment(\.elsepinVisualStyle) private var style
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var example = WelcomeExample.route
    let onExplore: () -> Void
    let onSetup: () -> Void

    var body: some View {
        GeometryReader { geometry in
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    HStack(spacing: 10) {
                        ElsepinAppIconPreview(selection: preferences.iconSelection, size: 38)
                        Text("Elsepin").font(.title3.weight(.semibold))
                    }

                    Text("Where to first?").elsepinTitle(.largeTitle).accessibilityAddTraits(.isHeader)

                    VStack(alignment: .leading, spacing: 12) {
                        // Keep the control below the illustration when larger type needs its own line.
                        if typeSize.isAccessibilitySize {
                            WelcomeAtlas(example: example)
                                .aspectRatio(2, contentMode: .fit)
                                .clipShape(RoundedRectangle(cornerRadius: style.cornerRadius, style: .continuous))
                                .accessibilityHidden(true)
                            exampleMenu
                                .foregroundStyle(.primary)
                                .elsepinGlass(.interactive, allowInLowPower: false, in: Capsule())
                        } else {
                            ElsepinLensStage {
                                WelcomeAtlas(example: example)
                            } control: {
                                exampleMenu
                            }
                            .aspectRatio(2, contentMode: .fit)
                            .clipShape(RoundedRectangle(cornerRadius: style.cornerRadius, style: .continuous))
                        }
                        Text(example.instructions).elsepinSupportingText(.body)
                    }

                    Spacer(minLength: 0)

                    VStack(alignment: .leading, spacing: 8) {
                        Text("The full app is free.").elsepinTitle().accessibilityAddTraits(.isHeader)
                        Text("No account or subscription.").elsepinSupportingText(.body)
                            .padding(.bottom, 4)
                        Button(action: onExplore) {
                            Label("Explore the map", systemImage: "map")
                                .frame(maxWidth: .infinity, minHeight: 52).contentShape(Rectangle())
                        }
                        .buttonStyle(ElsepinActionStyle(immediatePress: true))
                        .accessibilityIdentifier("welcome.explore")
                        Button(action: onSetup) {
                            Label("Set up this iPhone", systemImage: "iphone")
                                .frame(maxWidth: .infinity, minHeight: 48).contentShape(Rectangle())
                        }
                        .buttonStyle(ElsepinActionStyle(kind: .secondary, immediatePress: true))
                        .accessibilityIdentifier("welcome.setup")
                        Text("You can pair later in Settings → Connection.")
                            .elsepinSupportingText(.footnote).multilineTextAlignment(.center)
                            .frame(maxWidth: .infinity).padding(.top, 4)
                    }

                    DisclosureGroup {
                        VStack(alignment: .leading, spacing: 0) {
                            Text("These location changers offer paid plans. See each publisher for current prices by edition.")
                                .elsepinSupportingText(.subheadline)
                            pricingLink("iMyFone AnyTo pricing", to: URL(string: "https://www.imyfone.com/location-changer/purchase/")!)
                            pricingLink("Tenorshare iAnyGo pricing", to: URL(string: "https://www.tenorshare.com/purchase/buy-ianygo.html")!)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    } label: {
                        Text("Compare pricing").font(.subheadline.weight(.medium))
                            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading).contentShape(Rectangle())
                    }
                }
                .padding(24)
                .frame(maxWidth: 560, minHeight: geometry.size.height, alignment: .topLeading)
                .frame(maxWidth: .infinity)
            }
        }
        .background { ElsepinCanvas() }
        .tint(ElsepinTheme.accent)
    }

    private func pricingLink(_ title: String, to url: URL) -> some View {
        Link(destination: url) {
            HStack {
                Text(title)
                Spacer()
                Image(systemName: "arrow.up.right").accessibilityHidden(true)
            }
            .frame(minHeight: 44).contentShape(Rectangle())
        }
    }

    private var exampleMenu: some View {
        Menu {
            Picker("Map example", selection: $example) {
                ForEach(WelcomeExample.allCases, id: \.self) { Text($0.rawValue).tag($0) }
            }
            .pickerStyle(.inline)
        } label: {
            HStack(spacing: 8) {
                Text("\(example.rawValue) example")
                Image(systemName: "chevron.up.chevron.down").font(.caption)
            }
            .font(.subheadline.weight(.semibold))
            .padding(.horizontal, 15).frame(minHeight: 52)
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Map example")
        .accessibilityValue(example.rawValue)
        .accessibilityIdentifier("welcome.example")
    }
}

/// Offline illustration. It uses a fictional street grid and never requests location or map tiles.
private struct WelcomeAtlas: View {
    @Environment(\.elsepinVisualStyle) private var style
    let example: WelcomeExample

    var body: some View {
        Canvas { original, size in
            var context = original
            let paper = ElsepinPalette.color(.surface, style: style)
            let ink = ElsepinPalette.color(.muted, style: style)
            let accent = ElsepinPalette.color(.accent, style: style)
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(paper))
            context.scaleBy(x: size.width / 360, y: size.height / 180)
            context.translateBy(x: -13, y: 24)
            context.rotate(by: .degrees(-8))

            // Streets are the spaces between blocks. The route follows them across the bridge.
            for column in -1...10 {
                for row in -2...8 {
                    let block = CGRect(x: column * 46 + 3, y: row * 30 + 3, width: 40, height: 24)
                    let isPark = column == 6 && (row == 1 || row == 2)
                    context.fill(Path(roundedRect: block, cornerRadius: 2),
                                 with: .color(isPark ? Color.green.opacity(0.18) : ink.opacity(0.12)))
                }
            }
            var river = Path()
            river.move(to: CGPoint(x: 64, y: -70))
            river.addCurve(to: CGPoint(x: 178, y: 244), control1: CGPoint(x: 61, y: 95),
                           control2: CGPoint(x: 219, y: 100))
            context.stroke(river, with: .color(paper), lineWidth: 40)
            context.stroke(river, with: .color(Color.teal.opacity(0.30)), lineWidth: 34)
            var bridge = Path()
            bridge.move(to: CGPoint(x: 98, y: 90))
            bridge.addLine(to: CGPoint(x: 156, y: 90))
            context.stroke(bridge, with: .color(ink.opacity(0.4)), lineWidth: 9)
            context.stroke(bridge, with: .color(paper), lineWidth: 6)

            let start = CGPoint(x: 46, y: 120)
            let end = CGPoint(x: 276, y: 60)
            if example == .route {
                var line = Path()
                line.addLines([start, CGPoint(x: 46, y: 90), CGPoint(x: 184, y: 90),
                               CGPoint(x: 184, y: 60), end])
                let stroke = StrokeStyle(lineWidth: 3.5, lineCap: .round, lineJoin: .round)
                context.stroke(line, with: .color(accent), style: stroke)
                let origin = Path(ellipseIn: CGRect(x: start.x - 4, y: start.y - 4, width: 8, height: 8))
                context.fill(origin, with: .color(paper))
                context.stroke(origin, with: .color(accent), lineWidth: 2)
            }

            // Draw the pin upright on the tilted street grid.
            context.translateBy(x: end.x, y: end.y)
            context.rotate(by: .degrees(8))
            var pin = Path()
            pin.move(to: .zero)
            pin.addQuadCurve(to: CGPoint(x: -12, y: -20), control: CGPoint(x: -12, y: -12))
            pin.addArc(center: CGPoint(x: 0, y: -20), radius: 12,
                       startAngle: .degrees(180), endAngle: .degrees(360), clockwise: false)
            pin.addQuadCurve(to: .zero, control: CGPoint(x: 12, y: -12))
            pin.closeSubpath()
            context.fill(pin, with: .color(accent))
            context.fill(Path(ellipseIn: CGRect(x: -4, y: -24, width: 8, height: 8)), with: .color(paper))
        }
    }
}

/// One connection checklist. Verification still uses a temporary handshake;
/// simplifying the presentation never skips prerequisites or sends a location.
struct SetupFlowView: View {
    typealias Step = SetupStage
    @EnvironmentObject private var preferences: SessionPreferences
    @Environment(\.elsepinVisualStyle) private var style
    @EnvironmentObject private var pairing: PairingStore
    @EnvironmentObject private var session: SpoofSession
    @Environment(\.scenePhase) private var scenePhase
    @StateObject private var connection = SetupConnectionModel()
    @StateObject private var pairingHost = PairOnDeviceService()
    @State private var showImporter = false
    @State private var importHelp: String?
    @State private var wantsNewPairing = false
    @State private var pairingOptionsExpanded: Bool
    let isReview: Bool
    var onFinished: () -> Void
    var onSkip: (() -> Void)?

    init(initialStep: Step = .wifi, isReview: Bool = false, onFinished: @escaping () -> Void, onSkip: (() -> Void)? = nil) {
        _pairingOptionsExpanded = State(initialValue: initialStep == .pairing)
        self.isReview = isReview
        self.onFinished = onFinished
        self.onSkip = onSkip
    }

    private var supportsOnDevicePairing: Bool {
        if #available(iOS 27.0, *) { return true }
        return false
    }
    private var setupBlocked: Bool { session.hasSession || session.isBusy }
    private var verified: Bool { !needsPairing && connection.canFinish(pairing: pairing, session: session) }
    private var needsPairing: Bool { !pairing.hasPairingFile || wantsNewPairing }
    private var pairingFailed: Bool {
        if case .failed = pairingHost.phase { return true }
        return false
    }
    private var wifiStatus: String {
        guard let available = connection.wifiAvailable else { return "Checking…" }
        return available ? "Connected" : "Not connected"
    }

    private var vpnStatus: String {
        if verified { return "Verified" }
        if connection.tunnelDetected { return "Tunnel detected" }
        return connection.vpnInstalled ? "Open to connect" : "Get LocalDevVPN"
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                setupHeading

                VStack(spacing: 0) {
                    connectionRow("Wi-Fi", status: wifiStatus, symbol: "wifi",
                                  complete: connection.wifiAvailable == true)
                    rowDivider
                    Button { LocalDevVPN.openOrInstall() } label: {
                        connectionRow("LocalDevVPN",
                            status: vpnStatus,
                            symbol: "lock.shield", complete: verified, opensApp: true)
                    }
                    .buttonStyle(ElsepinActionStyle(kind: .row))
                    .accessibilityHint(connection.vpnInstalled ? "Opens LocalDevVPN." : "Opens the LocalDevVPN download.")
                    .disabled(setupBlocked || connection.checking)
                    rowDivider
                    connectionRow("iPhone pairing", status: pairing.hasPairingFile ? "Saved" : "Not paired",
                                  symbol: "iphone", complete: pairing.hasPairingFile)
                }
                .background(ElsepinPalette.color(.surface, style: style),
                            in: RoundedRectangle(cornerRadius: style.cornerRadius, style: .continuous))

                if setupBlocked { issueCard(.activeSession) }
                else if connection.wifiAvailable == false { issueCard(.wifiRequired) }
                else if let issue = connection.issue { issueCard(issue) }

                if !setupBlocked {
                    if pairingHost.isBusy || pairingFailed { pairingProgress }
                    if let importHelp {
                        Label(importHelp, systemImage: "exclamationmark.circle")
                            .font(.subheadline).foregroundStyle(ElsepinTheme.statusWarn)
                    }
                    DisclosureGroup(isExpanded: $pairingOptionsExpanded) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Choose the RPPairing file made for this iPhone with idevice_pair, or paste its contents.")
                                .elsepinSupportingText(.footnote).padding(.vertical, 6)
                            Button("Import pairing file") { showImporter = true }.elsepinRowAction()
                            Button("Paste pairing file") {
                                do { try pairing.importPairingFromClipboard(); importHelp = nil; wantsNewPairing = false }
                                catch { importHelp = error.localizedDescription }
                            }.elsepinRowAction()
                            if pairing.hasPairingFile && supportsOnDevicePairing {
                                Button(wantsNewPairing ? "Use saved pairing" : "Pair again") {
                                    pairingHost.resetToIdle(); wantsNewPairing.toggle()
                                }.elsepinRowAction()
                            }
                        }
                    } label: { Text("Pairing options").frame(minHeight: 44) }
                    .disabled(pairingHost.isBusy || connection.checking || connection.nativeCheckOutstanding)
                }
            }
            .padding(24).frame(maxWidth: 560).frame(maxWidth: .infinity)
        }
        .background { ElsepinCanvas() }.tint(ElsepinTheme.accent)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            VStack(spacing: 4) {
                footerAction.disabled(setupBlocked)
                if let onSkip {
                    Button {
                        connection.cancelCheck(); pairingHost.resetToIdle(); onSkip()
                    } label: {
                        Text(isReview ? "Close checklist" : "Set up later")
                            .font(.subheadline.weight(.medium))
                            .frame(maxWidth: .infinity, minHeight: 44).contentShape(Rectangle())
                    }
                }
            }
            .padding(.horizontal, 24).padding(.top, 12).padding(.bottom, 8)
            .frame(maxWidth: 560).frame(maxWidth: .infinity)
            .background(ElsepinPalette.canvas)
        }
        .onAppear {
            if !SetupGate.isComplete { SetupGate.markInProgress() }
            if scenePhase == .active { connection.startMonitoring() }
        }
        .onDisappear { connection.stopMonitoring(); pairingHost.resetToIdle() }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { connection.startMonitoring() }
            else if phase == .background { connection.leftForeground() }
        }
        .onChange(of: pairingHost.phase) { _, phase in
            if phase == .succeeded {
                pairing.refresh(); wantsNewPairing = false; pairingOptionsExpanded = false
            }
        }
        .onChange(of: pairing.revision) { _, _ in connection.pairingDidChange() }
        .onChange(of: connection.issue) { _, issue in
            if issue == .pairingRejected { pairingOptionsExpanded = true }
        }
        .onChange(of: setupBlocked) { _, blocked in
            if blocked { showImporter = false; connection.cancelCheck(); pairingHost.resetToIdle() }
        }
        .sheet(isPresented: $showImporter) {
            PairingDocumentPicker(onPick: { url in
                showImporter = false
                guard !setupBlocked else { importHelp = "Stop your session before changing pairing."; return }
                do {
                    try pairing.importPairing(from: url)
                    importHelp = nil; wantsNewPairing = false; pairingOptionsExpanded = false
                } catch { importHelp = error.localizedDescription }
            }, onCancel: { showImporter = false }).ignoresSafeArea()
        }
    }

    @ViewBuilder private var setupHeading: some View {
        if style == .afterhours {
            VStack(spacing: 18) {
                ElsepinAppIconPreview(selection: preferences.iconSelection, size: 88)
                setupTitle.multilineTextAlignment(.center)
            }.frame(maxWidth: .infinity).padding(.vertical, 16)
        } else {
            VStack(alignment: .leading, spacing: 12) {
                if style == .glacier { ElsepinAppIconPreview(selection: preferences.iconSelection, size: 72) }
                setupTitle
                if style == .porcelain { ElsepinAppIconPreview(selection: preferences.iconSelection, size: 58) }
            }.padding(.vertical, 12)
        }
    }
    private var setupTitle: some View {
        VStack(alignment: style == .afterhours ? .center : .leading, spacing: 8) {
            Text(verified ? "Connection verified" : "Connect your iPhone")
                .elsepinTitle(.largeTitle).accessibilityAddTraits(.isHeader)
            if !setupBlocked { Text(setupDescription).elsepinSupportingText(.body) }
        }
        .fixedSize(horizontal: false, vertical: true)
    }
    private var setupDescription: String {
        if verified { return "You’re ready to choose a pin or route on the map." }
        if needsPairing { return "Join Wi-Fi and pair this iPhone to simulate a location. You can import a saved pairing file in Pairing options." }
        return "Your pairing is saved. Check the connection over Wi-Fi. The check keeps your location in place."
    }
    // Row leading inset + icon width + label gap aligns each rule with the text.
    private var rowDivider: some View { Divider().padding(.leading, 16 + 38 + 12) }

    private func connectionRow(_ title: String, status: String, symbol: String,
                               complete: Bool, opensApp: Bool = false) -> some View {
        HStack(spacing: 12) {
            ElsepinRowIcon(symbol: symbol)
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(.body.weight(.semibold)).foregroundStyle(.primary)
                Text(status).elsepinSupportingText()
            }.fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 8)
            if complete {
                Image(systemName: "checkmark.circle.fill").foregroundStyle(ElsepinTheme.accent).accessibilityHidden(true)
            }
            if opensApp {
                Image(systemName: "arrow.up.forward.app").foregroundStyle(.secondary).accessibilityHidden(true)
            }
        }
        .padding(16).frame(maxWidth: .infinity, minHeight: 68, alignment: .leading)
        .contentShape(Rectangle()).accessibilityElement(children: .combine)
    }

    @ViewBuilder private var pairingProgress: some View {
        switch pairingHost.phase {
        case .idle, .succeeded: EmptyView()
        case .failed(let message):
            Label(message, systemImage: "exclamationmark.circle")
                .font(.subheadline).foregroundStyle(ElsepinTheme.statusWarn)
        case .stopping:
            ProgressView("Finishing the previous pairing attempt…")
        case .advertising:
            VStack(alignment: .leading, spacing: 10) {
                ProgressView("Waiting for iPhone Settings")
                Text("In Settings, go to Privacy & Security → Developer Mode → Pair with Elsepin. Tap Pair, then enter your iPhone passcode.")
                    .elsepinSupportingText()
                Text("Touch and hold Elsepin in the Dynamic Island for the code. If Live Activities are off, check the notification or return here.")
                    .font(.caption).foregroundStyle(.secondary)
            }
        case .deviceConnected: ProgressView("Preparing pairing code")
        case .awaitingPIN(let pin):
            VStack(alignment: .leading, spacing: 8) {
                Text("Enter this code in the second Settings prompt").font(.headline)
                Text(pin).font(.system(.largeTitle, design: .monospaced, weight: .bold))
                    .monospacedDigit().tracking(4).lineLimit(1).minimumScaleFactor(0.5)
                    .foregroundStyle(ElsepinTheme.accent).privacySensitive()
                    .accessibilityLabel("Pairing code \(pin.map(String.init).joined(separator: " "))")
            }
        }
    }

    @ViewBuilder private var footerAction: some View {
        if connection.checking {
            ProgressView("Checking connection…").font(.subheadline)
            primaryButton("Cancel check") { connection.cancelCheck() }
        } else if connection.nativeCheckOutstanding {
            primaryButton("Finishing check…", enabled: false) { }
        } else if pairingHost.isBusy {
            primaryButton("Cancel pairing") { pairingHost.resetToIdle(); wantsNewPairing = false }
        } else if verified {
            primaryButton(isReview ? "Finish setup" : "Open map") {
                guard connection.canFinish(pairing: pairing, session: session) else { return }
                onFinished()
            }
        } else if connection.wifiAvailable == nil {
            ProgressView("Checking Wi-Fi…").frame(minHeight: 52)
        } else if connection.wifiAvailable == false {
            // The checklist gives the next action. Monitoring advances this
            // footer automatically when Wi-Fi returns.
            EmptyView()
        } else if needsPairing {
            if supportsOnDevicePairing {
                primaryButton("Pair iPhone") {
                    importHelp = nil; connection.cancelCheck()
                    pairingHost.acknowledgeFailure(); pairingHost.start(pairingStore: pairing, preferences: preferences)
                }
            } else { primaryButton("Import pairing file") { showImporter = true } }
        } else {
            primaryButton(connection.issue == nil ? "Check connection" : "Try again") {
                connection.startCheck(pairing: pairing, session: session)
            }
        }
    }

    private func primaryButton(_ title: String, enabled: Bool = true, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title).frame(maxWidth: .infinity, minHeight: 52).contentShape(Rectangle())
        }.buttonStyle(ElsepinActionStyle()).disabled(!enabled)
    }

    private func issueCard(_ issue: SetupIssue) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Label(issue.title, systemImage: "exclamationmark.circle")
                .font(.headline).foregroundStyle(ElsepinTheme.statusWarn)
            Text(issue == .cancelled && connection.nativeCheckOutstanding
                 ? SetupIssue.previousCheckRunning.setupAction : issue.setupAction)
                .elsepinSupportingText()
        }.fixedSize(horizontal: false, vertical: true)
    }
}

enum SetupGate {
    static let defaultsKey = "locus.setupComplete"
    static let inProgressKey = "locus.setupInProgress"
    static let deferredKey = "locus.setupDeferred"
    static let lastStepKey = "shift.setup.lastStep"

    static var isComplete: Bool { UserDefaults.standard.bool(forKey: defaultsKey) }

    static func markInProgress() { UserDefaults.standard.set(true, forKey: inProgressKey) }
    static func markComplete() {
        UserDefaults.standard.set(true, forKey: defaultsKey)
        UserDefaults.standard.set(false, forKey: inProgressKey)
        UserDefaults.standard.set(false, forKey: deferredKey)
    }
    static func markDeferred() {
        UserDefaults.standard.set(true, forKey: deferredKey)
        UserDefaults.standard.set(false, forKey: inProgressKey)
    }
    static func initialStep(hasPairingFile: Bool) -> SetupFlowView.Step {
        let saved = SetupStage(rawValue: UserDefaults.standard.integer(forKey: lastStepKey)) ?? .wifi
        if saved == .ready { return .connection }
        if saved == .connection && !hasPairingFile { return .pairing }
        return saved
    }
}
