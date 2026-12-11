import Foundation
import XCTest
@testable import SessionPresentation

final class SessionLifetimeTests: XCTestCase {
    private var defaults: UserDefaults!
    private var suite: String!

    override func setUp() {
        suite = "SessionLifetimeTests.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suite)!
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suite)
    }

    func testReadsLegacyUnfinishedMarkerWithoutTreatingItAsAnActiveProcess() {
        defaults.set(true, forKey: "locus.unfinishedSession")
        let lifetime = SessionLifetime(defaults: defaults)
        XCTAssertTrue(lifetime.previousLocationMayRemain)
        XCTAssertTrue(lifetime.acceptsCommands)
    }

    func testTerminationClosesCommandGateOnceWithoutClaimingClearSucceeded() {
        let lifetime = SessionLifetime(defaults: defaults)
        lifetime.locationMayRemain()
        XCTAssertTrue(lifetime.beginTermination())
        XCTAssertFalse(lifetime.beginTermination())
        XCTAssertFalse(lifetime.acceptsCommands)
        XCTAssertTrue(lifetime.previousLocationMayRemain)
    }

    func testOnlyExplicitStopRevokesWritesAndClearRemovesEvidence() {
        let lifetime = SessionLifetime(defaults: defaults)
        let original = lifetime.beginWrites()
        lifetime.locationMayRemain()
        lifetime.requestStop()
        XCTAssertFalse(lifetime.acceptsWrite(original))
        XCTAssertTrue(SessionLifetime(defaults: defaults).stopPending)
        XCTAssertTrue(lifetime.previousLocationMayRemain)
        lifetime.locationCleared()
        XCTAssertFalse(lifetime.previousLocationMayRemain)
        XCTAssertFalse(lifetime.stopPending)
        XCTAssertFalse(lifetime.acceptsWrite(original))
        let replacement = lifetime.beginWrites()
        XCTAssertTrue(lifetime.acceptsWrite(replacement))
        XCTAssertFalse(lifetime.acceptsWrite(original))
    }

    func testExpiredFirstWriteCannotEnterSerializedWriter() {
        let lifetime = SessionLifetime(defaults: defaults)
        let expired = lifetime.beginWrites(deadline: ProcessInfo.processInfo.systemUptime - 1)
        XCTAssertFalse(lifetime.acceptsWrite(expired))
        XCTAssertFalse(lifetime.admitWrite(expired))

        let current = lifetime.beginWrites(deadline: ProcessInfo.processInfo.systemUptime + 60)
        lifetime.revokeWrites(expired)
        XCTAssertFalse(lifetime.admitWrite(expired))
        XCTAssertTrue(lifetime.admitWrite(current))
        XCTAssertTrue(lifetime.acceptsWrite(current))
        lifetime.revokeWrites(current)
        XCTAssertFalse(lifetime.admitWrite(current))
    }

    func testStopRevokesOutstandingWriteAndOnlyNewestClearCanEnterQueue() {
        let lifetime = SessionLifetime(defaults: defaults)
        let write = lifetime.beginWrites()
        XCTAssertTrue(lifetime.admitWrite(write))
        XCTAssertTrue(lifetime.locationMayRemain())

        let firstStop = lifetime.requestStop()
        XCTAssertFalse(lifetime.acceptsWrite(write))
        XCTAssertFalse(lifetime.admitWrite(write))
        XCTAssertTrue(lifetime.acceptsClear(firstStop))

        let retry = lifetime.requestStop()
        XCTAssertFalse(lifetime.acceptsClear(firstStop))
        XCTAssertTrue(lifetime.acceptsClear(retry))

        let fresh = lifetime.beginWrites()
        XCTAssertFalse(lifetime.acceptsClear(retry))
        XCTAssertFalse(lifetime.admitWrite(write))
        XCTAssertTrue(lifetime.admitWrite(fresh))
        XCTAssertTrue(lifetime.previousLocationMayRemain)
    }

    func testRelaunchedStoppedSessionRetainsEvidenceWithoutAuthorizingOldTokens() {
        let original = SessionLifetime(defaults: defaults)
        let write = original.beginWrites()
        XCTAssertTrue(original.locationMayRemain())
        let clear = original.requestStop()

        let relaunched = SessionLifetime(defaults: defaults)
        XCTAssertTrue(relaunched.stopPending)
        XCTAssertTrue(relaunched.previousLocationMayRemain)
        XCTAssertFalse(relaunched.admitWrite(write))
        XCTAssertFalse(relaunched.acceptsClear(clear))

        let retry = relaunched.requestStop()
        XCTAssertTrue(relaunched.acceptsClear(retry))
        relaunched.locationCleared()
        let afterClear = SessionLifetime(defaults: defaults)
        XCTAssertFalse(afterClear.stopPending)
        XCTAssertFalse(afterClear.previousLocationMayRemain)
    }

    func testTerminationPreservesLastAcceptedPointWithoutAuthorizingClear() {
        let lifetime = SessionLifetime(defaults: defaults)
        let token = lifetime.beginWrites()
        let accepted = LastAcceptedLocation(point: RoutePoint(latitude: 34, longitude: -118), acceptedAt: Date())
        accepted.save(in: defaults)
        lifetime.locationMayRemain()
        XCTAssertTrue(lifetime.beginTermination())
        XCTAssertFalse(lifetime.acceptsWrite(token))
        XCTAssertTrue(lifetime.previousLocationMayRemain)
        XCTAssertFalse(lifetime.stopPending)
        XCTAssertEqual(LastAcceptedLocation.load(from: defaults)?.point, accepted.point)
    }

    func testAbruptExitWithNoCallbackRetainsUnknownLocationOnNextLaunch() {
        let oldProcess = SessionLifetime(defaults: defaults)
        oldProcess.locationMayRemain()
        let newProcess = SessionLifetime(defaults: defaults)
        XCTAssertTrue(newProcess.previousLocationMayRemain)
        XCTAssertTrue(newProcess.acceptsCommands)
    }

    func testCleanExitDoesNotInventUnfinishedSession() {
        let lifetime = SessionLifetime(defaults: defaults)
        _ = lifetime.beginTermination()
        XCTAssertFalse(lifetime.previousLocationMayRemain)
        XCTAssertFalse(SessionLifetime(defaults: defaults).previousLocationMayRemain)
    }

    func testReadingEvidenceDoesNotCloseCommandGate() {
        let lifetime = SessionLifetime(defaults: defaults)
        lifetime.locationMayRemain()
        // Reading launch evidence is not a termination signal.
        for _ in 0..<10 { XCTAssertTrue(lifetime.previousLocationMayRemain) }
        XCTAssertTrue(lifetime.acceptsCommands)
        lifetime.locationCleared()
        XCTAssertFalse(SessionLifetime(defaults: defaults).previousLocationMayRemain)
    }

    func testNativeWriteMarkerSurvivesUnflushedDefaultsAndIsRemovedOnlyByClear() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let marker = folder.appendingPathComponent("location-may-remain")
        let lifetime = SessionLifetime(defaults: defaults, markerURL: marker)
        XCTAssertTrue(lifetime.locationMayRemain())
        defaults.removeObject(forKey: "locus.unfinishedSession") // simulate lost asynchronous preference write
        let restarted = SessionLifetime(defaults: defaults, markerURL: marker)
        XCTAssertTrue(restarted.previousLocationMayRemain)
        restarted.locationCleared()
        XCTAssertFalse(FileManager.default.fileExists(atPath: marker.path))
        XCTAssertFalse(SessionLifetime(defaults: defaults, markerURL: marker).previousLocationMayRemain)
    }

    func testNativeWriteMustNotProceedWhenRecoveryStateCannotBeSaved() throws {
        let path = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try Data([1]).write(to: path)
        defer { try? FileManager.default.removeItem(at: path) }
        let lifetime = SessionLifetime(defaults: defaults, markerURL: path.appendingPathComponent("impossible"))
        XCTAssertFalse(lifetime.locationMayRemain())
        XCTAssertTrue(lifetime.previousLocationMayRemain)
    }

    func testDefaultsObserversCanReadTheCommandGateDuringEvidenceWrites() {
        let defaults = ObservedSessionDefaults(suiteName: suite)!
        let lifetime = SessionLifetime(defaults: defaults)
        let gateRead = DispatchSemaphore(value: 0)
        var mutations: [String] = []
        defaults.beforeMutation = { key, _ in
            mutations.append(key)
            DispatchQueue.global().async {
                _ = lifetime.stopPending
                gateRead.signal()
            }
            XCTAssertEqual(gateRead.wait(timeout: .now() + 2), .success)
        }

        XCTAssertTrue(lifetime.locationMayRemain())
        lifetime.requestStop()
        _ = lifetime.beginWrites()
        lifetime.locationCleared()

        XCTAssertEqual(mutations, [
            "locus.unfinishedSession", "elsepin.explicitStopPending",
            "elsepin.explicitStopPending", "locus.unfinishedSession"
        ])
    }

    func testDelayedDefaultsWriteCannotRestoreEvidenceAfterClear() {
        let defaults = ObservedSessionDefaults(suiteName: suite)!
        let lifetime = SessionLifetime(defaults: defaults)
        let publishing = DispatchSemaphore(value: 0)
        let finish = DispatchSemaphore(value: 0)
        defaults.beforeMutation = { key, value in
            guard key == "locus.unfinishedSession", value == true else { return }
            publishing.signal()
            XCTAssertEqual(finish.wait(timeout: .now() + 2), .success)
        }

        let written = expectation(description: "route worker rewrites any stale preference")
        DispatchQueue.global().async {
            XCTAssertTrue(lifetime.locationMayRemain())
            written.fulfill()
        }
        XCTAssertEqual(publishing.wait(timeout: .now() + 2), .success)
        lifetime.locationCleared()
        finish.signal()
        wait(for: [written], timeout: 2)

        XCTAssertFalse(lifetime.previousLocationMayRemain)
        XCTAssertFalse(SessionLifetime(defaults: defaults).previousLocationMayRemain)
    }

    func testCommandQueuedBeforeShutdownCannotStartAfterGateCloses() {
        let lifetime = SessionLifetime(defaults: defaults)
        let queue = DispatchQueue(label: "session-lifetime-test")
        let finished = expectation(description: "queued command drained")
        queue.suspend()
        queue.async {
            XCTAssertFalse(lifetime.acceptsCommands, "A queued write must check the gate at execution time")
            finished.fulfill()
        }
        XCTAssertTrue(lifetime.beginTermination())
        queue.resume()
        wait(for: [finished], timeout: 2)
    }
}

private final class ObservedSessionDefaults: UserDefaults, @unchecked Sendable {
    var beforeMutation: ((String, Bool?) -> Void)?

    override func set(_ value: Bool, forKey defaultName: String) {
        beforeMutation?(defaultName, value)
        super.set(value, forKey: defaultName)
    }

    override func removeObject(forKey defaultName: String) {
        beforeMutation?(defaultName, nil)
        super.removeObject(forKey: defaultName)
    }
}
