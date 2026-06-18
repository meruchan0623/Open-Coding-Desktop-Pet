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
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let data = try encoder.encode(records)
        try FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        try data.write(to: url, options: .atomic)
    }
}
