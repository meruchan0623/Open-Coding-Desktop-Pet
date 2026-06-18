import Foundation

public struct InteractionPolicyEngine {
    public init() {}

    public func resolve(event: InteractionEvent) -> PetAction {
        let visualState: NormalizedPetState
        switch event.phase {
        case .failed:
            visualState = .failed
        case .finished:
            visualState = event.activity == .success ? .jumping : .idle
        case .started, .updated:
            visualState = event.activity == .blocked ? .waiting : .running
        }

        return PetAction(
            visualState: visualState,
            semanticActivity: event.activity,
            message: event.commandSummary
        )
    }
}
