import Foundation

@MainActor
public final class InteractionEventBus {
    public let events: AsyncStream<InteractionEvent>
    private let continuation: AsyncStream<InteractionEvent>.Continuation

    public init() {
        let stream = AsyncStream.makeStream(of: InteractionEvent.self)
        self.events = stream.stream
        self.continuation = stream.continuation
    }

    public func publish(_ event: InteractionEvent) {
        continuation.yield(event)
    }
}
