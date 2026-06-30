import AppKit

public enum AppLanguage: String, Codable, CaseIterable, Sendable {
    case zhHans
    case en
}

public enum StatusBubblePlacement: String, Codable, CaseIterable, Sendable {
    case top
    case left
    case bottom
}

public enum PetHorizontalAlignment: String, Codable, CaseIterable, Sendable {
    case left
    case right
}

public struct CodableRect: Codable, Equatable, Sendable {
    public var x: Double
    public var y: Double
    public var width: Double
    public var height: Double

    public init(x: Double, y: Double, width: Double, height: Double) {
        self.x = x
        self.y = y
        self.width = width
        self.height = height
    }

    public init(_ rect: NSRect) {
        self.x = rect.origin.x
        self.y = rect.origin.y
        self.width = rect.size.width
        self.height = rect.size.height
    }

    public var nsRect: NSRect {
        NSRect(x: x, y: y, width: width, height: height)
    }
}

public struct OverlayPreferences: Codable, Equatable, Sendable {
    public var frame: CodableRect
    public var alwaysOnTop: Bool
    public var isClickThrough: Bool
    public var lockAspectRatio: Bool
    public var language: AppLanguage
    public var codexHomePath: String?
    public var claudeCodeHomePath: String?
    public var selectedPetID: String?
    public var showStatusBubble: Bool
    public var statusBubblePlacement: StatusBubblePlacement
    public var petHorizontalAlignment: PetHorizontalAlignment
    public var showResizeHandle: Bool
    public var isTaskPanelCollapsed: Bool
    public var petContentWidth: Double
    public var taskPanelScale: Double
    public var animationContentScale: Double
    public var enableShellIntegration: Bool
    public var pollIntervalSeconds: Double
    public var assetPromptPreferences: AssetPromptPreferences

    public struct AssetPromptPreferences: Codable, Equatable, Sendable {
        public var selectedKind: PetAssetPromptKind
        public var language: PetAssetPromptLanguage
        public var characterDescription: String
        public var styleGuide: String
        public var backgroundColor: String
        public var outputCanvas: String
        public var negativePrompt: String
        public var packagePath: String

        public static let `default` = AssetPromptPreferences(
            selectedKind: .atlasImageSequence,
            language: .en,
            characterDescription: "a compact coding desktop pet companion with a tiny laptop",
            styleGuide: "cute 3D chibi, clean silhouette, readable at small size",
            backgroundColor: "00FF00",
            outputCanvas: "square or portrait, centered full body",
            negativePrompt: "no text, no logos, no shadows, no reflections, no extra limbs, no cropped body",
            packagePath: "/absolute/path/to/pet-package"
        )

        public init(
            selectedKind: PetAssetPromptKind = .atlasImageSequence,
            language: PetAssetPromptLanguage = .en,
            characterDescription: String = "a compact coding desktop pet companion with a tiny laptop",
            styleGuide: String = "cute 3D chibi, clean silhouette, readable at small size",
            backgroundColor: String = "00FF00",
            outputCanvas: String = "square or portrait, centered full body",
            negativePrompt: String = "no text, no logos, no shadows, no reflections, no extra limbs, no cropped body",
            packagePath: String = "/absolute/path/to/pet-package"
        ) {
            self.selectedKind = selectedKind
            self.language = language
            self.characterDescription = characterDescription
            self.styleGuide = styleGuide
            self.backgroundColor = backgroundColor
            self.outputCanvas = outputCanvas
            self.negativePrompt = negativePrompt
            self.packagePath = packagePath
        }

        public var normalizedBackgroundColor: String {
            let value = backgroundColor
                .replacingOccurrences(of: "#", with: "")
                .trimmingCharacters(in: .whitespacesAndNewlines)
                .uppercased()

            return Self.isValidHexColor(value) ? value : "00FF00"
        }

        private static func isValidHexColor(_ value: String) -> Bool {
            guard value.count == 6 else { return false }
            let allowed = CharacterSet(charactersIn: "0123456789ABCDEF")
            return value.unicodeScalars.allSatisfy { allowed.contains($0) }
        }

        public var promptDraft: PetAssetPromptDraft {
            get {
                PetAssetPromptDraft(
                    selectedKind: selectedKind,
                    language: language,
                    characterDescription: characterDescription,
                    styleGuide: styleGuide,
                    backgroundColor: backgroundColor,
                    outputCanvas: outputCanvas,
                    negativePrompt: negativePrompt,
                    packagePath: packagePath
                )
            }
            set {
                selectedKind = newValue.selectedKind
                language = newValue.language
                characterDescription = newValue.characterDescription
                styleGuide = newValue.styleGuide
                backgroundColor = newValue.backgroundColor
                outputCanvas = newValue.outputCanvas
                negativePrompt = newValue.negativePrompt
                packagePath = newValue.packagePath
            }
        }

