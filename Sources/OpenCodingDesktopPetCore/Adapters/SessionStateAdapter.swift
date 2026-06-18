import Foundation

@MainActor
public protocol SessionStateAdapter: AnyObject {
    var id: String { get }
    var snapshots: AsyncStream<NormalizedSessionSnapshot> { get }
    var diagnostics: AsyncStream<CodexStatusDiagnostic> { get }

    func start() async throws
    func stop() async
}

public extension SessionStateAdapter {
    var diagnostics: AsyncStream<CodexStatusDiagnostic> {
        AsyncStream { continuation in
            continuation.finish()
        }
    }
}
