import AppKit

@MainActor
public final class AnimationEngine {
    public let view: PetOverlayView

    private let package: PetPackage
    private let spriteLayer = CALayer()
    private let frameSequenceLayer = CALayer()
    private let placeholderLayer = CAShapeLayer()
    private let videoAnimator = VideoLoopAnimator()
    private lazy var spriteAnimator = SpritesheetLayerAnimator(layer: spriteLayer)
    private lazy var frameSequenceAnimator = FrameSequenceLayerAnimator(layer: frameSequenceLayer)
    private var currentState: NormalizedPetState?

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
            showSpritesheet(state: state)
        case .videoLoop:
            showVideo(manifest: manifest)
        case .frameSequence:
            showFrameSequence(manifest: manifest)
        case .placeholder:
            showPlaceholder(state: state)
        }
    }

    public func layout() {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        spriteLayer.frame = view.bounds
        frameSequenceLayer.frame = view.bounds
        placeholderLayer.frame = view.bounds
        videoAnimator.layout(in: view.bounds)
        CATransaction.commit()
    }

    private func configureLayers() {
        view.wantsLayer = true
        view.layer?.backgroundColor = NSColor.clear.cgColor
        view.layer?.addSublayer(spriteLayer)
        view.layer?.addSublayer(frameSequenceLayer)
        view.layer?.addSublayer(videoAnimator.containerLayer)
        view.layer?.addSublayer(placeholderLayer)
        view.onLayout = { [weak self] in
            self?.layout()
        }
        configurePlaceholder()
    }

    private func loadInitialAssets() {
        if let url = package.codexSpritesheetURL, let image = NSImage(contentsOf: url) {
            spriteAnimator.setImage(image)
        }
    }

    private func showSpritesheet(state: NormalizedPetState) {
        placeholderLayer.opacity = 0
        frameSequenceAnimator.stop()
        frameSequenceLayer.opacity = 0
        videoAnimator.stop()
        spriteLayer.opacity = 1
        spriteAnimator.play(state: state)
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
        placeholderLayer.opacity = 0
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
        placeholderLayer.opacity = 0
        frameSequenceLayer.opacity = 1
        frameSequenceAnimator.play()
    }

    private func showPlaceholder(state: NormalizedPetState) {
        spriteAnimator.stop()
        spriteLayer.opacity = 0
        frameSequenceAnimator.stop()
        frameSequenceLayer.opacity = 0
        videoAnimator.stop()
        placeholderLayer.opacity = 1
        placeholderLayer.fillColor = color(for: state).cgColor
    }

    private func configurePlaceholder() {
        placeholderLayer.path = CGPath(ellipseIn: CGRect(x: 12, y: 12, width: 88, height: 96), transform: nil)
        placeholderLayer.fillColor = NSColor.systemBlue.cgColor
        placeholderLayer.strokeColor = NSColor.white.withAlphaComponent(0.8).cgColor
        placeholderLayer.lineWidth = 4
        placeholderLayer.shadowColor = NSColor.black.cgColor
        placeholderLayer.shadowOpacity = 0.22
        placeholderLayer.shadowRadius = 12
        placeholderLayer.shadowOffset = CGSize(width: 0, height: -3)
    }

    private func color(for state: NormalizedPetState) -> NSColor {
        switch state {
        case .idle:
            return .systemBlue
        case .running:
            return .systemGreen
        case .waiting:
            return .systemYellow
        case .failed:
            return .systemRed
        case .review:
            return .systemPurple
        case .waving, .jumping:
            return .systemPink
        case .draggingLeft, .draggingRight:
            return .systemOrange
        }
    }
}
