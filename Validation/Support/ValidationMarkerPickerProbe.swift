#if !ELSEPIN_UI_TESTING || !targetEnvironment(simulator)
#error("Marker probe must never compile into a device app")
#endif
// Passive diagnostic in the disposable validation app; never changes selection.
import SwiftUI
import UIKit

/// Observes existing native targets without changing selection or touch handling.
@MainActor
struct ValidationMarkerPickerProbe: UIViewRepresentable {
    let usage: MapLocationSymbol.Usage

    func makeUIView(context: Context) -> Anchor { Anchor(frame: .zero) }
    func updateUIView(_ view: Anchor, context: Context) { view.update(usage) }
    static func dismantleUIView(_ view: Anchor, coordinator: ()) { view.invalidate() }

    final class Anchor: UIView {
        private weak var control: UISegmentedControl?
        private var usage: MapLocationSymbol.Usage?
        private var queued = false
        private var attempts = 0
        private var lastMatchCount: Int?
        private var attached = false
        private var invalidated = false
        private var generation = 0
        private let probe = MarkerPickerTrace.nextProbe()

        override init(frame: CGRect) {
            super.init(frame: frame)
            isUserInteractionEnabled = false
            isAccessibilityElement = false
        }
        required init?(coder: NSCoder) { fatalError("Programmatic validation anchor") }

        func update(_ value: MapLocationSymbol.Usage) {
            guard !invalidated else { return }
            let old = usage
            usage = value
            if old != value {
                record(old == nil ? .swiftuiInitial : .swiftuiChanged)
                sampleNextTurn()
            }
            discoverLater()
        }

        override func didMoveToWindow() {
            super.didMoveToWindow()
            if attached, control?.window !== window { detach() }
            if window != nil { discoverLater() }
        }

        override func layoutSubviews() {
            super.layoutSubviews()
            if attached, control?.window !== window { detach() }
            discoverLater()
        }

        private func discoverLater() {
            guard !invalidated, MarkerPickerTrace.enabled, window != nil, control == nil,
                  !queued, attempts < 8 else { return }
            queued = true
            DispatchQueue.main.async { [weak self] in
                guard let self else { return }
                self.queued = false
                self.discover()
            }
        }

        private func discover() {
            guard !invalidated, let window, control == nil, attempts < 8 else { return }
            attempts += 1
            // Public UIKit hierarchy only. No target removal, class-name checks,
            // swizzling, window gesture recognizer or private SwiftUI API.
            var stack: [UIView] = [window]
            var matches: [UISegmentedControl] = []
            while let view = stack.popLast() {
                guard !view.isHidden, view.alpha > 0.01 else { continue }
                if let candidate = view as? UISegmentedControl,
                   candidate.numberOfSegments == 2,
                   candidate.titleForSegment(at: 0) == "When stopped",
                   candidate.titleForSegment(at: 1) == "While moving" {
                    matches.append(candidate)
                }
                stack.append(contentsOf: view.subviews)
            }
            let count = min(matches.count, 2)
            if lastMatchCount != count {
                lastMatchCount = count
                record(.discovery, matches: count)
            }
            guard matches.count == 1 else { return }
            let candidate = matches[0]
            control = candidate
            attached = true
            generation += 1
            candidate.addTarget(self, action: #selector(valueChanged(_:)), for: .valueChanged)
            record(.attached, matches: 1)
            sampleNextTurn()
        }

        @objc private func valueChanged(_ sender: UISegmentedControl) {
            guard sender === control else { return }
            record(.nativeChanged)
            sampleNextTurn()
        }

        private func sampleNextTurn() {
            let expectedGeneration = generation
            DispatchQueue.main.async { [weak self] in
                guard let self, !self.invalidated, self.generation == expectedGeneration,
                      self.control != nil else { return }
                self.record(.nextTurn)
            }
        }

        func detach() {
            guard attached else { return }
            record(.detached)
            control?.removeTarget(self, action: #selector(valueChanged(_:)), for: .valueChanged)
            self.control = nil
            attached = false
            generation += 1
            attempts = 0
            lastMatchCount = nil
        }

        func invalidate() {
            invalidated = true
            detach()
        }

        private func record(_ event: MarkerPickerTrace.Event, matches: Int = -1) {
            guard let usage else { return }
            let native: Int
            if let control {
                native = (-1...1).contains(control.selectedSegmentIndex) ? control.selectedSegmentIndex : 2
            } else { native = -2 }
            MarkerPickerTrace.record(probe: probe, generation: generation, event: event,
                                     native: native, usage: usage == .moving ? "moving" : "held",
                                     matches: matches)
        }
    }
}

/// Bounded, non-observable, synthetic values only. No SwiftUI state publication.
@MainActor
private enum MarkerPickerTrace {
    enum Event: String, Codable, Sendable {
        case swiftuiInitial = "swiftui_initial", swiftuiChanged = "swiftui_changed"
        case discovery, attached, nativeChanged = "native_changed", nextTurn = "next_turn", detached
    }
    struct Row: Codable, Sendable {
        let sequence: Int
        let probe: Int
        let generation: Int
        let event: Event
        let native: Int
        let usage: String
        let matches: Int
        let milliseconds: Int
    }
    private static let allowed = ["marker_paged", "marker_active", "marker_idle"]
    private static let journey = ProcessInfo.processInfo.environment["ELSEPIN_MARKER_PROBE_JOURNEY"] ?? ""
    static var enabled: Bool { allowed.contains(journey) }
    private static let started = ProcessInfo.processInfo.systemUptime
    private static let writer = DispatchQueue(label: "elsepin.validation.marker.trace", qos: .utility)
    private static var rows: [Row] = []
    private static var probes = 0

    static func nextProbe() -> Int { probes += 1; return probes }
    static func record(probe: Int, generation: Int, event: Event, native: Int, usage: String, matches: Int) {
        guard enabled, rows.count < 80 else { return }
        rows.append(Row(sequence: rows.count + 1, probe: probe, generation: generation,
                        event: event, native: native, usage: usage, matches: matches,
                        milliseconds: Int((ProcessInfo.processInfo.systemUptime - started) * 1_000)))
        let snapshot = rows
        let file = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("marker-probe-\(journey).json")
        // Disk/encoding work is outside native callbacks; FIFO snapshots preserve
        // event order. No polling or periodic logging. Diagnostics are best effort.
        writer.async {
            guard let data = try? JSONEncoder().encode(snapshot) else { return }
            try? FileManager.default.createDirectory(at: file.deletingLastPathComponent(),
                                                     withIntermediateDirectories: true)
            try? data.write(to: file, options: .atomic)
        }
    }
}
