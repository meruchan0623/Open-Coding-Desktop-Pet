import Foundation

@MainActor
public protocol SessionStateAdapter: AnyObject {
    var id: String { get }
    var snapshots: AsyncStream<NormalizedSessionSnapshot> { get }

    func start() async throws
    func stop() async
}
