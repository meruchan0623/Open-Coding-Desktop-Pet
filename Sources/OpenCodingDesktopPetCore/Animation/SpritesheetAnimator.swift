import AppKit
import QuartzCore

public enum SpritesheetAnimator {
    public static let codexGeometry = SpritesheetGeometry()

    public enum SpritesheetOrigin: Sendable {
        case topLeft
        case bottomLeft
    }

    public static func codexFrames(for state: NormalizedPetState) -> [SpritesheetFrame] {
        switch state {
        case .idle:
            return [
                .init(row: 0, column: 0, duration: 0.280),
                .init(row: 0, column: 1, duration: 0.110),
                .init(row: 0, column: 2, duration: 0.110),
                .init(row: 0, column: 3, duration: 0.140),
                .init(row: 0, column: 4, duration: 0.140),
                .init(row: 0, column: 5, duration: 0.320)
            ]
        case .running:
            return rowFrames(row: 7, count: 6, duration: 0.120, finalDuration: 0.220)
        case .waiting:
            return rowFrames(row: 6, count: 6, duration: 0.150, finalDuration: 0.260)
        case .failed:
            return rowFrames(row: 5, count: 8, duration: 0.140, finalDuration: 0.240)
        case .review:
            return rowFrames(row: 8, count: 6, duration: 0.150, finalDuration: 0.280)
        case .waving:
            return rowFrames(row: 3, count: 4, duration: 0.140, finalDuration: 0.240)
        case .jumping:
            return rowFrames(row: 4, count: 5, duration: 0.120, finalDuration: 0.220)
        case .draggingLeft:
            return rowFrames(row: 2, count: 8, duration: 0.120, finalDuration: 0.220)
        case .draggingRight:
            return rowFrames(row: 1, count: 8, duration: 0.120, finalDuration: 0.220)
        }
    }

    public static func frames(
        for state: NormalizedPetState,
        geometry: SpritesheetGeometry = codexGeometry
    ) -> [SpritesheetFrame] {
        let frames = codexFrames(for: state)
            .filter { $0.column < geometry.columns && $0.row < geometry.rows }

        if frames.isEmpty, state != .idle {
            return self.frames(for: .idle, geometry: geometry)
        }

        return frames.isEmpty
            ? [.init(row: 0, column: 0, duration: 0.280)]
            : frames
    }

    public static func contentsRect(
        frame: SpritesheetFrame,
        geometry: SpritesheetGeometry = codexGeometry,
        origin: SpritesheetOrigin = .topLeft
    ) -> CGRect {
        let y: CGFloat
        switch origin {
        case .topLeft:
            y = CGFloat(geometry.rows - frame.row - 1) / CGFloat(geometry.rows)
        case .bottomLeft:
            y = CGFloat(frame.row) / CGFloat(geometry.rows)
        }
        return CGRect(
            x: CGFloat(frame.column) / CGFloat(geometry.columns),
            y: y,
            width: 1 / CGFloat(geometry.columns),
            height: 1 / CGFloat(geometry.rows)
        )
    }

    private static func rowFrames(
        row: Int,
        count: Int,
        duration: TimeInterval,
        finalDuration: TimeInterval
    ) -> [SpritesheetFrame] {
        (0..<count).map { column in
            SpritesheetFrame(
                row: row,
                column: column,
                duration: column == count - 1 ? finalDuration : duration
            )
        }
    }

}

@MainActor
public final class SpritesheetLayerAnimator {
    private let layer: CALayer
    private var geometry: SpritesheetGeometry
    private var frames: [SpritesheetFrame] = []
    private var frameImages: [CGImage] = []
    private var frameIndex = 0
    private var timer: Timer?
    private var atlasImage: CGImage?

    public init(layer: CALayer, geometry: SpritesheetGeometry = SpritesheetAnimator.codexGeometry) {
        self.layer = layer
        self.geometry = geometry
        self.layer.contentsGravity = .resizeAspect
        self.layer.magnificationFilter = .nearest
        self.layer.minificationFilter = .nearest
        var actions = self.layer.actions ?? [:]
        actions["contents"] = NSNull()
        actions["contentsRect"] = NSNull()
        self.layer.actions = actions
    }

    public func setImage(_ image: NSImage?) {
        atlasImage = image?.cgImage(forProposedRect: nil, context: nil, hints: nil)
        frameImages = []
        layer.contentsRect = CGRect(x: 0, y: 0, width: 1, height: 1)
        layer.contents = nil
    }

    public func play(
        state: NormalizedPetState,
        geometry: SpritesheetGeometry = SpritesheetAnimator.codexGeometry
    ) {
        self.geometry = geometry
        frames = SpritesheetAnimator.frames(for: state, geometry: geometry)
        let croppedFrames = Self.cropFrames(frames, from: atlasImage, geometry: geometry)
        frameImages = croppedFrames.count == frames.count ? croppedFrames : []
        frameIndex = 0
        timer?.invalidate()
        applyCurrentFrame()
        scheduleNextFrame()
    }

    public func stop() {
        timer?.invalidate()
        timer = nil
    }

    private func applyCurrentFrame() {
        guard !frames.isEmpty else { return }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        if frameImages.indices.contains(frameIndex) {
            layer.contentsRect = CGRect(x: 0, y: 0, width: 1, height: 1)
            layer.contents = frameImages[frameIndex]
        } else {
            layer.contentsRect = CGRect(x: 0, y: 0, width: 1, height: 1)
            layer.contents = nil
        }
        CATransaction.commit()
    }

    private static func cropFrames(
        _ frames: [SpritesheetFrame],
        from atlasImage: CGImage?,
        geometry: SpritesheetGeometry
    ) -> [CGImage] {
        guard let atlasImage else { return [] }
        guard geometry.columns > 0, geometry.rows > 0, geometry.cellWidth > 0, geometry.cellHeight > 0 else {
            return []
        }
        let inferredCellWidth = atlasImage.width / max(1, geometry.columns)
        let inferredCellHeight = atlasImage.height / max(1, geometry.rows)
        let cellWidth = inferredCellWidth > 0 ? inferredCellWidth : geometry.cellWidth
        let cellHeight = inferredCellHeight > 0 ? inferredCellHeight : geometry.cellHeight

        return frames.compactMap { frame in
            let rect = CGRect(
                x: frame.column * cellWidth,
                y: frame.row * cellHeight,
                width: cellWidth,
                height: cellHeight
            )
            return atlasImage.cropping(to: rect)
        }
    }

    private func scheduleNextFrame() {
        guard !frames.isEmpty, frameImages.count == frames.count else { return }
        let duration = frames[frameIndex].duration
        timer = Timer.scheduledTimer(withTimeInterval: duration, repeats: false) { [weak self] _ in
            Task { @MainActor in
                guard let self else { return }
                self.frameIndex = (self.frameIndex + 1) % self.frames.count
                self.applyCurrentFrame()
                self.scheduleNextFrame()
            }
        }
    }
}
