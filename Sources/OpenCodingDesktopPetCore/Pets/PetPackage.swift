import Foundation

public enum AnimationKind: String, Codable, Sendable {
    case spritesheet
    case frameSequence = "frame-sequence"
    case videoLoop = "video-loop"
    case placeholder
}

public enum LoopMode: String, Codable, Sendable {
    case loop
    case crossfade
    case pingPong
    case holdLastFrame
}

public enum ScaleMode: String, Codable, Sendable {
    case fit
    case fill
    case center
}

public struct AnimationManifest: Codable, Equatable, Sendable {
    public var type: AnimationKind
    public var file: String?
    public var fps: Double?
    public var loopMode: LoopMode?
    public var crossfadeDurationMs: Int?
    public var scaleMode: ScaleMode?
    public var columns: Int?
    public var rows: Int?
    public var cellWidth: Int?
    public var cellHeight: Int?
    public var state: NormalizedPetState?

    public init(
        type: AnimationKind,
        file: String? = nil,
        fps: Double? = nil,
        loopMode: LoopMode? = nil,
        crossfadeDurationMs: Int? = nil,
        scaleMode: ScaleMode? = nil,
        columns: Int? = nil,
        rows: Int? = nil,
        cellWidth: Int? = nil,
        cellHeight: Int? = nil,
        state: NormalizedPetState? = nil
    ) {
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
        self.state = state
    }
}

public struct PetPackage: Equatable, Sendable {
    public var id: String
    public var displayName: String
    public var description: String
    public var rootURL: URL?
    public var codexSpritesheetURL: URL?
    public var animations: [NormalizedPetState: AnimationManifest]

    public init(
        id: String,
        displayName: String,
        description: String,
        rootURL: URL? = nil,
        codexSpritesheetURL: URL? = nil,
        animations: [NormalizedPetState: AnimationManifest] = [:]
    ) {
        self.id = id
        self.displayName = displayName
        self.description = description
        self.rootURL = rootURL
        self.codexSpritesheetURL = codexSpritesheetURL
        self.animations = animations
    }

    public static let placeholder = PetPackage(
        id: "placeholder",
        displayName: "Open Coding Pet",
        description: "Generated placeholder pet.",
        animations: [.idle: AnimationManifest(type: .placeholder)]
    )
}
