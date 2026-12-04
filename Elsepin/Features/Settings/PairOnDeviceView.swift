import SwiftUI

struct PairOnDeviceView: View {
    enum Mode {
        /// Settings sheet — Close toolbar, dismiss on Done.
        case sheet
        /// First-run setup — no toolbar; calls `onFinished` after success.
        case embedded
    }

    @EnvironmentObject private var pairing: PairingStore
    @EnvironmentObject private var preferences: SessionPreferences
    @EnvironmentObject private var session: SpoofSession
    @Environment(\.dismiss) private var dismiss

    @ScaledMetric(relativeTo: .largeTitle) private var codeSize: CGFloat = 44
    @StateObject private var host = PairOnDeviceService()

    var mode: Mode = .sheet
    var onFinished: (() -> Void)?

    var body: some View {
        Group {
            if mode == .sheet {
                NavigationStack {
                    scrollContent
                        .elsepinScreen().loggedNavigationTitle("Pair on this iPhone")
                        .navigationBarTitleDisplayMode(.inline)
                        .toolbar {
                            ToolbarItem(placement: .cancellationAction) {
                                Button("Close") {
                                    host.resetToIdle()
                                    dismiss()
                                }
                            }
                        }
                }
            } else {
                scrollContent
            }
        }
        .onChange(of: host.phase) { _, phase in
            if case .succeeded = phase {
                pairing.refresh()
            }
        }
        .onDisappear { host.resetToIdle() }
    }

    private var scrollContent: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                if host.phase != .idle { statusCard }
                if host.phase != .succeeded { steps }

                actions
            }
            .padding(mode == .embedded ? 16 : 20)
        }
    }

    private var steps: some View {
        // These are instructions, not inferred completion states. The native
        // pairing service remains the only source of success or a real code.
        VStack(alignment: .leading, spacing: 0) {
            step(1, title: "Start here", detail: "Tap Start pairing. Allow Local Network and Location when asked.")
            step(2, title: "Open iPhone Settings", detail: "Privacy & Security › Developer Mode › Pair with Elsepin. Tap Pair, then enter your unlock passcode.")
            step(3, title: "Enter the pairing code", detail: "Touch and hold the Dynamic Island for the six digits. If it’s blank, check the pairing notification or return here. Enter the code in the second Settings prompt.", isLast: true)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .elsepinGlass(.regular, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private func step(_ n: Int, title: String, detail: String, isLast: Bool = false) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Text("\(n)").font(.caption.weight(.semibold))
                .foregroundStyle(ElsepinTheme.accent)
                .frame(width: 24, height: 24)
                .background(ElsepinTheme.accent.opacity(0.10), in: Circle())
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(.subheadline.weight(.semibold))
                Text(detail).elsepinSupportingText()
            }
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.bottom, isLast ? 0 : 20)
        }
        .fixedSize(horizontal: false, vertical: true)
        // Background receives the final wrapped row height. It needs no
        // geometry state, timer or animated progress/completion assumption.
        .background(alignment: .leading) {
            if !isLast {
                Rectangle().fill(ElsepinTheme.accent.opacity(0.22))
                    .frame(width: 1).padding(.leading, 11.5).padding(.top, 24)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Step \(n) of 3. \(title). \(detail)")
    }

    @ViewBuilder
    private var statusCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            switch host.phase {
            case .idle:
                Label("Ready when you are", systemImage: "antenna.radiowaves.left.and.right")
                    .foregroundStyle(.secondary)
            case .stopping:
                ProgressView("Finishing the previous pairing attempt…")
            case .advertising:
                ProgressView()
                Text("Waiting for Settings…")
                    .font(.headline)
                Text("In Developer Mode tap Pair with Elsepin → Pair.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.leading)
                Text("Keep Elsepin running while you pair in Settings.")
                    .font(.caption).foregroundStyle(.secondary).multilineTextAlignment(.leading)
            case .deviceConnected:
                ProgressView()
                Text("iPhone connected")
                    .font(.headline)
                Text("Generating your 6-digit code…")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            case .awaitingPIN(let pin):
                Text("Enter this code in Settings")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Text(pin)
                    .font(.system(size: codeSize, weight: .bold, design: .rounded))
                    .lineLimit(1).minimumScaleFactor(0.5).tracking(4)
                    .monospacedDigit()
                    .foregroundStyle(ElsepinTheme.accent)
                    .textSelection(.enabled)
                    .accessibilityLabel("Pairing code \(pin.map(String.init).joined(separator: " "))")
                    .privacySensitive()
                Text("Second prompt only — after your unlock passcode.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.leading)
            case .succeeded:
                Image(systemName: "checkmark.seal.fill")
                    .font(.largeTitle)
                    .foregroundStyle(ElsepinTheme.statusGood)
                Text("Paired")
                    .font(.title3.weight(.bold))
                Text(mode == .embedded
                     ? "Next we’ll set up LocalDevVPN."
                     : "RPPairing file saved. Connect LocalDevVPN, then teleport.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.leading)
            case .failed(let message):
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.largeTitle)
                    .foregroundStyle(ElsepinTheme.statusWarn)
                Text("Pairing failed")
                    .font(.title3.weight(.bold))
                Text(message)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.leading)
            }
            if preferences.liveActivities, host.isBusy {
                ActivityAvailabilityRow(controller: session.activity)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(20)
        .elsepinGlass(.regular, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    @ViewBuilder
    private var actions: some View {
        switch host.phase {
        case .idle, .failed:
            Button {
                guard !session.hasSession, !session.isBusy else { return }
                host.acknowledgeFailure()
                host.start(pairingStore: pairing, preferences: preferences)
            } label: {
                Text(host.phase == .idle ? "Start pairing" : "Try again")
                    .frame(maxWidth: .infinity, minHeight: 52)
            }
            .buttonStyle(ElsepinActionStyle())
            .disabled(session.hasSession || session.isBusy)
        case .succeeded:
            Button {
                if let onFinished {
                    onFinished()
                } else {
                    dismiss()
                }
            } label: {
                Text(mode == .embedded ? "Continue" : "Done")
                    .frame(maxWidth: .infinity, minHeight: 52)
            }
            .buttonStyle(ElsepinActionStyle())
        case .stopping, .advertising, .deviceConnected, .awaitingPIN:
            Button("Stop pairing") { host.resetToIdle() }
                .frame(maxWidth: .infinity, minHeight: 44)
        }
    }
}
