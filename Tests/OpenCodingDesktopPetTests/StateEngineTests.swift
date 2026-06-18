import Foundation
import Testing
@testable import OpenCodingDesktopPetCore

@Suite("StateEngine")
struct StateEngineTests {
    @Test("waiting outranks failed, review, running, and idle")
    func priorityResolution() {
        let now = Date(timeIntervalSince1970: 1_000)
        let engine = StateEngine()
        let snapshots = [
            snapshot("running", .running, now),
            snapshot("review", .review, now),
            snapshot("failed", .failed, now),
            snapshot("waiting", .waiting, now)
        ]

        #expect(engine.resolve(snapshots: snapshots, now: now) == .waiting)
    }

    @Test("dragging state overrides session state")
    func draggingOverride() {
        let now = Date(timeIntervalSince1970: 1_000)
        let engine = StateEngine()
        let snapshots = [snapshot("waiting", .waiting, now)]

        #expect(engine.resolve(snapshots: snapshots, now: now, dragState: .draggingLeft) == .draggingLeft)
    }

    @Test("running remains active inside activity window")
    func runningHold() {
        let now = Date(timeIntervalSince1970: 1_000)
        let engine = StateEngine(holdPolicy: StateHoldPolicy(runningActivityWindow: 180))

        #expect(
            engine.resolve(
                snapshots: [snapshot("running", .running, now.addingTimeInterval(-120))],
                now: now
            ) == .running
        )
    }

    @Test("expired running falls back to idle")
    func expiredRunning() {
        let now = Date(timeIntervalSince1970: 1_000)
        let engine = StateEngine(holdPolicy: StateHoldPolicy(runningActivityWindow: 10))

        #expect(
            engine.resolve(
                snapshots: [snapshot("running", .running, now.addingTimeInterval(-20))],
                now: now
            ) == .idle
        )
    }

    @Test("expressive states remain active briefly")
    func expressiveHold() {
        let now = Date(timeIntervalSince1970: 1_000)
        let engine = StateEngine(holdPolicy: StateHoldPolicy(expressiveHoldDuration: 2))

        #expect(
            engine.resolve(
                snapshots: [snapshot("waving", .waving, now.addingTimeInterval(-1))],
                now: now
            ) == .waving
        )
        #expect(
            engine.resolve(
                snapshots: [snapshot("jumping", .jumping, now.addingTimeInterval(-3))],
                now: now
            ) == .idle
        )
    }

    private func snapshot(_ id: String, _ state: NormalizedPetState, _ date: Date) -> NormalizedSessionSnapshot {
        NormalizedSessionSnapshot(id: id, title: id, state: state, updatedAt: date)
    }
}
