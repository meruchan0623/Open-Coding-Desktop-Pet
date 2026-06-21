import Foundation
import Testing
@testable import OpenCodingDesktopPetCore

@Suite("VideoLoopAnimator")
@MainActor
struct VideoLoopAnimatorTests {
    @Test("crossfade playback configures a fallback layer after asynchronous duration loading")
    func crossfadePlaybackConfiguresFallbackLayerAfterAsyncDurationLoading() async throws {
        let animator = VideoLoopAnimator()
        let url = URL(fileURLWithPath: NSTemporaryDirectory())
            .appendingPathComponent(UUID().uuidString)
            .appendingPathExtension("mov")

        animator.load(videoURL: url, loopMode: .crossfade, crossfadeDuration: 0.24)
        animator.play()

        try await Task.sleep(nanoseconds: 150_000_000)

        #expect(animator.debugVideoLayerCount >= 1)
    }
}