        public mutating func applyChineseMockPromptFields() {
            var draft = promptDraft
            draft.applyPromptFieldValues(from: .zhHansMock)
            promptDraft = draft
        }
    }

    public static let codexWindowAspectRatio: Double = 586.0 / 630.0
    public static let minimumLeftPlacementWidth: Double = 820
    public static let defaultPetContentWidth: Double = 212
    public static let minimumPetContentWidth: Double = 120
    public static let maximumPetContentWidth: Double = 420
    public static let defaultTaskPanelScale: Double = 0.82
    public static let minimumTaskPanelScale: Double = 0.60
    public static let maximumTaskPanelScale: Double = 1.40
    public static let defaultAnimationContentScale: Double = 1.20
    public static let minimumAnimationContentScale: Double = 0.75
    public static let maximumAnimationContentScale: Double = 2.50
    public static let defaultFrame = CodableRect(
        x: 240,
        y: 160,
        width: 586,
        height: 630
    )
        public static let `default` = OverlayPreferences(
            frame: defaultFrame,
            alwaysOnTop: true,
        isClickThrough: false,
        lockAspectRatio: false,
        language: .zhHans,
        codexHomePath: nil,
        selectedPetID: nil,
            showStatusBubble: true,
            statusBubblePlacement: .top,
            petHorizontalAlignment: .right,
            showResizeHandle: true,
            isTaskPanelCollapsed: false,
            petContentWidth: defaultPetContentWidth,
            taskPanelScale: defaultTaskPanelScale,
            animationContentScale: defaultAnimationContentScale,
            enableShellIntegration: true,
            pollIntervalSeconds: 0.5,
            assetPromptPreferences: .default
        )

    public init(
        frame: CodableRect = OverlayPreferences.defaultFrame,
        alwaysOnTop: Bool = true,
        isClickThrough: Bool = false,
        lockAspectRatio: Bool = false,
        language: AppLanguage = .zhHans,
        codexHomePath: String? = nil,
        claudeCodeHomePath: String? = nil,
        selectedPetID: String? = nil,
        showStatusBubble: Bool = true,
        statusBubblePlacement: StatusBubblePlacement = .top,
        petHorizontalAlignment: PetHorizontalAlignment = .right,
        showResizeHandle: Bool = true,
        isTaskPanelCollapsed: Bool = false,
        petContentWidth: Double = OverlayPreferences.defaultPetContentWidth,
        taskPanelScale: Double = OverlayPreferences.defaultTaskPanelScale,
        animationContentScale: Double = OverlayPreferences.defaultAnimationContentScale,
        enableShellIntegration: Bool = true,
        pollIntervalSeconds: Double = 0.5,
        assetPromptPreferences: AssetPromptPreferences = .default
    ) {
        self.frame = frame
        self.alwaysOnTop = alwaysOnTop
        self.isClickThrough = isClickThrough
        self.lockAspectRatio = lockAspectRatio
        self.language = language
        self.codexHomePath = codexHomePath
        self.claudeCodeHomePath = claudeCodeHomePath
        self.selectedPetID = selectedPetID
        self.showStatusBubble = showStatusBubble
        self.statusBubblePlacement = statusBubblePlacement
        self.petHorizontalAlignment = petHorizontalAlignment
        self.showResizeHandle = showResizeHandle
        self.isTaskPanelCollapsed = isTaskPanelCollapsed
        self.petContentWidth = Self.clampedPetContentWidth(petContentWidth)
        self.taskPanelScale = Self.clampedTaskPanelScale(taskPanelScale)
        self.animationContentScale = Self.clampedAnimationContentScale(animationContentScale)
        self.enableShellIntegration = enableShellIntegration
        self.pollIntervalSeconds = pollIntervalSeconds
        self.assetPromptPreferences = assetPromptPreferences
    }

