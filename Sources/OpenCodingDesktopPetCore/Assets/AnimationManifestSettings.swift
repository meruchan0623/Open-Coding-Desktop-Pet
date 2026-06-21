import Foundation

public struct AnimationManifestSettingsRow: Equatable, Identifiable, Sendable {
    public var state: NormalizedPetState
    public var displayStateName: String
    public var type: AnimationKind
    public var file: String
    public var fps: Double
    public var loopMode: LoopMode
    public var crossfadeDurationMs: Int
    public var scaleMode: ScaleMode
    public var columns: Int
    public var rows: Int
    public var cellWidth: Int
    public var cellHeight: Int
    public var sourceDescription: String
    public var isFallback: Bool

    public init(
        state: NormalizedPetState,
        displayStateName: String,
        type: AnimationKind,
        file: String,
        fps: Double,
        loopMode: LoopMode,
        crossfadeDurationMs: Int,
        scaleMode: ScaleMode,
        columns: Int,
        rows: Int,
        cellWidth: Int,
        cellHeight: Int,
        sourceDescription: String,
        isFallback: Bool
    ) {
        self.state = state
        self.displayStateName = displayStateName
        self.type = type
        self.file = file
        self.fps = fps
        self.loopMode = loopMode
        self.crossfadeDurationMs = crossfadeDurationMs
        self.scaleMode = scaleMode
        self.columns = columns
        self.rows = rows
        self.cellWidth = cellWidth
        self.cellHeight = cellHeight
        self.sourceDescription = sourceDescription
        self.isFallback = isFallback
    }

    public var id: String { state.rawValue }

    public var animationManifest: AnimationManifest {
        AnimationManifest(
            type: type,
            file: file.isEmpty ? nil : file,
            fps: fps,
            loopMode: loopMode,
            crossfadeDurationMs: crossfadeDurationMs,
            scaleMode: scaleMode,
            columns: columns,
            rows: rows,
            cellWidth: cellWidth,
            cellHeight: cellHeight,
            state: state
        )
    }
}

public struct AnimationManifestSettingsBuilder {
    public init() {}

    public func rows(for package: PetPackage) -> [AnimationManifestSettingsRow] {
        let fallbackFile = package.codexSpritesheetURL?.lastPathComponent ?? ""
        return NormalizedPetState.allCases.map { state in
            if let manifest = package.animations[state] {
                return row(for: state, manifest: manifest, package: package)
            }

            if package.codexSpritesheetURL != nil {
                return AnimationManifestSettingsRow(
                    state: state,
                    displayStateName: displayStateName(for: state),
                    type: .spritesheet,
                    file: fallbackFile,
                    fps: 30,
                    loopMode: .loop,
                    crossfadeDurationMs: 240,
                    scaleMode: .fit,
                    columns: 8,
                    rows: 9,
                    cellWidth: 192,
                    cellHeight: 208,
                    sourceDescription: "Codex spritesheet fallback",
                    isFallback: true
                )
            }

            return AnimationManifestSettingsRow(
                state: state,
                displayStateName: displayStateName(for: state),
                type: .placeholder,
                file: "",
                fps: 30,
                loopMode: .loop,
                crossfadeDurationMs: 240,
                scaleMode: .fit,
                columns: 8,
                rows: 9,
                cellWidth: 192,
                cellHeight: 208,
                sourceDescription: "No state-specific manifest",
                isFallback: false
            )
        }
    }

    private func row(
        for state: NormalizedPetState,
        manifest: AnimationManifest,
        package: PetPackage
    ) -> AnimationManifestSettingsRow {
        AnimationManifestSettingsRow(
            state: state,
            displayStateName: displayStateName(for: state),
            type: manifest.type,
            file: manifest.file ?? "",
            fps: manifest.fps ?? 30,
            loopMode: manifest.loopMode ?? .loop,
            crossfadeDurationMs: manifest.crossfadeDurationMs ?? 240,
            scaleMode: manifest.scaleMode ?? .fit,
            columns: manifest.columns ?? 8,
            rows: manifest.rows ?? 9,
            cellWidth: manifest.cellWidth ?? 192,
            cellHeight: manifest.cellHeight ?? 208,
            sourceDescription: sourceDescription(for: state, manifest: manifest, package: package),
            isFallback: false
        )
    }

    private func sourceDescription(
        for state: NormalizedPetState,
        manifest: AnimationManifest,
        package: PetPackage
    ) -> String {
        if manifest.type == .spritesheet {
            if manifest.file == nil {
                return "State manifest missing file"
            }
            return "State manifest"
        }
        if manifest.file == nil {
            return "State manifest"
        }
        if package.rootURL != nil && manifest.file?.hasPrefix("animations/") == true {
            return "State manifest"
        }
        return "State manifest"
    }

    private func displayStateName(for state: NormalizedPetState) -> String {
        state.rawValue
    }
}
