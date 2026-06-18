import Foundation

public struct AssetPackageWriter {
    public init() {}

    public func writeAnimationManifest(
        packageURL: URL,
        state: NormalizedPetState,
        frameDirectory: String,
        fps: Double
    ) throws {
        let stateDirectory = packageURL
            .appendingPathComponent("animations", isDirectory: true)
            .appendingPathComponent(directoryName(for: state), isDirectory: true)
        try FileManager.default.createDirectory(at: stateDirectory, withIntermediateDirectories: true)
        let manifest = AnimationManifest(
            type: .frameSequence,
            file: frameDirectory,
            fps: fps,
            loopMode: .loop,
            scaleMode: .fit,
            state: state
        )
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let data = try encoder.encode(manifest)
        try data.write(to: stateDirectory.appendingPathComponent("animation.json"), options: .atomic)
    }

    private func directoryName(for state: NormalizedPetState) -> String {
        switch state {
        case .draggingLeft:
            return "dragging-left"
        case .draggingRight:
            return "dragging-right"
        default:
            return state.rawValue
        }
    }
}
