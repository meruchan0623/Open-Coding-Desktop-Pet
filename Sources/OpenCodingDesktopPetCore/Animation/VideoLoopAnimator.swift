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
    private var pendingConfigurationTask: Task<Void, Never>?
    private var wantsPlayback = false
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
        let localBounds = CGRect(origin: .zero, size: bounds.size)
        activeLayer?.frame = localBounds
        standbyLayer?.frame = localBounds
    }

    var debugVideoLayerCount: Int {
        containerLayer.sublayers?.count ?? 0
    }

    public func play() {
        wantsPlayback = true
        fade(to: 1)
        queuePlayer?.play()
        activePlayer?.play()
        scheduleCrossfadeIfNeeded()
    }

    public func stop() {
        wantsPlayback = false
        fade(to: 0)
        queuePlayer?.pause()
        activePlayer?.pause()
        standbyPlayer?.pause()
        loopTimer?.invalidate()
        loopTimer = nil
    }

    private func resetPlayback() {
        pendingConfigurationTask?.cancel()
        pendingConfigurationTask = nil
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
        guard FileManager.default.fileExists(atPath: videoURL.path) else {
            configureSimpleLoop(videoURL: videoURL)
            return
        }

        let asset = AVAsset(url: videoURL)
        pendingConfigurationTask = Task { @MainActor [weak self] in
            let duration: CMTime
            if #available(macOS 13.0, *) {
                do {
                    duration = try await asset.load(.duration)
                } catch {
                    self?.configureSimpleLoop(videoURL: videoURL)
                    if self?.wantsPlayback == true {
                        self?.play()
                    }
                    return
                }
            } else {
                duration = (asset.value(forKey: "duration") as? CMTime) ?? .invalid
            }

            guard let self, !Task.isCancelled else { return }
            self.videoDuration = CMTimeGetSeconds(duration)

            guard self.videoDuration.isFinite, self.videoDuration > self.crossfadeDuration + 0.1 else {
                self.configureSimpleLoop(videoURL: videoURL)
                if self.wantsPlayback {
                    self.play()
                }
                return
            }

            let firstPlayer = AVPlayer(playerItem: AVPlayerItem(asset: asset))
            let secondPlayer = AVPlayer(playerItem: AVPlayerItem(asset: asset))
            let firstLayer = AVPlayerLayer(player: firstPlayer)
            let secondLayer = AVPlayerLayer(player: secondPlayer)

            firstLayer.videoGravity = self.videoGravity
            secondLayer.videoGravity = self.videoGravity
            firstLayer.frame = self.containerLayer.bounds
            secondLayer.frame = self.containerLayer.bounds
            firstLayer.opacity = 1
            secondLayer.opacity = 0

            self.containerLayer.addSublayer(firstLayer)
            self.containerLayer.addSublayer(secondLayer)

            self.activePlayer = firstPlayer
            self.standbyPlayer = secondPlayer
            self.activeLayer = firstLayer
            self.standbyLayer = secondLayer

            if self.wantsPlayback {
                self.play()
            }
        }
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
