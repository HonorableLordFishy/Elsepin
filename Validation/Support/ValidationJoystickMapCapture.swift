#if !ELSEPIN_UI_TESTING || !targetEnvironment(simulator)
#error("This diagnostic is for the disposable simulator only")
#endif
import Darwin
import SwiftUI

@MainActor final class ValidationJoystickMapCapture {
    static let shared = ValidationJoystickMapCapture()
    private var speed = 0
    private var distance = 0.0
    private var following = false
    private var window: SampleWindow?
    private var pendingAcknowledgement: Double?
    private(set) var report = "pending"

    private struct SampleWindow {
        let start: Double
        let cpu: Int64
        let peakRSS: Int64
        let magnitude: Double
        let distance: Double
        let following: Bool
        var markers = 0, interpolations = 0, cameras = 0, recenters = 0
        var lanes: [Lane: [Double]] = [:]
        var calls: [Call] = []
    }

    enum Lane: String, CaseIterable {
        case timerOverrun = "timer_overrun"
        case preAdapter = "pre_adapter"
        case acknowledgementToActor = "ack_to_actor"
        case actorHandling = "actor_handling"
        case acknowledgementToMarker = "ack_to_marker"
        case markerHandler = "marker_handler"
        case cameraHandler = "camera_handler"
    }

    private struct Call {
        let sent: Double
        let acknowledged: Double
    }

    func arm(_ speed: Int) {
        self.speed = speed
        window = nil
        pendingAcknowledgement = nil
        report = "pending"
    }

    func camera(distance: Double, following: Bool) {
        guard distance.isFinite, distance > 0 else { return }
        self.distance = distance
        self.following = following
    }

    func begin(magnitude: Double) {
        guard speed > 0, window == nil, report == "pending", let usage = processUsage() else { return }
        window = SampleWindow(start: ProcessInfo.processInfo.systemUptime, cpu: usage.cpu,
                              peakRSS: usage.rss, magnitude: magnitude, distance: distance, following: following)
    }

    func marker(interpolated: Bool) {
        window?.markers += 1
        if interpolated { window?.interpolations += 1 }
    }
    func cameraCallback() { window?.cameras += 1 }
    func recenter() { window?.recenters += 1 }

    func start() -> Double? { window == nil ? nil : ProcessInfo.processInfo.systemUptime }

    func observe(_ lane: Lane, seconds: Double) {
        guard seconds.isFinite, (0...30).contains(seconds), window != nil,
              (window?.lanes[lane]?.count ?? 0) < 128 else { return }
        window?.lanes[lane, default: []].append(seconds * 1000)
    }

    func receivedAcknowledgement(_ acceptedAt: Double, onActorAt: Double) {
        guard window != nil else { return }
        pendingAcknowledgement = acceptedAt
        observe(.acknowledgementToActor, seconds: onActorAt - acceptedAt)
    }

    func markerStarted(at now: Double) {
        guard let accepted = pendingAcknowledgement else { return }
        pendingAcknowledgement = nil
        observe(.acknowledgementToMarker, seconds: now - accepted)
    }

    func returnedToWorker(sentAt: Double, acknowledgedAt: Double) {
        guard let count = window?.calls.count, count < 128 else { return }
        window?.calls.append(Call(sent: sentAt, acknowledged: acknowledgedAt))
    }

