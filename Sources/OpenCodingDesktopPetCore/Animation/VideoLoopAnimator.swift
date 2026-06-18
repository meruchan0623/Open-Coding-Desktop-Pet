import AppKit
import AVFoundation

@MainActor
public final class VideoLoopAnimator {
    public let containerLayer = CALayer()

    private var queuePlayer: AVQueuePlayer?
    private var looper: AVPlayerLooper?
    private var activePlayer: AVPlayer?
    private var standbyPlayer: AVPlayer?
    private var activeLayer: AVPlayerLayer?
    private var standbyLayer: AVPlayerLayer?
    private var loopTimer: Timer?
    private var videoDuration: TimeInterval = 0
    private var crossfadeDuration: TimeInterval
    private var videoGravity: AVLayerVideoGravity = .resizeAspect

    public init(crossfadeDuration: TimeInterval = 0.24) {
        self.crossfadeDuration = crossfadeDuration
        containerLayer.opacity = 0
    }

    public func load(
        videoURL: URL,
        loopMode: LoopMode = .loop,
        crossfadeDuration: TimeInterval? = nil,
        scaleMode: ScaleMode = .fit
    ) {
        resetPlayback()
        self.crossfadeDuration = max(0.05, crossfadeDuration ?? self.crossfadeDuration)
        self.videoGravity = gravity(for: scaleMode)

        containerLayer.sublayers?.forEach { $0.removeFromSuperlayer() }

        switch loopMode {
        case .crossfade:
            configureCrossfadeLoop(videoURL: videoURL)
        case .loop, .pingPong, .holdLastFrame:
            configureSimpleLoop(videoURL: videoURL)
        }
    }

    public func layout(in bounds: CGRect) {
        containerLayer.frame = bounds
        activeLayer?.frame = bounds
        standbyLayer?.frame = bounds
    }

    public func play() {
        fade(to: 1)
        queuePlayer?.play()
        activePlayer?.play()
        scheduleCrossfadeIfNeeded()
    }

    public func stop() {
        fade(to: 0)
        queuePlayer?.pause()
        activePlayer?.pause()
        standbyPlayer?.pause()
        loopTimer?.invalidate()
        loopTimer = nil
    }

    private func resetPlayback() {
        loopTimer?.invalidate()
        loopTimer = nil
        queuePlayer?.pause()
        activePlayer?.pause()
        standbyPlayer?.pause()
        looper = nil
        queuePlayer = nil
        activePlayer = nil
        standbyPlayer = nil
        activeLayer = nil
        standbyLayer = nil
    }

    private func configureSimpleLoop(videoURL: URL) {
        let item = AVPlayerItem(url: videoURL)
        let player = AVQueuePlayer(playerItem: item)
        let looper = AVPlayerLooper(player: player, templateItem: item)
        let layer = AVPlayerLayer(player: player)
        layer.videoGravity = videoGravity
        layer.frame = containerLayer.bounds
        containerLayer.addSublayer(layer)

        self.queuePlayer = player
        self.looper = looper
        self.activeLayer = layer
    }

    private func configureCrossfadeLoop(videoURL: URL) {
        let asset = AVAsset(url: videoURL)
        videoDuration = CMTimeGetSeconds(asset.duration)

        guard videoDuration.isFinite, videoDuration > crossfadeDuration + 0.1 else {
            configureSimpleLoop(videoURL: videoURL)
            return
        }

        let firstPlayer = AVPlayer(playerItem: AVPlayerItem(asset: asset))
        let secondPlayer = AVPlayer(playerItem: AVPlayerItem(asset: asset))
        let firstLayer = AVPlayerLayer(player: firstPlayer)
        let secondLayer = AVPlayerLayer(player: secondPlayer)

        firstLayer.videoGravity = videoGravity
        secondLayer.videoGravity = videoGravity
        firstLayer.frame = containerLayer.bounds
        secondLayer.frame = containerLayer.bounds
        firstLayer.opacity = 1
        secondLayer.opacity = 0

        containerLayer.addSublayer(firstLayer)
        containerLayer.addSublayer(secondLayer)

        activePlayer = firstPlayer
        standbyPlayer = secondPlayer
        activeLayer = firstLayer
        standbyLayer = secondLayer
    }

    private func scheduleCrossfadeIfNeeded() {
        guard queuePlayer == nil, videoDuration > crossfadeDuration + 0.1 else { return }
        loopTimer?.invalidate()
        loopTimer = Timer.scheduledTimer(withTimeInterval: max(0.1, videoDuration - crossfadeDuration), repeats: false) { [weak self] _ in
            Task { @MainActor in
                self?.crossfadeToNextLoop()
            }
        }
    }

    private func crossfadeToNextLoop() {
        guard let standbyPlayer, let activeLayer, let standbyLayer else { return }

        standbyPlayer.seek(to: .zero, toleranceBefore: .zero, toleranceAfter: .zero)
        standbyPlayer.play()
        animate(layer: standbyLayer, to: 1)
        animate(layer: activeLayer, to: 0)

        Timer.scheduledTimer(withTimeInterval: crossfadeDuration, repeats: false) { [weak self] _ in
            Task { @MainActor in
                self?.completeCrossfadeSwap()
            }
        }
    }

    private func completeCrossfadeSwap() {
        guard let previousPlayer = activePlayer,
              let nextPlayer = standbyPlayer,
              let previousLayer = activeLayer,
              let nextLayer = standbyLayer
        else { return }

        previousPlayer.pause()
        previousPlayer.seek(to: .zero, toleranceBefore: .zero, toleranceAfter: .zero)
        activePlayer = nextPlayer
        standbyPlayer = previousPlayer
        activeLayer = nextLayer
        standbyLayer = previousLayer
        scheduleCrossfadeIfNeeded()
    }

    private func fade(to opacity: Float) {
        animate(layer: containerLayer, to: opacity)
    }

    private func animate(layer: CALayer, to opacity: Float) {
        let animation = CABasicAnimation(keyPath: "opacity")
        animation.fromValue = layer.presentation()?.opacity ?? layer.opacity
        animation.toValue = opacity
        animation.duration = crossfadeDuration
        layer.opacity = opacity
        layer.add(animation, forKey: "opacity")
    }

    private func gravity(for scaleMode: ScaleMode) -> AVLayerVideoGravity {
        switch scaleMode {
        case .fit, .center:
            return .resizeAspect
        case .fill:
            return .resizeAspectFill
        }
    }
}
