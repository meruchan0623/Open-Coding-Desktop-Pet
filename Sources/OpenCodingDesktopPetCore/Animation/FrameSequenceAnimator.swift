import AppKit
import QuartzCore

@MainActor
public final class FrameSequenceLayerAnimator {
    private let layer: CALayer
    private let fileManager: FileManager
    private var images: [NSImage] = []
    private var frameIndex = 0
    private var frameDuration: TimeInterval = 1.0 / 24.0
    private var timer: Timer?

    public init(layer: CALayer, fileManager: FileManager = .default) {
        self.layer = layer
        self.fileManager = fileManager
        self.layer.contentsGravity = .resizeAspect
        self.layer.magnificationFilter = .nearest
        self.layer.minificationFilter = .nearest
    }

    public func loadFrames(from directoryURL: URL, fps: Double) throws -> Bool {
        let urls = try Self.frameURLs(in: directoryURL, fileManager: fileManager)
        images = urls.compactMap { NSImage(contentsOf: $0) }
        frameDuration = 1.0 / max(1.0, fps)
        frameIndex = 0
        return !images.isEmpty
    }

    public func play() {
        timer?.invalidate()
        applyCurrentFrame()
        scheduleNextFrame()
    }

    public func stop() {
        timer?.invalidate()
        timer = nil
    }

    public nonisolated static func frameURLs(
        in directoryURL: URL,
        fileManager: FileManager = .default
    ) throws -> [URL] {
        let supportedExtensions: Set<String> = ["png", "jpg", "jpeg", "webp", "tiff", "heic"]
        let entries = try fileManager.contentsOfDirectory(
            at: directoryURL,
            includingPropertiesForKeys: [.isRegularFileKey],
            options: [.skipsHiddenFiles]
        )

        return entries
            .filter { url in
                let isFile = (try? url.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile) == true
                return isFile && supportedExtensions.contains(url.pathExtension.lowercased())
            }
            .sorted { left, right in
                left.lastPathComponent.localizedStandardCompare(right.lastPathComponent) == .orderedAscending
            }
    }

    private func applyCurrentFrame() {
        guard !images.isEmpty else { return }
        layer.contents = images[frameIndex]
    }

    private func scheduleNextFrame() {
        guard images.count > 1 else { return }
        timer = Timer.scheduledTimer(withTimeInterval: frameDuration, repeats: false) { [weak self] _ in
            Task { @MainActor in
                guard let self else { return }
                self.frameIndex = (self.frameIndex + 1) % self.images.count
                self.applyCurrentFrame()
                self.scheduleNextFrame()
            }
        }
    }
}
