import Foundation

public struct ParityVerificationRecord: Codable, Equatable, Sendable {
    public var date: Date
    public var scenario: String
    public var expectedState: NormalizedPetState
    public var observedState: NormalizedPetState
    public var notes: String
}

public enum ParityArtifactWriter {
    public static func write(
        _ records: [ParityVerificationRecord],
        to url: URL
    ) throws {
        let data = try JSONEncoder().encode(records)
        try FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        try data.write(to: url)
    }
}
