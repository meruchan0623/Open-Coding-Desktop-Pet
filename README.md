# Open Coding Desktop Pet

Native macOS Swift desktop pet inspired by Codex Desktop's pet overlay.

首版能力：

- 读取 Codex 本地状态源：`~/.codex/sqlite/state_5.sqlite` 或 `~/.codex/state_5.sqlite`。
- 解析 Codex rollout JSONL，把任务归一为 `idle / running / waiting / failed / review`。
- 使用 AppKit 显示透明悬浮宠物窗口。
- 兼容 Codex `~/.codex/pets/<pet-id>/pet.json + spritesheet`。
- 支持新宠物包 manifest：spritesheet、帧序列和视频循环播放器。
- 视频循环支持 `loopMode: "crossfade"`，循环点使用双播放器交叉淡入淡出。
- 状态持续期间持续播放对应动画，不强制回 idle。

## Run

```bash
swift run OpenCodingDesktopPet
```

指定宠物包：

```bash
OPEN_CODING_DESKTOP_PET_PACKAGE=/absolute/path/to/pet swift run OpenCodingDesktopPet
```

## Test

```bash
swift test
```

## App Bundle

```bash
./scripts/build-app.sh
open .build/OpenCodingDesktopPet.app
```

The app runs as an accessory app via `LSUIElement`, so it does not show a Dock icon by default.

## Codex Pet Parity Preflight

```bash
./scripts/parity-smoke.sh
```

The script verifies build/test prerequisites and creates `artifacts/parity/manual-checklist.md` if it does not already exist. It does not compare screenshots or prove full parity by itself; complete the checklist with real Codex and OpenCodingDesktopPet screenshots before marking parity as accepted.

## Pet Package

Codex 兼容包：

```text
~/.codex/pets/<pet-id>/
  pet.json
  spritesheet.png
```

```json
{
  "displayName": "Meru",
  "description": "Codex-compatible pet.",
  "spritesheetPath": "spritesheet.png"
}
```

新格式包可以为每个状态放独立动画：

```text
pet.json
animations/
  idle/animation.json
  running/animation.json
  waiting/animation.json
  failed/animation.json
  review/animation.json
  dragging-left/animation.json
  dragging-right/animation.json
```

视频循环示例：

```json
{
  "type": "video-loop",
  "file": "running.mov",
  "loopMode": "crossfade",
  "crossfadeDurationMs": 240,
  "scaleMode": "fit"
}
```

帧序列示例，`file` 指向帧目录，文件名按自然排序：

```json
{
  "type": "frame-sequence",
  "file": "frames/running",
  "fps": 30,
  "loopMode": "loop",
  "scaleMode": "fit"
}
```

## Notes

当前仓库是 SwiftPM/AppKit 项目，不依赖完整 Xcode。后续如需分发 `.app`，可以补 Xcode project 或 bundle/sign 脚本。

如果 `swift test` 或 `swift build` 被 Xcode license 或工具链不一致拦住，先确认：

```bash
xcode-select -p
xcodebuild -license check
swift --version
```
