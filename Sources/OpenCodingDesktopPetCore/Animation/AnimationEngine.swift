import AppKit

@MainActor
public final class AnimationEngine {
    public let view: PetOverlayView

    private let package: PetPackage
    private let spriteLayer = CALayer()
    private let frameSequenceLayer = CALayer()
    private let placeholderContainerLayer = CALayer()
    private let placeholderShadowLayer = CAShapeLayer()
    private let placeholderBodyLayer = CAShapeLayer()
    private let placeholderLeftEarLayer = CAShapeLayer()
    private let placeholderRightEarLayer = CAShapeLayer()
    private let placeholderFaceLayer = CAShapeLayer()
    private let placeholderLeftEyeLayer = CAShapeLayer()
    private let placeholderRightEyeLayer = CAShapeLayer()
    private let placeholderMouthLayer = CAShapeLayer()
    private let placeholderHighlightLayer = CAShapeLayer()
    private let videoAnimator = VideoLoopAnimator()
    private lazy var spriteAnimator = SpritesheetLayerAnimator(layer: spriteLayer)
    private lazy var frameSequenceAnimator = FrameSequenceLayerAnimator(layer: frameSequenceLayer)
    private var currentState: NormalizedPetState?
    private var contentScale: CGFloat = CGFloat(OverlayPreferences.defaultAnimationContentScale)

    public init(package: PetPackage) {
        self.package = package
        self.view = PetOverlayView()
        configureLayers()
        loadInitialAssets()
    }

    public func apply(state: NormalizedPetState) {
        guard state != currentState else { return }
        currentState = state

        guard let manifest = package.animations[state] ?? package.animations[.idle] else {
            showPlaceholder(state: state)
            return
        }

        switch manifest.type {
        case .spritesheet:
            showSpritesheet(state: state, manifest: manifest)
        case .videoLoop:
            showVideo(manifest: manifest)
        case .frameSequence:
            showFrameSequence(manifest: manifest)
        case .placeholder:
            showPlaceholder(state: state)
        }
    }

    public func applyContentScale(_ scale: Double) {
        contentScale = CGFloat(OverlayPreferences.clampedAnimationContentScale(scale))
        layout()
    }

    public func layout() {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        let animationFrame = scaledAnimationFrame(in: view.bounds)
        spriteLayer.frame = animationFrame
        frameSequenceLayer.frame = animationFrame
        placeholderContainerLayer.bounds = CGRect(x: 0, y: 0, width: 120, height: 120)
        placeholderContainerLayer.position = CGPoint(x: view.bounds.midX, y: view.bounds.midY)
        placeholderContainerLayer.sublayers?.forEach {
            $0.frame = CGRect(x: 0, y: 0, width: 120, height: 120)
        }
        let scale = min(view.bounds.width, view.bounds.height) / 120
        placeholderContainerLayer.transform = CATransform3DMakeScale(scale, scale, 1)
        videoAnimator.layout(in: animationFrame)
        CATransaction.commit()
    }

    private func configureLayers() {
        view.wantsLayer = true
        view.layer?.backgroundColor = NSColor.clear.cgColor
        view.layer?.addSublayer(spriteLayer)
        view.layer?.addSublayer(frameSequenceLayer)
        view.layer?.addSublayer(videoAnimator.containerLayer)
        view.layer?.addSublayer(placeholderContainerLayer)
        view.onLayout = { [weak self] in
            self?.layout()
        }
        configurePlaceholder()
    }

    private func scaledAnimationFrame(in bounds: CGRect) -> CGRect {
        guard contentScale != 1 else { return bounds }
        let scaledSize = CGSize(
            width: bounds.width * contentScale,
            height: bounds.height * contentScale
        )
        return CGRect(
            x: bounds.midX - scaledSize.width / 2,
            y: bounds.midY - scaledSize.height / 2,
            width: scaledSize.width,
            height: scaledSize.height
        )
    }

    private func loadInitialAssets() {
        if let url = package.codexSpritesheetURL, let image = NSImage(contentsOf: url) {
            spriteAnimator.setImage(image)
        }
    }

    private func showSpritesheet(state: NormalizedPetState, manifest: AnimationManifest) {
        placeholderContainerLayer.opacity = 0
        frameSequenceAnimator.stop()
        frameSequenceLayer.opacity = 0
        videoAnimator.stop()
        spriteLayer.opacity = 1
        spriteAnimator.play(
            state: state,
            geometry: SpritesheetGeometry(
                columns: manifest.columns ?? SpritesheetAnimator.codexGeometry.columns,
                rows: manifest.rows ?? SpritesheetAnimator.codexGeometry.rows,
                cellWidth: manifest.cellWidth ?? SpritesheetAnimator.codexGeometry.cellWidth,
                cellHeight: manifest.cellHeight ?? SpritesheetAnimator.codexGeometry.cellHeight
            )
        )
    }

    private func showVideo(manifest: AnimationManifest) {
        guard let root = package.rootURL, let file = manifest.file else {
            showPlaceholder(state: currentState ?? .idle)
            return
        }
        spriteAnimator.stop()
        spriteLayer.opacity = 0
        frameSequenceAnimator.stop()
        frameSequenceLayer.opacity = 0
        placeholderContainerLayer.opacity = 0
        videoAnimator.load(
            videoURL: root.appendingPathComponent(file),
            loopMode: manifest.loopMode ?? .loop,
            crossfadeDuration: manifest.crossfadeDurationMs.map { TimeInterval($0) / 1000 },
            scaleMode: manifest.scaleMode ?? .fit
        )
        videoAnimator.play()
    }