    private enum CodingKeys: String, CodingKey {
        case frame
        case alwaysOnTop
        case isClickThrough
        case lockAspectRatio
        case language
        case codexHomePath
        case claudeCodeHomePath
        case selectedPetID
        case showStatusBubble
        case statusBubblePlacement
        case petHorizontalAlignment
        case showResizeHandle
        case isTaskPanelCollapsed
        case petContentWidth
        case taskPanelScale
        case animationContentScale
        case enableShellIntegration
        case pollIntervalSeconds
        case assetPromptPreferences
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let decodedFrame = try container.decodeIfPresent(CodableRect.self, forKey: .frame) ?? Self.defaultFrame
        let decodedPlacement = try container.decodeIfPresent(StatusBubblePlacement.self, forKey: .statusBubblePlacement) ?? .top
        let isLegacyNarrowBottomPlacement = decodedPlacement == .bottom && decodedFrame.width < Self.defaultFrame.width
        let normalizedPlacement = Self.normalizedTaskPanelPlacement(decodedPlacement, frame: decodedFrame)
        self.frame = Self.normalizedTaskPanelFrame(decodedFrame, placement: normalizedPlacement)
        self.alwaysOnTop = try container.decodeIfPresent(Bool.self, forKey: .alwaysOnTop) ?? true
        self.isClickThrough = try container.decodeIfPresent(Bool.self, forKey: .isClickThrough) ?? false
        self.lockAspectRatio = try container.decodeIfPresent(Bool.self, forKey: .lockAspectRatio) ?? true
        self.language = try container.decodeIfPresent(AppLanguage.self, forKey: .language) ?? .zhHans
        self.codexHomePath = try container.decodeIfPresent(String.self, forKey: .codexHomePath)
        self.claudeCodeHomePath = try container.decodeIfPresent(String.self, forKey: .claudeCodeHomePath)
        self.selectedPetID = try container.decodeIfPresent(String.self, forKey: .selectedPetID)
        self.showStatusBubble = try container.decodeIfPresent(Bool.self, forKey: .showStatusBubble) ?? true
        self.statusBubblePlacement = normalizedPlacement
        self.petHorizontalAlignment = try container.decodeIfPresent(
            PetHorizontalAlignment.self,
            forKey: .petHorizontalAlignment
        ) ?? .right
        self.showResizeHandle = try container.decodeIfPresent(Bool.self, forKey: .showResizeHandle) ?? true
        self.isTaskPanelCollapsed = try container.decodeIfPresent(Bool.self, forKey: .isTaskPanelCollapsed) ?? false
        self.petContentWidth = isLegacyNarrowBottomPlacement
            ? Self.defaultPetContentWidth
            : Self.clampedPetContentWidth(
                try container.decodeIfPresent(Double.self, forKey: .petContentWidth) ?? Self.defaultPetContentWidth
            )
        self.taskPanelScale = isLegacyNarrowBottomPlacement
            ? Self.defaultTaskPanelScale
            : Self.clampedTaskPanelScale(
                try container.decodeIfPresent(Double.self, forKey: .taskPanelScale) ?? Self.defaultTaskPanelScale
            )
        self.animationContentScale = Self.clampedAnimationContentScale(
            try container.decodeIfPresent(Double.self, forKey: .animationContentScale) ?? Self.defaultAnimationContentScale
        )
        self.enableShellIntegration = try container.decodeIfPresent(Bool.self, forKey: .enableShellIntegration) ?? true
        self.pollIntervalSeconds = try container.decodeIfPresent(Double.self, forKey: .pollIntervalSeconds) ?? 0.5
        self.assetPromptPreferences = try container.decodeIfPresent(
            AssetPromptPreferences.self,
            forKey: .assetPromptPreferences
        ) ?? .default
    }

    public static func clampedPetContentWidth(_ value: Double) -> Double {
        min(max(value, minimumPetContentWidth), maximumPetContentWidth)
    }

    public static func clampedTaskPanelScale(_ value: Double) -> Double {
        min(max(value, minimumTaskPanelScale), maximumTaskPanelScale)
    }

    public static func clampedAnimationContentScale(_ value: Double) -> Double {
        min(max(value, minimumAnimationContentScale), maximumAnimationContentScale)
    }

    public func resettingWindowLayout() -> OverlayPreferences {
        var next = self
        next.frame = Self.defaultFrame
        next.showStatusBubble = true
        next.statusBubblePlacement = .top
        next.petHorizontalAlignment = .right
        next.showResizeHandle = true
        next.isTaskPanelCollapsed = false
        next.petContentWidth = Self.defaultPetContentWidth
        next.taskPanelScale = Self.defaultTaskPanelScale
        next.animationContentScale = Self.defaultAnimationContentScale
        return next
    }

    private static func normalizedTaskPanelFrame(
        _ frame: CodableRect,
        placement: StatusBubblePlacement
    ) -> CodableRect {
        let isRunawayLegacyFrame = frame.width > 900 || frame.height > 900
        if isRunawayLegacyFrame {
            return CodableRect(
                x: frame.x,
                y: frame.y,
                width: Self.defaultFrame.width,
                height: Self.defaultFrame.height
            )
        }

        if placement == .left, frame.width < Self.minimumLeftPlacementWidth {
            return CodableRect(
                x: frame.x,
                y: frame.y,
                width: Self.minimumLeftPlacementWidth,
                height: max(frame.height, Self.defaultFrame.height)
            )
        }

        guard frame.width >= Self.defaultFrame.width, frame.height >= Self.defaultFrame.height else {
            return frame
        }
        return frame
    }

    private static func normalizedTaskPanelPlacement(
        _ placement: StatusBubblePlacement,
        frame: CodableRect
    ) -> StatusBubblePlacement {
        if placement == .left, frame.width < Self.minimumLeftPlacementWidth {
            return .top
        }
        if placement == .bottom, frame.width < Self.defaultFrame.width {
            return .top
        }
        return placement
    }
}