    func end() {
        guard var sample = window else { return }
        window = nil
        pendingAcknowledgement = nil
        let end = ProcessInfo.processInfo.systemUptime
        guard let usage = processUsage(), usage.cpu >= sample.cpu else {
            report = "Missing process observation"
            return
        }
        let writes = LocationEngine.confirmedPlaybackWrites().filter {
            $0.startedAt >= sample.start && $0.confirmedAt <= end
        }
        guard let first = writes.first, let last = writes.last, writes.count >= 2,
              last.startedAt > first.startedAt, last.confirmedAt > first.confirmedAt else {
            report = "Insufficient adapter confirmations"
            return
        }
        let a = RoutePoint(latitude: first.latitude, longitude: first.longitude)
        let b = RoutePoint(latitude: last.latitude, longitude: last.longitude)
        let dispatch = zip(writes, writes.dropFirst()).map { prior, next in next.startedAt - prior.startedAt }
        let latencies = writes.map { $0.confirmedAt - $0.startedAt }
        let pathDistance = zip(writes, writes.dropFirst()).reduce(0.0) { total, pair in
            let start = RoutePoint(latitude: pair.0.latitude, longitude: pair.0.longitude)
            let finish = RoutePoint(latitude: pair.1.latitude, longitude: pair.1.longitude)
            return total + start.distance(to: finish)
        }
        for write in writes {
            if let call = sample.calls.first(where: { $0.acknowledged == write.confirmedAt }),
               write.startedAt >= call.sent {
                sample.lanes[.preAdapter, default: []].append((write.startedAt - call.sent) * 1000)
            }
        }
        var values: [String: Double] = [
            "target_mph": Double(speed), "accepted_mph": a.distance(to: b) / (last.startedAt - first.startedAt) / 0.44704,
            "accepted_path_mph": pathDistance / (last.startedAt - first.startedAt) / 0.44704,
            "accepted": Double(writes.count), "accepted_per_s": Double(writes.count - 1) / (last.confirmedAt - first.confirmedAt),
            "median_dispatch_ms": median(dispatch) * 1000, "median_adapter_ms": median(latencies) * 1000,
            "max_dispatch_ms": (dispatch.max() ?? 0) * 1000, "max_adapter_ms": (latencies.max() ?? 0) * 1000,
            "elapsed_ms": (end - sample.start) * 1000, "stick_magnitude": sample.magnitude,
            "marker_inputs": Double(sample.markers), "interpolations_requested": Double(sample.interpolations),
            "camera_callbacks": Double(sample.cameras), "recenters_requested": Double(sample.recenters),
            "camera_start_m": sample.distance, "camera_end_m": distance,
            "follow_start": sample.following ? 1 : 0, "follow_end": following ? 1 : 0,
            "cpu_us": Double(usage.cpu - sample.cpu),
            "peak_rss_start_bytes": Double(sample.peakRSS), "peak_rss_end_bytes": Double(usage.rss),
        ]
        for lane in Lane.allCases {
            let samples = sample.lanes[lane] ?? []
            values[lane.rawValue + "_n"] = Double(samples.count)
            values[lane.rawValue + "_median_ms"] = samples.isEmpty ? 0 : median(samples)
            values[lane.rawValue + "_max_ms"] = samples.max() ?? 0
            values[lane.rawValue + "_total_ms"] = samples.reduce(0, +)
        }
        if let bytes = try? JSONSerialization.data(withJSONObject: values, options: [.sortedKeys]) {
            report = String(decoding: bytes, as: UTF8.self)
        }
    }

    private func processUsage() -> (cpu: Int64, rss: Int64)? {
        var stat = rusage()
        guard getrusage(RUSAGE_SELF, &stat) == 0, stat.ru_maxrss > 0 else { return nil }
        let cpu = (Int64(stat.ru_utime.tv_sec) + Int64(stat.ru_stime.tv_sec)) * 1_000_000
            + Int64(stat.ru_utime.tv_usec) + Int64(stat.ru_stime.tv_usec)
        return (cpu, Int64(stat.ru_maxrss))
    }

    private func median(_ values: [Double]) -> Double {
        let sorted = values.sorted()
        let middle = sorted.count / 2
        return sorted.count.isMultiple(of: 2) ? (sorted[middle - 1] + sorted[middle]) / 2 : sorted[middle]
    }
}

struct ValidationJoystickMapCaptureControls: View {
    let distance: Int
    let configure: (Int) -> Bool
    @State private var target = 0
    @State private var report = "pending"

    var body: some View {
        VStack {
            HStack {
                ForEach([3, 85, 200], id: \.self) { mph in
                    Button {
                        guard configure(mph) else { return }
                        ValidationJoystickMapCapture.shared.arm(mph)
                        target = mph
                        report = "pending"
                    } label: { Text("\(mph)").frame(minWidth: 44, minHeight: 44) }
                    .accessibilityIdentifier("validation.capture.\(mph)")
                }
                Button { report = ValidationJoystickMapCapture.shared.report } label: {
                    Text("Read").frame(minWidth: 44, minHeight: 44)
                }.accessibilityIdentifier("validation.capture.read")
            }
            Text("\(target),\(distance)").accessibilityIdentifier("validation.capture.ready")
            Text("Trial report").accessibilityLabel(report).accessibilityIdentifier("validation.capture.report")
        }
        .font(.caption).padding(6).background(.background, in: RoundedRectangle(cornerRadius: 12))
    }
}