    private func showFrameSequence(manifest: AnimationManifest) {
        guard let root = package.rootURL, let file = manifest.file else {
            showPlaceholder(state: currentState ?? .idle)
            return
        }

        do {
            guard try frameSequenceAnimator.loadFrames(
                from: root.appendingPathComponent(file, isDirectory: true),
                fps: manifest.fps ?? 24
            ) else {
                showPlaceholder(state: currentState ?? .idle)
                return
            }
        } catch {
            showPlaceholder(state: currentState ?? .idle)
            return
        }

        spriteAnimator.stop()
        spriteLayer.opacity = 0
        videoAnimator.stop()
        placeholderContainerLayer.opacity = 0
        frameSequenceLayer.opacity = 1
        frameSequenceAnimator.play()
    }

    private func showPlaceholder(state: NormalizedPetState) {
        spriteAnimator.stop()
        spriteLayer.opacity = 0
        frameSequenceAnimator.stop()
        frameSequenceLayer.opacity = 0
        videoAnimator.stop()
        placeholderContainerLayer.opacity = 1
        placeholderBodyLayer.fillColor = color(for: state).cgColor
        placeholderLeftEarLayer.fillColor = color(for: state).withAlphaComponent(0.82).cgColor
        placeholderRightEarLayer.fillColor = color(for: state).withAlphaComponent(0.82).cgColor
    }

    private func configurePlaceholder() {
        let layers = [
            placeholderShadowLayer,
            placeholderLeftEarLayer,
            placeholderRightEarLayer,
            placeholderBodyLayer,
            placeholderFaceLayer,
            placeholderLeftEyeLayer,
            placeholderRightEyeLayer,
            placeholderMouthLayer,
            placeholderHighlightLayer
        ]
        layers.forEach { placeholderContainerLayer.addSublayer($0) }

        placeholderShadowLayer.path = CGPath(ellipseIn: CGRect(x: 22, y: 104, width: 74, height: 12), transform: nil)
        placeholderShadowLayer.fillColor = NSColor.black.withAlphaComponent(0.14).cgColor

        placeholderLeftEarLayer.path = CGPath(ellipseIn: CGRect(x: 16, y: 24, width: 34, height: 42), transform: nil)
        placeholderRightEarLayer.path = CGPath(ellipseIn: CGRect(x: 70, y: 24, width: 34, height: 42), transform: nil)

        placeholderBodyLayer.path = CGPath(ellipseIn: CGRect(x: 24, y: 22, width: 72, height: 86), transform: nil)
        placeholderBodyLayer.fillColor = NSColor.systemBlue.cgColor
        placeholderBodyLayer.strokeColor = NSColor.white.withAlphaComponent(0.86).cgColor
        placeholderBodyLayer.lineWidth = 4
        placeholderBodyLayer.shadowColor = NSColor.black.cgColor
        placeholderBodyLayer.shadowOpacity = 0.20
        placeholderBodyLayer.shadowRadius = 12
        placeholderBodyLayer.shadowOffset = CGSize(width: 0, height: -3)

        placeholderFaceLayer.path = CGPath(ellipseIn: CGRect(x: 37, y: 44, width: 46, height: 40), transform: nil)
        placeholderFaceLayer.fillColor = NSColor.white.withAlphaComponent(0.88).cgColor

        placeholderLeftEyeLayer.path = CGPath(ellipseIn: CGRect(x: 48, y: 59, width: 6, height: 8), transform: nil)
        placeholderRightEyeLayer.path = CGPath(ellipseIn: CGRect(x: 67, y: 59, width: 6, height: 8), transform: nil)
        placeholderLeftEyeLayer.fillColor = NSColor.black.withAlphaComponent(0.72).cgColor
        placeholderRightEyeLayer.fillColor = NSColor.black.withAlphaComponent(0.72).cgColor

        let mouthPath = CGMutablePath()
        mouthPath.move(to: CGPoint(x: 56, y: 73))
        mouthPath.addQuadCurve(to: CGPoint(x: 66, y: 73), control: CGPoint(x: 61, y: 78))
        placeholderMouthLayer.path = mouthPath
        placeholderMouthLayer.fillColor = nil
        placeholderMouthLayer.strokeColor = NSColor.black.withAlphaComponent(0.46).cgColor
        placeholderMouthLayer.lineWidth = 2
        placeholderMouthLayer.lineCap = .round

        placeholderHighlightLayer.path = CGPath(ellipseIn: CGRect(x: 44, y: 34, width: 18, height: 11), transform: nil)
        placeholderHighlightLayer.fillColor = NSColor.white.withAlphaComponent(0.28).cgColor
    }

    private func color(for state: NormalizedPetState) -> NSColor {
        switch state {
        case .idle:
            return .systemBlue
        case .running:
            return .systemTeal
        case .waiting:
            return .systemIndigo
        case .failed:
            return .systemBlue
        case .review:
            return .systemPurple
        case .waving, .jumping:
            return .systemPink
        case .draggingLeft, .draggingRight:
            return .systemOrange
        }
    }
}
