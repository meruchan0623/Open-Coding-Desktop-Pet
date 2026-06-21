import Foundation

public struct InteractionPolicyEngine {
    public init() {}

    public func resolve(
        event: InteractionEvent,
        memoryOutcome: FailureMemoryOutcome = .none
    ) -> PetAction {
        if case .repeatedFailure(let entry) = memoryOutcome {
            return PetAction(
                visualState: .failed,
                semanticActivity: .blocked,
                message: "failed \(entry.repeatedCount)x: \(entry.commandSummary)"
            )
        }
        if case .recovered(let entry) = memoryOutcome {
            return PetAction(
                visualState: .jumping,
                semanticActivity: .success,
                message: "recovered after \(entry.repeatedCount)x: \(entry.commandSummary)"
            )
        }

        let visualState: NormalizedPetState
        let semanticActivity: SemanticActivity
        let messagePrefix: String?
        switch event.phase {
        case .failed:
            visualState = .failed
            semanticActivity = event.activity == .remoteRisk ? .remoteRisk : .debugging
            messagePrefix = "failed"
        case .finished:
            visualState = .jumping
            semanticActivity = .success
            messagePrefix = "completed"
        case .started, .updated:
            semanticActivity = event.activity
            switch event.activity {
            case .blocked:
                visualState = .waiting
            case .remoteRisk:
                visualState = .failed
            case .gitReviewing:
                visualState = .review
            case .success:
                visualState = .jumping
            default:
                visualState = .running
            }
            messagePrefix = nil
        }

        let message = [messagePrefix, event.commandSummary]
            .compactMap { $0 }
            .joined(separator: ": ")

        return PetAction(
            visualState: visualState,
            semanticActivity: semanticActivity,
            message: message.isEmpty ? nil : message
        )
    }
}
