import Foundation
import Testing
@testable import OpenCodingDesktopPetCore

@Suite("AnimationManifestSettings")
struct AnimationManifestSettingsTests {
    @Test("builds rows for mixed animation manifests")
    func buildsRowsForMixedAnimationManifests() {
        let package = PetPackage(
            id: "meru",
            displayName: "Meru",
            description: "",
            codexSpritesheetURL: URL(fileURLWithPath: "/tmp/spritesheet.png"),
            animations: [
                .idle: AnimationManifest(
                    type: .spritesheet,
                    file: "spritesheet.png",
                    columns: 8,
                    rows: 9,
                    cellWidth: 192,
                    cellHeight: 208,
                    state: .idle
                ),
                .running: AnimationManifest(
                    type: .videoLoop,
                    file: "animations/running/running.mp4",
                    fps: 30,
                    loopMode: .crossfade,
                    crossfadeDurationMs: 240,
                    scaleMode: .fit,
                    state: .running
                )
            ]
        )

        let rows = AnimationManifestSettingsBuilder().rows(for: package)

        #expect(rows.contains { $0.state == .idle && $0.type == .spritesheet })
        #expect(rows.contains { $0.state == .running && $0.type == .videoLoop && $0.loopMode == .crossfade })
    }
}
