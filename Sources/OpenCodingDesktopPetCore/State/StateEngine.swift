import Foundation

public struct StateHoldPolicy: Equatable, Sendable {
    public var runningActivityWindow: TimeInterval
    public var failedHoldDuration: TimeInterval
    public var reviewHoldDuration: TimeInterval
    public var waitingHoldDuration: TimeInterval
    public var expressiveHoldDuration: TimeInterval

    public init(
        runningActivityWindow: TimeInterval = 180,
        failedHoldDuration: TimeInterval = 600,
        reviewHoldDuration: TimeInterval = 7 * 24 * 60 * 60,
        waitingHoldDuration: TimeInterval = 24 * 60 * 60,
        expressiveHoldDuration: TimeInterval = 2
    ) {
        self.runningActivityWindow = runningActivityWindow
        self.failedHoldDuration = failedHoldDuration
        self.reviewHoldDuration = reviewHoldDuration
        self.waitingHoldDuration = waitingHoldDuration
        self.expressiveHoldDuration = expressiveHoldDuration
    }
}

public final class StateEngine {
    private let holdPolicy: StateHoldPolicy

    public init(holdPolicy: StateHoldPolicy = StateHoldPolicy()) {
        self.holdPolicy = holdPolicy
    }

    public func resolve(
        snapshots: [NormalizedSessionSnapshot],
        now: Date,
        dragState: NormalizedPetState? = nil
    ) -> NormalizedPetState {
        if dragState == .draggingLeft || dragState == .draggingRight {
            return dragState!
        }

        return snapshots
            .filter { isStillRelevant($0, now: now) }
            .map(\.state)
            .max { $0.priority < $1.priority } ?? .idle
    }

    private func isStillRelevant(_ snapshot: NormalizedSessionSnapshot, now: Date) -> Bool {
        let age = now.timeIntervalSince(snapshot.updatedAt)
        switch snapshot.state {
        case .draggingLeft, .draggingRight:
            return true
        case .waiting:
            return age <= holdPolicy.waitingHoldDuration
        case .failed:
            return age <= holdPolicy.failedHoldDuration
        case .review:
            return age <= holdPolicy.reviewHoldDuration
        case .running:
            return age <= holdPolicy.runningActivityWindow
        case .waving, .jumping:
            return age <= holdPolicy.expressiveHoldDuration
        case .idle:
            return false
        }
    }
}
