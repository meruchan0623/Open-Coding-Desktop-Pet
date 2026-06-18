import Foundation

public struct AssetQualityReport: Codable, Equatable, Sendable {
    public var state: String
    public var loopSeamScore: Double
    public var alphaCoverage: Double
    public var greenSpillScore: Double
    public var frameCount: Int
    public var fps: Double
    public var warnings: [String]

    public init(
        state: String,
        loopSeamScore: Double,
        alphaCoverage: Double,
        greenSpillScore: Double,
        frameCount: Int,
        fps: Double,
        warnings: [String]
    ) {
        self.state = state
        self.loopSeamScore = loopSeamScore
        self.alphaCoverage = alphaCoverage
        self.greenSpillScore = greenSpillScore
        self.frameCount = frameCount
        self.fps = fps
        self.warnings = warnings
    }
}
