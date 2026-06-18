# Codex Pet Parity Then Extensions Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** First make `OpenCodingDesktopPet` functionally and visually close to Codex Desktop Pet, then add terminal interaction and asset-generation extensions behind stable interfaces.

**Architecture:** Keep the current SwiftPM/AppKit architecture: adapters produce session/activity snapshots, `StateEngine` resolves visual state, `AnimationEngine` renders the selected package, and `OverlayWindowController` owns native window behavior. Parity work must preserve Codex-compatible pet behavior by default; extension work must enter through new adapters, CLI targets, or skills so it cannot regress Codex compatibility.

**Tech Stack:** Swift 6.3, SwiftPM, AppKit, AVFoundation, Swift Testing, shell scripts, FFmpeg for extension-stage asset processing, project-local Codex skills for asset workflow automation.

---

## Source Inputs

This plan is based on:

- `docs/codex-pet-parity-roadmap.md`
- `docs/brainstorming/2026-06-19-terminal-interaction-and-asset-pipeline.md`
- Current implementation under `Sources/OpenCodingDesktopPetCore/`
- Current tests under `Tests/OpenCodingDesktopPetTests/`

## Scope Order

The implementation must follow this order:

1. **Parity First:** `.app` packaging, menu bar behavior, window persistence, Codex state diagnostics, Codex-compatible pet selection, spritesheet parity, live verification.
2. **Extensions Second:** terminal event bus, shell hook, command classifier, language context, asset import CLI, `pet-asset-factory` skill.

Do not start extension tasks until the parity gate at the end of Task 8 passes.

## File Structure

### Existing Files To Modify

- `Package.swift`: add executable target for `petctl` only in extension phase.
- `README.md`: document `.app` build/run, parity verification, later shell hook and asset CLI.
- `Sources/OpenCodingDesktopPet/main.swift`: keep app entrypoint, no feature logic.
- `Sources/OpenCodingDesktopPetCore/App/AppController.swift`: wire settings, status item, state diagnostics, package reload; do not grow beyond orchestration.
- `Sources/OpenCodingDesktopPetCore/App/AppDelegate.swift`: lifecycle and single-instance hooks.
- `Sources/OpenCodingDesktopPetCore/Adapters/Codex/CodexStatusAdapter.swift`: improve unavailable handling and expose diagnostics.
- `Sources/OpenCodingDesktopPetCore/Adapters/Codex/CodexRolloutParser.swift`: parse structured event payloads more precisely.
- `Sources/OpenCodingDesktopPetCore/Animation/SpritesheetAnimator.swift`: add `waving` and `jumping`, verify atlas orientation.
- `Sources/OpenCodingDesktopPetCore/Overlay/OverlayWindowController.swift`: persistence, click-through, aspect-locked resize, screen bounds.
- `Sources/OpenCodingDesktopPetCore/Pets/PetPackage.swift`: package metadata and source kind.
- `Sources/OpenCodingDesktopPetCore/Pets/PetPackageLoader.swift`: delegate scanning/selection to registry.
- `Sources/OpenCodingDesktopPetCore/State/NormalizedState.swift`: add parity-only expressive states and optional semantic fields only when needed.
- `Sources/OpenCodingDesktopPetCore/State/StateEngine.swift`: preserve priority rules and add drag/short-action overrides.

### New Parity Files

- `Resources/Info.plist`: app bundle metadata with `LSUIElement`.
- `Resources/AppIcon.iconset/.gitkeep`: placeholder for icon source assets.
- `scripts/build-app.sh`: create `.build/OpenCodingDesktopPet.app`.
- `Sources/OpenCodingDesktopPetCore/App/StatusMenuController.swift`: menu bar item and menu actions.
- `Sources/OpenCodingDesktopPetCore/App/SingleInstanceGuard.swift`: one running app instance.
- `Sources/OpenCodingDesktopPetCore/Settings/OverlayPreferences.swift`: Codable preferences model.
- `Sources/OpenCodingDesktopPetCore/Settings/PreferencesStore.swift`: `UserDefaults` wrapper.
- `Sources/OpenCodingDesktopPetCore/Settings/SettingsWindowController.swift`: minimal AppKit settings and diagnostics UI.
- `Sources/OpenCodingDesktopPetCore/Diagnostics/CodexStatusDiagnostic.swift`: current Codex source diagnosis.
- `Sources/OpenCodingDesktopPetCore/Pets/PetRegistry.swift`: scan and validate pet packages.
- `Sources/OpenCodingDesktopPetCore/Pets/SelectedPetStore.swift`: selected pet persistence.
- `Sources/OpenCodingDesktopPetCore/Verification/ParityArtifactWriter.swift`: write live verification notes/artifacts.
- `Tests/OpenCodingDesktopPetTests/OverlayPreferencesTests.swift`
- `Tests/OpenCodingDesktopPetTests/PetRegistryTests.swift`
- `Tests/OpenCodingDesktopPetTests/CodexStatusDiagnosticTests.swift`
- `Tests/OpenCodingDesktopPetTests/SpritesheetParityTests.swift`

### New Extension Files

- `Sources/OpenCodingDesktopPetCore/Interaction/InteractionEvent.swift`
- `Sources/OpenCodingDesktopPetCore/Interaction/InteractionEventBus.swift`
- `Sources/OpenCodingDesktopPetCore/Interaction/InteractionPolicyEngine.swift`
- `Sources/OpenCodingDesktopPetCore/Interaction/CommandClassifier.swift`
- `Sources/OpenCodingDesktopPetCore/Interaction/FailureMemory.swift`
- `Sources/OpenCodingDesktopPetCore/Adapters/Terminal/ShellIntegrationAdapter.swift`
- `Sources/OpenCodingDesktopPetCore/Adapters/Terminal/ProcessObserverAdapter.swift`
- `Sources/OpenCodingDesktopPetCore/Adapters/Project/LanguageContextAdapter.swift`
- `Sources/OpenCodingDesktopPetCore/Assets/PetAssetRecipe.swift`
- `Sources/OpenCodingDesktopPetCore/Assets/AssetQualityReport.swift`
- `Sources/OpenCodingDesktopPetCore/Assets/AssetPackageWriter.swift`
- `Sources/PetCtl/main.swift`
- `Sources/PetCtl/ImportVideoCommand.swift`
- `Sources/PetCtl/ValidatePackageCommand.swift`
- `skills/pet-asset-factory/SKILL.md`
- `skills/pet-asset-factory/templates/asset-recipe.schema.json`
- `skills/pet-asset-factory/templates/prompts.md`
- `skills/pet-asset-factory/scripts/validate_recipe.py`

---

## Parity Stage

### Task 1: App Bundle Packaging

**Files:**
- Create: `Resources/Info.plist`
- Create: `Resources/AppIcon.iconset/.gitkeep`
- Create: `scripts/build-app.sh`
- Modify: `README.md`

- [ ] **Step 1: Add app metadata**

Create `Resources/Info.plist` with this content:

```xml
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleExecutable</key>
    <string>OpenCodingDesktopPet</string>
    <key>CFBundleIdentifier</key>
    <string>dev.open-coding.desktop-pet</string>
    <key>CFBundleName</key>
    <string>Open Coding Desktop Pet</string>
    <key>CFBundleDisplayName</key>
    <string>Open Coding Desktop Pet</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>0.1.0</string>
    <key>CFBundleVersion</key>
    <string>1</string>
    <key>LSMinimumSystemVersion</key>
    <string>13.0</string>
    <key>LSUIElement</key>
    <true/>
</dict>
</plist>
```

- [ ] **Step 2: Add build script**

Create `scripts/build-app.sh`:

```bash
#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APP_NAME="OpenCodingDesktopPet"
CONFIGURATION="${CONFIGURATION:-debug}"
BUILD_DIR="$ROOT_DIR/.build"
APP_DIR="$BUILD_DIR/$APP_NAME.app"
CONTENTS_DIR="$APP_DIR/Contents"
MACOS_DIR="$CONTENTS_DIR/MacOS"
RESOURCES_DIR="$CONTENTS_DIR/Resources"

cd "$ROOT_DIR"
swift build -c "$CONFIGURATION" --product "$APP_NAME"

rm -rf "$APP_DIR"
mkdir -p "$MACOS_DIR" "$RESOURCES_DIR"
cp "$BUILD_DIR/$CONFIGURATION/$APP_NAME" "$MACOS_DIR/$APP_NAME"
cp "$ROOT_DIR/Resources/Info.plist" "$CONTENTS_DIR/Info.plist"

echo "Built $APP_DIR"
```

- [ ] **Step 3: Make script executable**

Run:

```bash
chmod +x scripts/build-app.sh
```

- [ ] **Step 4: Verify app bundle builds**

Run:

```bash
swift build
swift test
./scripts/build-app.sh
test -x .build/OpenCodingDesktopPet.app/Contents/MacOS/OpenCodingDesktopPet
plutil -extract LSUIElement raw .build/OpenCodingDesktopPet.app/Contents/Info.plist
```

Expected:

```text
Build complete!
Test run with 16 tests in 5 suites passed
Built /Users/tashima_meru/Develop/Open-Coding-Desktop-Pet/.build/OpenCodingDesktopPet.app
true
```

- [ ] **Step 5: Document run flow**

Add to `README.md`:

```markdown
## App Bundle

```bash
./scripts/build-app.sh
open .build/OpenCodingDesktopPet.app
```

The app runs as an accessory app via `LSUIElement`, so it does not show a Dock icon by default.
```

- [ ] **Step 6: Commit**

```bash
git add Resources scripts README.md
git commit -m "chore: add macOS app bundle build"
```

### Task 2: Preferences Persistence and Window Parity

**Files:**
- Create: `Sources/OpenCodingDesktopPetCore/Settings/OverlayPreferences.swift`
- Create: `Sources/OpenCodingDesktopPetCore/Settings/PreferencesStore.swift`
- Modify: `Sources/OpenCodingDesktopPetCore/Overlay/OverlayWindowController.swift`
- Test: `Tests/OpenCodingDesktopPetTests/OverlayPreferencesTests.swift`

- [ ] **Step 1: Write preferences tests**

Create `Tests/OpenCodingDesktopPetTests/OverlayPreferencesTests.swift`:

```swift
import Foundation
import Testing
@testable import OpenCodingDesktopPetCore

@Suite("OverlayPreferences")
struct OverlayPreferencesTests {
    @Test("defaults preserve Codex sprite aspect ratio")
    func defaultsUseCodexAspectRatio() {
        let preferences = OverlayPreferences.default
        let ratio = preferences.windowFrame.width / preferences.windowFrame.height
        #expect(abs(ratio - (192.0 / 208.0)) < 0.001)
        #expect(preferences.alwaysOnTop)
        #expect(!preferences.isClickThrough)
    }

    @Test("preferences store round trips frame and selected pet")
    func storeRoundTrip() throws {
        let suiteName = "OverlayPreferencesTests-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }
        let store = PreferencesStore(userDefaults: defaults)
        var preferences = OverlayPreferences.default
        preferences.windowFrame = CodableRect(x: 10, y: 20, width: 192, height: 208)
        preferences.selectedPetID = "meru"

        try store.save(preferences)
        let loaded = try store.load()

        #expect(loaded.windowFrame == preferences.windowFrame)
        #expect(loaded.selectedPetID == "meru")
    }
}
```

- [ ] **Step 2: Add preferences models**

Create `Sources/OpenCodingDesktopPetCore/Settings/OverlayPreferences.swift`:

```swift
import CoreGraphics
import Foundation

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

    public var cgRect: CGRect {
        CGRect(x: x, y: y, width: width, height: height)
    }
}

public struct OverlayPreferences: Codable, Equatable, Sendable {
    public var windowFrame: CodableRect
    public var isClickThrough: Bool
    public var alwaysOnTop: Bool
    public var lockAspectRatio: Bool
    public var selectedPetID: String?

    public static let `default` = OverlayPreferences(
        windowFrame: CodableRect(x: 240, y: 240, width: 128, height: 128 / (192.0 / 208.0)),
        isClickThrough: false,
        alwaysOnTop: true,
        lockAspectRatio: true,
        selectedPetID: nil
    )
}
```

- [ ] **Step 3: Add preferences store**

Create `Sources/OpenCodingDesktopPetCore/Settings/PreferencesStore.swift`:

```swift
import Foundation

public enum PreferencesStoreError: Error, Equatable {
    case decodeFailed
}

public final class PreferencesStore {
    private let key = "OpenCodingDesktopPet.overlayPreferences"
    private let userDefaults: UserDefaults

    public init(userDefaults: UserDefaults = .standard) {
        self.userDefaults = userDefaults
    }

    public func load() throws -> OverlayPreferences {
        guard let data = userDefaults.data(forKey: key) else {
            return .default
        }
        guard let preferences = try? JSONDecoder().decode(OverlayPreferences.self, from: data) else {
            throw PreferencesStoreError.decodeFailed
        }
        return preferences
    }

    public func save(_ preferences: OverlayPreferences) throws {
        let data = try JSONEncoder().encode(preferences)
        userDefaults.set(data, forKey: key)
    }
}
```

- [ ] **Step 4: Run preferences tests**

Run:

```bash
swift test --filter OverlayPreferences
```

Expected:

```text
Suite "OverlayPreferences" passed
```

- [ ] **Step 5: Wire preferences into overlay**

Modify `OverlayWindowController` to accept `OverlayPreferences` and persist frame changes through callbacks:

```swift
public final class OverlayWindowController: NSObject {
    private let window: NSPanel
    private var preferences: OverlayPreferences
    private let onPreferencesChanged: (OverlayPreferences) -> Void

    public init(
        preferences: OverlayPreferences = .default,
        onPreferencesChanged: @escaping (OverlayPreferences) -> Void = { _ in }
    ) {
        self.preferences = preferences
        self.onPreferencesChanged = onPreferencesChanged
        self.window = NSPanel(
            contentRect: preferences.windowFrame.cgRect,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        super.init()
        configureWindow()
    }
}
```

In drag/resize methods, update and save:

```swift
private func persistWindowFrame() {
    let frame = window.frame
    preferences.windowFrame = CodableRect(
        x: frame.origin.x,
        y: frame.origin.y,
        width: frame.size.width,
        height: frame.size.height
    )
    onPreferencesChanged(preferences)
}
```

Call `persistWindowFrame()` after `setFrameOrigin` and `setFrame`.

- [ ] **Step 6: Preserve aspect ratio on resize**

In `continueResize(_:)`, when `preferences.lockAspectRatio` is true, compute height from width:

```swift
let aspectRatio = 192.0 / 208.0
let width = max(minimumSize.width, initialWindowFrame.width + delta.x)
let height = preferences.lockAspectRatio
    ? width / aspectRatio
    : max(minimumSize.height, initialWindowFrame.height - delta.y)
```

- [ ] **Step 7: Verify**

Run:

```bash
swift test
swift build
```

Expected:

```text
Output contains `Test run with` and `passed`
Build complete!
```

- [ ] **Step 8: Commit**

```bash
git add Sources/OpenCodingDesktopPetCore/Settings Sources/OpenCodingDesktopPetCore/Overlay Tests/OpenCodingDesktopPetTests/OverlayPreferencesTests.swift
git commit -m "feat: persist pet overlay preferences"
```

### Task 3: Menu Bar Controller and Settings Entry

**Files:**
- Create: `Sources/OpenCodingDesktopPetCore/App/StatusMenuController.swift`
- Create: `Sources/OpenCodingDesktopPetCore/Settings/SettingsWindowController.swift`
- Modify: `Sources/OpenCodingDesktopPetCore/App/AppController.swift`
- Modify: `Sources/OpenCodingDesktopPetCore/App/AppDelegate.swift`

- [ ] **Step 1: Add status menu controller**

Create `Sources/OpenCodingDesktopPetCore/App/StatusMenuController.swift`:

```swift
import AppKit

@MainActor
public final class StatusMenuController: NSObject {
    private let statusItem: NSStatusItem
    public var onTogglePet: (() -> Void)?
    public var onOpenSettings: (() -> Void)?
    public var onReload: (() -> Void)?

    public override init() {
        self.statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        super.init()
        configure()
    }

    private func configure() {
        statusItem.button?.title = "Pet"
        let menu = NSMenu()
        let toggleItem = NSMenuItem(title: "Show/Hide Pet", action: #selector(togglePet), keyEquivalent: "")
        let settingsItem = NSMenuItem(title: "Open Settings", action: #selector(openSettings), keyEquivalent: ",")
        let reloadItem = NSMenuItem(title: "Reload Codex State", action: #selector(reload), keyEquivalent: "r")
        [toggleItem, settingsItem, reloadItem].forEach { $0.target = self }
        menu.addItem(toggleItem)
        menu.addItem(settingsItem)
        menu.addItem(reloadItem)
        menu.addItem(.separator())
        let quitItem = NSMenuItem(title: "Quit", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        quitItem.target = NSApplication.shared
        menu.addItem(quitItem)
        statusItem.menu = menu
    }

    @objc private func togglePet() {
        onTogglePet?()
    }

    @objc private func openSettings() {
        onOpenSettings?()
    }

    @objc private func reload() {
        onReload?()
    }
}
```

- [ ] **Step 2: Add minimal settings window**

Create `Sources/OpenCodingDesktopPetCore/Settings/SettingsWindowController.swift`:

```swift
import AppKit

@MainActor
public final class SettingsWindowController: NSWindowController {
    private let textView = NSTextView()

    public init() {
        let window = NSWindow(
            contentRect: NSRect(x: 320, y: 320, width: 520, height: 360),
            styleMask: [.titled, .closable, .resizable],
            backing: .buffered,
            defer: false
        )
        window.title = "Open Coding Desktop Pet Settings"
        super.init(window: window)
        configure()
    }

    @available(*, unavailable)
    public required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    public func update(text: String) {
        textView.string = text
    }

    private func configure() {
        textView.isEditable = false
        textView.font = .monospacedSystemFont(ofSize: 12, weight: .regular)
        window?.contentView = NSScrollView(frame: window?.contentView?.bounds ?? .zero)
        if let scrollView = window?.contentView as? NSScrollView {
            scrollView.documentView = textView
            scrollView.hasVerticalScroller = true
        }
    }
}
```

- [ ] **Step 3: Wire menu into app controller**

Modify `AppController`:

```swift
private let statusMenuController = StatusMenuController()
private let settingsWindowController = SettingsWindowController()

private func installStatusMenu() {
    statusMenuController.onTogglePet = { [weak self] in
        self?.overlayController.toggleVisibility()
    }
    statusMenuController.onOpenSettings = { [weak self] in
        self?.showSettings()
    }
    statusMenuController.onReload = { [weak self] in
        self?.reloadCodexState()
    }
}

private func showSettings() {
    settingsWindowController.update(text: currentDiagnosticText())
    settingsWindowController.showWindow(nil)
}
```

Add `toggleVisibility()` to `OverlayWindowController`:

```swift
public func toggleVisibility() {
    if window.isVisible {
        window.orderOut(nil)
    } else {
        window.orderFrontRegardless()
    }
}
```

- [ ] **Step 4: Verify manually and by build**

Run:

```bash
swift test
swift build
./scripts/build-app.sh
```

Manual expected:

```text
Menu bar item appears.
Show/Hide Pet toggles overlay.
Open Settings opens diagnostics window.
Quit exits app.
```

- [ ] **Step 5: Commit**

```bash
git add Sources/OpenCodingDesktopPetCore/App Sources/OpenCodingDesktopPetCore/Settings Sources/OpenCodingDesktopPetCore/Overlay
git commit -m "feat: add status menu and settings window"
```

### Task 4: Codex Status Diagnostics and Unavailable Handling

**Files:**
- Create: `Sources/OpenCodingDesktopPetCore/Diagnostics/CodexStatusDiagnostic.swift`
- Modify: `Sources/OpenCodingDesktopPetCore/Adapters/Codex/CodexStatusAdapter.swift`
- Modify: `Sources/OpenCodingDesktopPetCore/Adapters/Codex/CodexRolloutParser.swift`
- Test: `Tests/OpenCodingDesktopPetTests/CodexStatusDiagnosticTests.swift`
- Test: `Tests/OpenCodingDesktopPetTests/CodexRolloutParserTests.swift`

- [ ] **Step 1: Write diagnostic tests**

Create `Tests/OpenCodingDesktopPetTests/CodexStatusDiagnosticTests.swift`:

```swift
import Foundation
import Testing
@testable import OpenCodingDesktopPetCore

@Suite("CodexStatusDiagnostic")
struct CodexStatusDiagnosticTests {
    @Test("database missing is unavailable idle, not failed")
    func databaseMissingDiagnostic() {
        let diagnostic = CodexStatusDiagnostic(
            codexHome: URL(fileURLWithPath: "/tmp/missing", isDirectory: true),
            databasePath: nil,
            activeThreadID: nil,
            activeThreadTitle: nil,
            rolloutPath: nil,
            matchedEvent: nil,
            state: .idle,
            status: .unavailable,
            message: "Codex state database not found"
        )

        #expect(diagnostic.state == .idle)
        #expect(diagnostic.status == .unavailable)
    }
}
```

- [ ] **Step 2: Add diagnostic model**

Create `Sources/OpenCodingDesktopPetCore/Diagnostics/CodexStatusDiagnostic.swift`:

```swift
import Foundation

public enum CodexSourceStatus: String, Codable, Equatable, Sendable {
    case ok
    case unavailable
    case error
}

public struct CodexStatusDiagnostic: Equatable, Sendable {
    public var codexHome: URL
    public var databasePath: String?
    public var activeThreadID: String?
    public var activeThreadTitle: String?
    public var rolloutPath: String?
    public var matchedEvent: String?
    public var state: NormalizedPetState
    public var status: CodexSourceStatus
    public var message: String?
}
```

- [ ] **Step 3: Change missing database behavior**

Modify `CodexStatusAdapter.start()` so missing DB yields idle with diagnostic summary:

```swift
guard let database = CodexPaths.firstExistingStateDatabase(codexHome: codexHome) else {
    streamContinuation.yield(
        NormalizedSessionSnapshot(
            id: "codex-unavailable",
            title: "Codex unavailable",
            state: .idle,
            updatedAt: Date(),
            summary: "Codex state database not found"
        )
    )
    try? await Task.sleep(nanoseconds: UInt64(interval * 1_000_000_000))
    continue
}
```

Move `CodexSQLiteReader(databaseURL:)` creation inside the polling loop after this guard.

- [ ] **Step 4: Improve rollout parser with matched event**

Extend `CodexRolloutStatus`:

```swift
public struct CodexRolloutStatus: Equatable, Sendable {
    public var state: NormalizedPetState
    public var summary: String?
    public var matchedEvent: String?
}
```

When matching waiting/running/failed/review, set `matchedEvent` to the line type or fallback string:

```swift
summary = extractMessage(from: line) ?? "Waiting for user input"
matchedEvent = extractEventType(from: line) ?? "waiting"
```

- [ ] **Step 5: Add parser tests for missing and task-complete precedence**

Extend `CodexRolloutParserTests`:

```swift
@Test("task complete after running returns idle")
func taskCompleteWinsAfterRunning() {
    let jsonl = """
    {"type":"event_msg","payload":{"type":"task_started"}}
    {"type":"event_msg","payload":{"type":"task_complete","message":"done"}}
    """

    let status = CodexRolloutParser.parse(jsonl: jsonl)
    #expect(status.state == .idle)
    #expect(status.matchedEvent == "task_complete")
}
```

- [ ] **Step 6: Verify**

Run:

```bash
swift test --filter Codex
swift test
swift build
```

Expected:

```text
CodexStatusDiagnostic passed
CodexRolloutParser passed
full test suite passed
Build complete!
```

- [ ] **Step 7: Commit**

```bash
git add Sources/OpenCodingDesktopPetCore/Diagnostics Sources/OpenCodingDesktopPetCore/Adapters/Codex Tests/OpenCodingDesktopPetTests
git commit -m "feat: improve codex status diagnostics"
```

### Task 5: Pet Registry and Selection

**Files:**
- Create: `Sources/OpenCodingDesktopPetCore/Pets/PetRegistry.swift`
- Create: `Sources/OpenCodingDesktopPetCore/Pets/SelectedPetStore.swift`
- Modify: `Sources/OpenCodingDesktopPetCore/Pets/PetPackageLoader.swift`
- Modify: `Sources/OpenCodingDesktopPetCore/App/AppController.swift`
- Test: `Tests/OpenCodingDesktopPetTests/PetRegistryTests.swift`

- [ ] **Step 1: Write registry tests**

Create `Tests/OpenCodingDesktopPetTests/PetRegistryTests.swift`:

```swift
import Foundation
import Testing
@testable import OpenCodingDesktopPetCore

@Suite("PetRegistry")
struct PetRegistryTests {
    @Test("registry lists only valid pet packages")
    func listsValidPackages() throws {
        let root = try temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        try makePet(root.appendingPathComponent("valid", isDirectory: true), displayName: "Valid", hasSpritesheet: true)
        try makePet(root.appendingPathComponent("broken", isDirectory: true), displayName: "Broken", hasSpritesheet: false)

        let registry = PetRegistry(petsRoot: root)
        let pets = try registry.availablePets()

        #expect(pets.map(\.id) == ["valid"])
        #expect(pets.first?.displayName == "Valid")
    }

    private func makePet(_ url: URL, displayName: String, hasSpritesheet: Bool) throws {
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        try """
        {"displayName":"\(displayName)","spritesheetPath":"spritesheet.png"}
        """.write(to: url.appendingPathComponent("pet.json"), atomically: true, encoding: .utf8)
        if hasSpritesheet {
            FileManager.default.createFile(atPath: url.appendingPathComponent("spritesheet.png").path, contents: Data())
        }
    }

    private func temporaryDirectory() throws -> URL {
        let url = URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true)
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }
}
```

- [ ] **Step 2: Add registry model**

Create `Sources/OpenCodingDesktopPetCore/Pets/PetRegistry.swift`:

```swift
import Foundation

public struct PetRegistryEntry: Equatable, Sendable {
    public var id: String
    public var displayName: String
    public var description: String
    public var rootURL: URL
}

public final class PetRegistry {
    private let petsRoot: URL
    private let fileManager: FileManager

    public init(petsRoot: URL, fileManager: FileManager = .default) {
        self.petsRoot = petsRoot
        self.fileManager = fileManager
    }

    public func availablePets() throws -> [PetRegistryEntry] {
        guard let entries = try? fileManager.contentsOfDirectory(
            at: petsRoot,
            includingPropertiesForKeys: [.isDirectoryKey],
            options: [.skipsHiddenFiles]
        ) else {
            return []
        }

        return entries.compactMap(loadEntry).sorted { $0.id < $1.id }
    }

    private func loadEntry(_ rootURL: URL) -> PetRegistryEntry? {
        guard (try? rootURL.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true else { return nil }
        let petJSON = rootURL.appendingPathComponent("pet.json")
        guard let data = try? Data(contentsOf: petJSON),
              let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any]
        else { return nil }

        let spritesheetPath = object["spritesheetPath"] as? String
        if let spritesheetPath,
           !fileManager.fileExists(atPath: rootURL.appendingPathComponent(spritesheetPath).path) {
            return nil
        }

        let id = (object["id"] as? String) ?? rootURL.lastPathComponent
        return PetRegistryEntry(
            id: id,
            displayName: (object["displayName"] as? String) ?? id,
            description: (object["description"] as? String) ?? "",
            rootURL: rootURL
        )
    }
}
```

- [ ] **Step 3: Add selected pet store**

Create `Sources/OpenCodingDesktopPetCore/Pets/SelectedPetStore.swift`:

```swift
import Foundation

public final class SelectedPetStore {
    private let key = "OpenCodingDesktopPet.selectedPetID"
    private let userDefaults: UserDefaults

    public init(userDefaults: UserDefaults = .standard) {
        self.userDefaults = userDefaults
    }

    public func selectedPetID() -> String? {
        userDefaults.string(forKey: key)
    }

    public func save(selectedPetID: String?) {
        userDefaults.set(selectedPetID, forKey: key)
    }
}
```

- [ ] **Step 4: Update package loading order**

Modify `PetPackageLoader.loadBestAvailablePackage()` to use:

1. `OPEN_CODING_DESKTOP_PET_PACKAGE`
2. selected pet ID from `SelectedPetStore`
3. first valid `PetRegistry` entry
4. placeholder

Implementation skeleton:

```swift
let codexPets = CodexPaths.defaultCodexHome().appendingPathComponent("pets", isDirectory: true)
let registry = PetRegistry(petsRoot: codexPets)
let selectedStore = SelectedPetStore()
let entries = (try? registry.availablePets()) ?? []

if let selected = selectedStore.selectedPetID(),
   let entry = entries.first(where: { $0.id == selected }),
   let package = try? loadPackage(at: entry.rootURL) {
    return package
}

if let first = entries.first, let package = try? loadPackage(at: first.rootURL) {
    return package
}
```

- [ ] **Step 5: Verify**

Run:

```bash
swift test --filter PetRegistry
swift test --filter PetPackageLoader
swift test
swift build
```

- [ ] **Step 6: Commit**

```bash
git add Sources/OpenCodingDesktopPetCore/Pets Tests/OpenCodingDesktopPetTests/PetRegistryTests.swift
git commit -m "feat: add pet registry and selection"
```

### Task 6: Spritesheet Parity States and Atlas Validation

**Files:**
- Modify: `Sources/OpenCodingDesktopPetCore/State/NormalizedState.swift`
- Modify: `Sources/OpenCodingDesktopPetCore/Animation/SpritesheetAnimator.swift`
- Modify: `Sources/OpenCodingDesktopPetCore/Animation/AnimationEngine.swift`
- Test: `Tests/OpenCodingDesktopPetTests/SpritesheetParityTests.swift`

- [ ] **Step 1: Add parity state tests**

Create `Tests/OpenCodingDesktopPetTests/SpritesheetParityTests.swift`:

```swift
import Foundation
import Testing
@testable import OpenCodingDesktopPetCore

@Suite("SpritesheetParity")
struct SpritesheetParityTests {
    @Test("Codex expressive rows match known atlas")
    func expressiveRows() {
        let waving = SpritesheetAnimator.codexFrames(for: .waving)
        let jumping = SpritesheetAnimator.codexFrames(for: .jumping)

        #expect(waving.count == 4)
        #expect(waving.allSatisfy { $0.row == 3 })
        #expect(jumping.count == 5)
        #expect(jumping.allSatisfy { $0.row == 4 })
    }

    @Test("contents rect can use CSS top-origin atlas coordinates")
    func topOriginContentsRect() {
        let rect = SpritesheetAnimator.contentsRect(
            frame: SpritesheetFrame(row: 0, column: 0, duration: 0.1),
            geometry: .init(columns: 8, rows: 9, cellWidth: 192, cellHeight: 208),
            origin: .topLeft
        )

        #expect(abs(rect.origin.y - (8.0 / 9.0)) < 0.0001)
    }
}
```

- [ ] **Step 2: Add expressive states**

Modify `NormalizedPetState`:

```swift
case waving
case jumping
```

Priority:

```swift
case .waving, .jumping:
    return 25
```

Keep `waiting`, `failed`, and drag priorities above expressive states.

- [ ] **Step 3: Add atlas origin enum**

Modify `SpritesheetAnimator`:

```swift
public enum SpritesheetOrigin: Sendable {
    case topLeft
    case bottomLeft
}
```

Update `contentsRect`:

```swift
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
```

- [ ] **Step 4: Add waving and jumping frames**

Modify `codexFrames(for:)`:

```swift
case .waving:
    return rowFrames(row: 3, count: 4, duration: 0.140, finalDuration: 0.240)
case .jumping:
    return rowFrames(row: 4, count: 5, duration: 0.120, finalDuration: 0.220)
```

- [ ] **Step 5: Update existing contents rect tests**

Change existing `SpritesheetAnimatorTests.contentsRect` expected `y` from `4.0 / 9.0` to `(9.0 - 4.0 - 1.0) / 9.0` if visual verification confirms Core Animation needs top-origin conversion. If screenshot verification contradicts this, keep bottom-origin and set `origin: .bottomLeft` for Codex compatibility.

- [ ] **Step 6: Verify**

Run:

```bash
swift test --filter Spritesheet
swift test
swift build
```

- [ ] **Step 7: Commit**

```bash
git add Sources/OpenCodingDesktopPetCore/State Sources/OpenCodingDesktopPetCore/Animation Tests/OpenCodingDesktopPetTests
git commit -m "feat: improve codex spritesheet parity"
```

### Task 7: Live Parity Verification Harness

**Files:**
- Create: `Sources/OpenCodingDesktopPetCore/Verification/ParityArtifactWriter.swift`
- Create: `scripts/parity-smoke.sh`
- Modify: `README.md`
- Directory: `artifacts/parity/.gitkeep`

- [ ] **Step 1: Add artifact writer**

Create `Sources/OpenCodingDesktopPetCore/Verification/ParityArtifactWriter.swift`:

```swift
import Foundation

public struct ParityVerificationRecord: Codable, Equatable, Sendable {
    public var date: Date
    public var scenario: String
    public var expectedState: NormalizedPetState
    public var observedState: NormalizedPetState
    public var notes: String
}

public enum ParityArtifactWriter {
    public static func write(
        _ records: [ParityVerificationRecord],
        to url: URL
    ) throws {
        let data = try JSONEncoder().encode(records)
        try FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        try data.write(to: url)
    }
}
```

- [ ] **Step 2: Add smoke script**

Create `scripts/parity-smoke.sh`:

```bash
#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

swift test
swift build
./scripts/build-app.sh

mkdir -p artifacts/parity
cat > artifacts/parity/manual-checklist.md <<'MARKDOWN'
# Codex Pet Parity Manual Checklist

- [ ] Codex idle -> OpenCodingDesktopPet idle
- [ ] Codex running command -> OpenCodingDesktopPet running
- [ ] Codex waiting approval -> OpenCodingDesktopPet waiting
- [ ] Codex failure -> OpenCodingDesktopPet failed
- [ ] Codex complete -> OpenCodingDesktopPet idle or review
- [ ] Screenshot saved: codex-idle.png
- [ ] Screenshot saved: open-pet-idle.png
- [ ] Screenshot saved: codex-running.png
- [ ] Screenshot saved: open-pet-running.png
- [ ] Screenshot saved: codex-waiting.png
- [ ] Screenshot saved: open-pet-waiting.png
- [ ] Screenshot saved: codex-failed.png
- [ ] Screenshot saved: open-pet-failed.png
- [ ] Screenshot saved: codex-review.png
- [ ] Screenshot saved: open-pet-review.png
MARKDOWN

echo "Parity smoke prerequisites passed. Complete artifacts/parity/manual-checklist.md manually."
```

- [ ] **Step 3: Add artifact directory**

Run:

```bash
mkdir -p artifacts/parity
touch artifacts/parity/.gitkeep
chmod +x scripts/parity-smoke.sh
```

- [ ] **Step 4: Document parity gate**

Add to `README.md`:

```markdown
## Codex Pet Parity Verification

```bash
./scripts/parity-smoke.sh
```

After the script passes, complete `artifacts/parity/manual-checklist.md` with real Codex screenshots before claiming full parity.
```

- [ ] **Step 5: Verify**

Run:

```bash
./scripts/parity-smoke.sh
```

Expected:

```text
Parity smoke prerequisites passed. Complete artifacts/parity/manual-checklist.md manually.
```

- [ ] **Step 6: Commit**

```bash
git add Sources/OpenCodingDesktopPetCore/Verification scripts/parity-smoke.sh artifacts/parity/.gitkeep README.md
git commit -m "test: add codex pet parity verification harness"
```

### Task 8: Parity Gate Review

**Files:**
- Modify: `docs/codex-pet-parity-roadmap.md`
- Create: `artifacts/parity/parity-report.md`

- [ ] **Step 1: Run automated parity checks**

Run:

```bash
swift test
swift build
./scripts/build-app.sh
./scripts/parity-smoke.sh
```

Expected:

```text
Output contains `Test run with` and `passed`
Build complete!
Built /Users/tashima_meru/Develop/Open-Coding-Desktop-Pet/.build/OpenCodingDesktopPet.app
Parity smoke prerequisites passed. Complete artifacts/parity/manual-checklist.md manually.
```

- [ ] **Step 2: Complete live checklist**

Open Codex Desktop and run real scenarios. Save screenshots under:

```text
artifacts/parity/
  codex-idle.png
  open-pet-idle.png
  codex-running.png
  open-pet-running.png
  codex-waiting.png
  open-pet-waiting.png
  codex-failed.png
  open-pet-failed.png
  codex-review.png
  open-pet-review.png
```

- [ ] **Step 3: Write parity report**

Create `artifacts/parity/parity-report.md`:

```markdown
# Codex Pet Parity Report

## Automated Verification

- `swift test`: passed
- `swift build`: passed
- `./scripts/build-app.sh`: passed
- `./scripts/parity-smoke.sh`: passed

## Live Scenarios

| Scenario | Expected | Observed | Evidence |
|---|---|---|---|
| Codex idle | idle | idle | `artifacts/parity/open-pet-idle.png` |
| Codex running command | running | running | `artifacts/parity/open-pet-running.png` |
| Codex waiting approval | waiting | waiting | `artifacts/parity/open-pet-waiting.png` |
| Codex failure | failed | failed | `artifacts/parity/open-pet-failed.png` |
| Codex complete | idle/review | idle/review | `artifacts/parity/open-pet-review.png` |

## Remaining Differences

- State here any visual or behavioral difference that remains after parity work.
```

- [ ] **Step 4: Update roadmap status**

In `docs/codex-pet-parity-roadmap.md`, add:

```markdown
## Parity Gate Status

Parity gate passed on YYYY-MM-DD with evidence in `artifacts/parity/parity-report.md`.
```

Use the actual date when executing.

- [ ] **Step 5: Commit**

```bash
git add docs/codex-pet-parity-roadmap.md artifacts/parity
git commit -m "docs: record codex pet parity verification"
```

Only after this task is complete may extension tasks begin.

---

## Extension Stage

### Task 9: Interaction Event Core

**Files:**
- Create: `Sources/OpenCodingDesktopPetCore/Interaction/InteractionEvent.swift`
- Create: `Sources/OpenCodingDesktopPetCore/Interaction/InteractionEventBus.swift`
- Create: `Sources/OpenCodingDesktopPetCore/Interaction/InteractionPolicyEngine.swift`
- Test: `Tests/OpenCodingDesktopPetTests/InteractionEventTests.swift`

- [ ] **Step 1: Write policy tests**

Create `Tests/OpenCodingDesktopPetTests/InteractionEventTests.swift`:

```swift
import Foundation
import Testing
@testable import OpenCodingDesktopPetCore

@Suite("InteractionEvent")
struct InteractionEventTests {
    @Test("running command maps to running pet action")
    func commandRunningMapsToRunning() {
        let engine = InteractionPolicyEngine()
        let event = InteractionEvent(
            id: "1",
            source: .terminal,
            activity: .testing,
            phase: .started,
            occurredAt: Date(timeIntervalSince1970: 1_000),
            projectPath: "/tmp/project",
            commandSummary: "swift test"
        )

        let action = engine.resolve(event: event)

        #expect(action.visualState == .running)
        #expect(action.semanticActivity == .testing)
    }
}
```

- [ ] **Step 2: Add event types**

Create `Sources/OpenCodingDesktopPetCore/Interaction/InteractionEvent.swift`:

```swift
import Foundation

public enum InteractionSource: String, Codable, Sendable {
    case codex
    case claudeCode
    case terminal
    case process
}

public enum SemanticActivity: String, Codable, Sendable {
    case editing
    case runningCommand
    case installing
    case building
    case testing
    case linting
    case debugging
    case gitReviewing
    case shipping
    case remoteRisk
    case blocked
    case success
}

public enum InteractionPhase: String, Codable, Sendable {
    case started
    case updated
    case finished
    case failed
}

public struct InteractionEvent: Codable, Equatable, Sendable {
    public var id: String
    public var source: InteractionSource
    public var activity: SemanticActivity
    public var phase: InteractionPhase
    public var occurredAt: Date
    public var projectPath: String?
    public var commandSummary: String?
}

public struct PetAction: Equatable, Sendable {
    public var visualState: NormalizedPetState
    public var semanticActivity: SemanticActivity
    public var message: String?
}
```

- [ ] **Step 3: Add policy engine**

Create `Sources/OpenCodingDesktopPetCore/Interaction/InteractionPolicyEngine.swift`:

```swift
import Foundation

public struct InteractionPolicyEngine {
    public init() {}

    public func resolve(event: InteractionEvent) -> PetAction {
        let visualState: NormalizedPetState
        switch event.phase {
        case .failed:
            visualState = .failed
        case .finished:
            visualState = event.activity == .success ? .jumping : .idle
        case .started, .updated:
            visualState = event.activity == .blocked ? .waiting : .running
        }

        return PetAction(
            visualState: visualState,
            semanticActivity: event.activity,
            message: event.commandSummary
        )
    }
}
```

- [ ] **Step 4: Add event bus**

Create `Sources/OpenCodingDesktopPetCore/Interaction/InteractionEventBus.swift`:

```swift
import Foundation

@MainActor
public final class InteractionEventBus {
    public let events: AsyncStream<InteractionEvent>
    private let continuation: AsyncStream<InteractionEvent>.Continuation

    public init() {
        let stream = AsyncStream.makeStream(of: InteractionEvent.self)
        self.events = stream.stream
        self.continuation = stream.continuation
    }

    public func publish(_ event: InteractionEvent) {
        continuation.yield(event)
    }
}
```

- [ ] **Step 5: Verify and commit**

```bash
swift test --filter InteractionEvent
swift test
swift build
git add Sources/OpenCodingDesktopPetCore/Interaction Tests/OpenCodingDesktopPetTests/InteractionEventTests.swift
git commit -m "feat: add interaction event core"
```

### Task 10: Command Classifier and Shell Event Adapter

**Files:**
- Create: `Sources/OpenCodingDesktopPetCore/Interaction/CommandClassifier.swift`
- Create: `Sources/OpenCodingDesktopPetCore/Adapters/Terminal/ShellIntegrationAdapter.swift`
- Create: `scripts/install-shell-hook.sh`
- Test: `Tests/OpenCodingDesktopPetTests/CommandClassifierTests.swift`

- [ ] **Step 1: Write classifier tests**

Create `Tests/OpenCodingDesktopPetTests/CommandClassifierTests.swift`:

```swift
import Testing
@testable import OpenCodingDesktopPetCore

@Suite("CommandClassifier")
struct CommandClassifierTests {
    @Test("classifies common build and test commands")
    func classifiesCommands() {
        let classifier = CommandClassifier()
        #expect(classifier.classify("swift test") == .testing)
        #expect(classifier.classify("npm run build") == .building)
        #expect(classifier.classify("pnpm install") == .installing)
        #expect(classifier.classify("git push --force") == .remoteRisk)
        #expect(classifier.classify("ssh prod-box") == .remoteRisk)
    }
}
```

- [ ] **Step 2: Implement classifier**

Create `Sources/OpenCodingDesktopPetCore/Interaction/CommandClassifier.swift`:

```swift
import Foundation

public struct CommandClassifier {
    public init() {}

    public func classify(_ command: String) -> SemanticActivity {
        let text = command.lowercased()
        if text.contains("push --force") || text.hasPrefix("ssh ") || text.contains("rm -rf") {
            return .remoteRisk
        }
        if text.contains(" test") || text.hasSuffix("test") || text.contains("pytest") || text.contains("vitest") {
            return .testing
        }
        if text.contains(" build") || text.contains("xcodebuild") || text.contains("go build") {
            return .building
        }
        if text.contains(" install") || text.contains("go mod download") {
            return .installing
        }
        if text.hasPrefix("git ") {
            return .gitReviewing
        }
        return .runningCommand
    }
}
```

- [ ] **Step 3: Implement shell adapter reading JSONL**

Create `Sources/OpenCodingDesktopPetCore/Adapters/Terminal/ShellIntegrationAdapter.swift`:

```swift
import Foundation

public struct ShellCommandEvent: Codable, Equatable, Sendable {
    public var source: String
    public var sessionId: String
    public var cwd: String
    public var command: String
    public var phase: String
    public var startedAt: Date?
    public var finishedAt: Date?
    public var exitCode: Int32?
}

public struct ShellIntegrationAdapter {
    private let eventLogURL: URL
    private let classifier: CommandClassifier

    public init(
        eventLogURL: URL = URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent(".open-coding-pet/events.jsonl"),
        classifier: CommandClassifier = CommandClassifier()
    ) {
        self.eventLogURL = eventLogURL
        self.classifier = classifier
    }

    public func parse(line: String) -> InteractionEvent? {
        guard let data = line.data(using: .utf8),
              let shellEvent = try? JSONDecoder().decode(ShellCommandEvent.self, from: data)
        else { return nil }

        let phase: InteractionPhase
        if shellEvent.phase == "finished" {
            phase = shellEvent.exitCode == 0 ? .finished : .failed
        } else {
            phase = .started
        }

        return InteractionEvent(
            id: "\(shellEvent.sessionId)-\(shellEvent.phase)-\(shellEvent.command.hashValue)",
            source: .terminal,
            activity: classifier.classify(shellEvent.command),
            phase: phase,
            occurredAt: shellEvent.finishedAt ?? shellEvent.startedAt ?? Date(),
            projectPath: shellEvent.cwd,
            commandSummary: redact(shellEvent.command)
        )
    }

    private func redact(_ command: String) -> String {
        command
            .replacingOccurrences(of: #"(?i)(token|password|secret|key)=\S+"#, with: "$1=<redacted>", options: .regularExpression)
    }
}
```

- [ ] **Step 4: Add shell hook installer**

Create `scripts/install-shell-hook.sh`:

```bash
#!/usr/bin/env bash
set -euo pipefail

EVENT_DIR="$HOME/.open-coding-pet"
EVENT_FILE="$EVENT_DIR/events.jsonl"
mkdir -p "$EVENT_DIR"
touch "$EVENT_FILE"

cat <<'ZSH'
Add the following to ~/.zshrc:

open_coding_pet_preexec() {
  OPEN_CODING_PET_LAST_CMD="$1"
  printf '{"source":"shell","sessionId":"%s","cwd":"%s","command":"%s","phase":"started","startedAt":"%s"}\n' \
    "$$" "$PWD" "${1//\"/\\\"}" "$(date -u +"%Y-%m-%dT%H:%M:%SZ")" >> "$HOME/.open-coding-pet/events.jsonl"
}

open_coding_pet_precmd() {
  local exit_code=$?
  if [[ -n "${OPEN_CODING_PET_LAST_CMD:-}" ]]; then
    printf '{"source":"shell","sessionId":"%s","cwd":"%s","command":"%s","phase":"finished","exitCode":%s,"finishedAt":"%s"}\n' \
      "$$" "$PWD" "${OPEN_CODING_PET_LAST_CMD//\"/\\\"}" "$exit_code" "$(date -u +"%Y-%m-%dT%H:%M:%SZ")" >> "$HOME/.open-coding-pet/events.jsonl"
    unset OPEN_CODING_PET_LAST_CMD
  fi
}

autoload -Uz add-zsh-hook
add-zsh-hook preexec open_coding_pet_preexec
add-zsh-hook precmd open_coding_pet_precmd
ZSH
```

- [ ] **Step 5: Verify and commit**

```bash
chmod +x scripts/install-shell-hook.sh
swift test --filter CommandClassifier
swift test
swift build
git add Sources/OpenCodingDesktopPetCore/Interaction Sources/OpenCodingDesktopPetCore/Adapters/Terminal scripts/install-shell-hook.sh Tests/OpenCodingDesktopPetTests/CommandClassifierTests.swift
git commit -m "feat: add terminal command classification"
```

### Task 11: Language Context Adapter

**Files:**
- Create: `Sources/OpenCodingDesktopPetCore/Adapters/Project/LanguageContextAdapter.swift`
- Test: `Tests/OpenCodingDesktopPetTests/LanguageContextAdapterTests.swift`

- [ ] **Step 1: Write tests**

Create `Tests/OpenCodingDesktopPetTests/LanguageContextAdapterTests.swift`:

```swift
import Foundation
import Testing
@testable import OpenCodingDesktopPetCore

@Suite("LanguageContextAdapter")
struct LanguageContextAdapterTests {
    @Test("detects package json as TypeScript project")
    func detectsTypeScriptProject() throws {
        let root = try temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        FileManager.default.createFile(atPath: root.appendingPathComponent("package.json").path, contents: Data())

        let context = LanguageContextAdapter().detect(projectURL: root)

        #expect(context.primaryLanguage == .typescript)
        #expect(context.packageManager == "npm")
    }

    private func temporaryDirectory() throws -> URL {
        let url = URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true)
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }
}
```

- [ ] **Step 2: Implement adapter**

Create `Sources/OpenCodingDesktopPetCore/Adapters/Project/LanguageContextAdapter.swift`:

```swift
import Foundation

public enum CodingLanguage: String, Codable, Equatable, Sendable {
    case typescript
    case python
    case go
    case java
    case swift
    case unknown
}

public struct ProjectContext: Codable, Equatable, Sendable {
    public var primaryLanguage: CodingLanguage
    public var framework: String?
    public var packageManager: String?
    public var testRunner: String?
    public var buildTool: String?
}

public struct LanguageContextAdapter {
    private let fileManager: FileManager

    public init(fileManager: FileManager = .default) {
        self.fileManager = fileManager
    }

    public func detect(projectURL: URL) -> ProjectContext {
        if exists("package.json", in: projectURL) {
            return ProjectContext(primaryLanguage: .typescript, framework: nil, packageManager: "npm", testRunner: "vitest", buildTool: "npm")
        }
        if exists("pyproject.toml", in: projectURL) {
            return ProjectContext(primaryLanguage: .python, framework: nil, packageManager: "pip", testRunner: "pytest", buildTool: nil)
        }
        if exists("go.mod", in: projectURL) {
            return ProjectContext(primaryLanguage: .go, framework: nil, packageManager: "go", testRunner: "go test", buildTool: "go build")
        }
        if exists("pom.xml", in: projectURL) || exists("build.gradle", in: projectURL) {
            return ProjectContext(primaryLanguage: .java, framework: nil, packageManager: nil, testRunner: nil, buildTool: exists("pom.xml", in: projectURL) ? "maven" : "gradle")
        }
        if exists("Package.swift", in: projectURL) {
            return ProjectContext(primaryLanguage: .swift, framework: nil, packageManager: "swiftpm", testRunner: "swift test", buildTool: "swift build")
        }
        return ProjectContext(primaryLanguage: .unknown, framework: nil, packageManager: nil, testRunner: nil, buildTool: nil)
    }

    private func exists(_ name: String, in root: URL) -> Bool {
        fileManager.fileExists(atPath: root.appendingPathComponent(name).path)
    }
}
```

- [ ] **Step 3: Verify and commit**

```bash
swift test --filter LanguageContextAdapter
swift test
swift build
git add Sources/OpenCodingDesktopPetCore/Adapters/Project Tests/OpenCodingDesktopPetTests/LanguageContextAdapterTests.swift
git commit -m "feat: detect project language context"
```

### Task 12: Pet Asset Import CLI

**Files:**
- Modify: `Package.swift`
- Create: `Sources/PetCtl/main.swift`
- Create: `Sources/PetCtl/ImportVideoCommand.swift`
- Create: `Sources/PetCtl/ValidatePackageCommand.swift`
- Create: `Sources/OpenCodingDesktopPetCore/Assets/PetAssetRecipe.swift`
- Create: `Sources/OpenCodingDesktopPetCore/Assets/AssetQualityReport.swift`
- Create: `Sources/OpenCodingDesktopPetCore/Assets/AssetPackageWriter.swift`
- Test: `Tests/OpenCodingDesktopPetTests/PetAssetRecipeTests.swift`

- [ ] **Step 1: Add CLI target to package**

Modify `Package.swift` products and targets:

```swift
.executable(name: "petctl", targets: ["PetCtl"])
```

```swift
.executableTarget(
    name: "PetCtl",
    dependencies: ["OpenCodingDesktopPetCore"]
)
```

- [ ] **Step 2: Add asset recipe tests**

Create `Tests/OpenCodingDesktopPetTests/PetAssetRecipeTests.swift`:

```swift
import Testing
@testable import OpenCodingDesktopPetCore

@Suite("PetAssetRecipe")
struct PetAssetRecipeTests {
    @Test("recipe encodes looped green-screen state")
    func recipeEncoding() throws {
        let recipe = PetAssetRecipe(
            petId: "meru",
            states: [
                PetAssetStateRecipe(
                    name: "running",
                    motion: "typing quickly",
                    durationSeconds: 5,
                    loop: true,
                    backgroundColor: "00FF00",
                    firstFrameEqualsLastFrame: true
                )
            ]
        )

        let data = try JSONEncoder().encode(recipe)
        let decoded = try JSONDecoder().decode(PetAssetRecipe.self, from: data)

        #expect(decoded.petId == "meru")
        #expect(decoded.states.first?.loop == true)
    }
}
```

- [ ] **Step 3: Add asset recipe models**

Create `Sources/OpenCodingDesktopPetCore/Assets/PetAssetRecipe.swift`:

```swift
import Foundation

public struct PetAssetRecipe: Codable, Equatable, Sendable {
    public var petId: String
    public var states: [PetAssetStateRecipe]
}

public struct PetAssetStateRecipe: Codable, Equatable, Sendable {
    public var name: String
    public var motion: String
    public var durationSeconds: Int
    public var loop: Bool
    public var backgroundColor: String
    public var firstFrameEqualsLastFrame: Bool
}
```

- [ ] **Step 4: Add quality report model**

Create `Sources/OpenCodingDesktopPetCore/Assets/AssetQualityReport.swift`:

```swift
import Foundation

public struct AssetQualityReport: Codable, Equatable, Sendable {
    public var state: String
    public var loopSeamScore: Double
    public var alphaCoverage: Double
    public var greenSpillScore: Double
    public var frameCount: Int
    public var fps: Double
    public var warnings: [String]
}
```

- [ ] **Step 5: Add package writer**

Create `Sources/OpenCodingDesktopPetCore/Assets/AssetPackageWriter.swift`:

```swift
import Foundation

public struct AssetPackageWriter {
    public init() {}

    public func writeAnimationManifest(
        packageURL: URL,
        state: NormalizedPetState,
        frameDirectory: String,
        fps: Double
    ) throws {
        let stateDirectory = packageURL
            .appendingPathComponent("animations", isDirectory: true)
            .appendingPathComponent(directoryName(for: state), isDirectory: true)
        try FileManager.default.createDirectory(at: stateDirectory, withIntermediateDirectories: true)
        let manifest = AnimationManifest(
            type: .frameSequence,
            file: frameDirectory,
            fps: fps,
            loopMode: .loop,
            scaleMode: .fit,
            state: state
        )
        let data = try JSONEncoder().encode(manifest)
        try data.write(to: stateDirectory.appendingPathComponent("animation.json"))
    }

    private func directoryName(for state: NormalizedPetState) -> String {
        switch state {
        case .draggingLeft: return "dragging-left"
        case .draggingRight: return "dragging-right"
        default: return state.rawValue
        }
    }
}
```

- [ ] **Step 6: Add CLI skeleton**

Create `Sources/PetCtl/main.swift`:

```swift
import Foundation
import OpenCodingDesktopPetCore

let arguments = Array(CommandLine.arguments.dropFirst())
guard let command = arguments.first else {
    print("Usage: petctl validate <package> | import-video --state running --input video.mp4 --package <package>")
    exit(2)
}

switch command {
case "validate":
    try ValidatePackageCommand(arguments: Array(arguments.dropFirst())).run()
case "import-video":
    try ImportVideoCommand(arguments: Array(arguments.dropFirst())).run()
default:
    print("Unknown command: \(command)")
    exit(2)
}
```

Create `Sources/PetCtl/ValidatePackageCommand.swift`:

```swift
import Foundation
import OpenCodingDesktopPetCore

struct ValidatePackageCommand {
    var arguments: [String]

    func run() throws {
        guard let path = arguments.first else {
            print("Usage: petctl validate <package>")
            exit(2)
        }
        let package = try PetPackageLoader().loadPackage(at: URL(fileURLWithPath: path, isDirectory: true))
        print("valid package: \(package.displayName)")
    }
}
```

Create `Sources/PetCtl/ImportVideoCommand.swift`:

```swift
import Foundation

enum ImportVideoCommandError: Error, Equatable {
    case missingValue(String)
}

struct ImportVideoCommand {
    var arguments: [String]

    func run() throws {
        let options = try parseOptions(arguments)
        print("ready to import \(options.inputPath) as \(options.stateRawValue) into \(options.packagePath)")
    }

    private func parseOptions(_ arguments: [String]) throws -> ImportVideoOptions {
        var state: String?
        var input: String?
        var package: String?
        var keyColor = "00FF00"
        var fps = 30.0

        var index = 0
        while index < arguments.count {
            let key = arguments[index]
            guard index + 1 < arguments.count else { throw ImportVideoCommandError.missingValue(key) }
            let value = arguments[index + 1]
            switch key {
            case "--state": state = value
            case "--input": input = value
            case "--package": package = value
            case "--key-color": keyColor = value
            case "--fps": fps = Double(value) ?? 30
            default: break
            }
            index += 2
        }

        guard let state else { throw ImportVideoCommandError.missingValue("--state") }
        guard let input else { throw ImportVideoCommandError.missingValue("--input") }
        guard let package else { throw ImportVideoCommandError.missingValue("--package") }

        return ImportVideoOptions(
            stateRawValue: state,
            inputPath: input,
            packagePath: package,
            keyColor: keyColor,
            fps: fps
        )
    }
}

struct ImportVideoOptions: Equatable {
    var stateRawValue: String
    var inputPath: String
    var packagePath: String
    var keyColor: String
    var fps: Double
}
```

- [ ] **Step 7: Verify and commit**

```bash
swift test --filter PetAssetRecipe
swift build --product petctl
swift run petctl
git add Package.swift Sources/OpenCodingDesktopPetCore/Assets Sources/PetCtl Tests/OpenCodingDesktopPetTests/PetAssetRecipeTests.swift
git commit -m "feat: scaffold pet asset import cli"
```

### Task 13: FFmpeg Video Import and Quality Report

**Files:**
- Create: `Sources/OpenCodingDesktopPetCore/Assets/FFmpegVideoImporter.swift`
- Modify: `Sources/PetCtl/ImportVideoCommand.swift`
- Modify: `Sources/OpenCodingDesktopPetCore/Assets/AssetPackageWriter.swift`
- Test: `Tests/OpenCodingDesktopPetTests/FFmpegVideoImporterTests.swift`

- [ ] **Step 1: Write importer command construction tests**

Create `Tests/OpenCodingDesktopPetTests/FFmpegVideoImporterTests.swift`:

```swift
import Foundation
import Testing
@testable import OpenCodingDesktopPetCore

@Suite("FFmpegVideoImporter")
struct FFmpegVideoImporterTests {
    @Test("builds colorkey extraction command")
    func buildsCommand() throws {
        let importer = FFmpegVideoImporter()
        let command = importer.makeExtractionCommand(
            inputURL: URL(fileURLWithPath: "/tmp/input.mp4"),
            outputDirectory: URL(fileURLWithPath: "/tmp/frames", isDirectory: true),
            keyColor: "00FF00",
            similarity: 0.28,
            blend: 0.12,
            fps: 30
        )

        #expect(command.executable.path == "/usr/bin/env")
        #expect(command.arguments.contains("ffmpeg"))
        #expect(command.arguments.contains("-i"))
        #expect(command.arguments.contains("/tmp/input.mp4"))
        #expect(command.arguments.contains { $0.contains("colorkey=0x00FF00:0.28:0.12") })
        #expect(command.arguments.contains { $0.contains("fps=30") })
    }
}
```

- [ ] **Step 2: Add FFmpeg importer**

Create `Sources/OpenCodingDesktopPetCore/Assets/FFmpegVideoImporter.swift`:

```swift
import Foundation

public struct FFmpegCommand: Equatable, Sendable {
    public var executable: URL
    public var arguments: [String]
}

public enum FFmpegVideoImporterError: Error, Equatable {
    case ffmpegFailed(String)
}

public struct FFmpegVideoImporter {
    public init() {}

    public func makeExtractionCommand(
        inputURL: URL,
        outputDirectory: URL,
        keyColor: String,
        similarity: Double,
        blend: Double,
        fps: Double
    ) -> FFmpegCommand {
        let outputPattern = outputDirectory.appendingPathComponent("%04d.png").path
        return FFmpegCommand(
            executable: URL(fileURLWithPath: "/usr/bin/env"),
            arguments: [
                "ffmpeg",
                "-y",
                "-i", inputURL.path,
                "-vf", "fps=\(Int(fps)),colorkey=0x\(keyColor):\(similarity):\(blend),format=rgba",
                outputPattern
            ]
        )
    }

    public func extractFrames(
        inputURL: URL,
        outputDirectory: URL,
        keyColor: String,
        similarity: Double = 0.28,
        blend: Double = 0.12,
        fps: Double = 30
    ) throws {
        try FileManager.default.createDirectory(at: outputDirectory, withIntermediateDirectories: true)
        let command = makeExtractionCommand(
            inputURL: inputURL,
            outputDirectory: outputDirectory,
            keyColor: keyColor,
            similarity: similarity,
            blend: blend,
            fps: fps
        )
        let process = Process()
        process.executableURL = command.executable
        process.arguments = command.arguments
        let stderr = Pipe()
        process.standardError = stderr
        try process.run()
        process.waitUntilExit()
        guard process.terminationStatus == 0 else {
            let errorText = String(data: stderr.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
            throw FFmpegVideoImporterError.ffmpegFailed(errorText)
        }
    }
}
```

- [ ] **Step 3: Connect import command to importer and package writer**

Replace `ImportVideoCommand.run()`:

```swift
func run() throws {
    let options = try parseOptions(arguments)
    guard let state = NormalizedPetState(rawValue: options.stateRawValue) else {
        print("Unknown state: \(options.stateRawValue)")
        exit(2)
    }

    let packageURL = URL(fileURLWithPath: options.packagePath, isDirectory: true)
    let frameDirectoryName = "animations/\(options.stateRawValue)/frames"
    let frameDirectoryURL = packageURL.appendingPathComponent(frameDirectoryName, isDirectory: true)

    try FFmpegVideoImporter().extractFrames(
        inputURL: URL(fileURLWithPath: options.inputPath),
        outputDirectory: frameDirectoryURL,
        keyColor: options.keyColor,
        fps: options.fps
    )

    try AssetPackageWriter().writeAnimationManifest(
        packageURL: packageURL,
        state: state,
        frameDirectory: frameDirectoryName,
        fps: options.fps
    )

    let report = AssetQualityReport(
        state: options.stateRawValue,
        loopSeamScore: 0,
        alphaCoverage: 0,
        greenSpillScore: 0,
        frameCount: try FrameSequenceLayerAnimator.frameURLs(in: frameDirectoryURL).count,
        fps: options.fps,
        warnings: ["Frame count was recorded. Alpha coverage and green spill are intentionally reported as 0 in this first CLI slice."]
    )
    let data = try JSONEncoder().encode(report)
    try data.write(to: packageURL.appendingPathComponent("animations/\(options.stateRawValue)/asset-report.json"))
    print("imported \(report.frameCount) frames for \(options.stateRawValue)")
}
```

- [ ] **Step 4: Verify without requiring FFmpeg runtime**

Run:

```bash
swift test --filter FFmpegVideoImporter
swift test
swift build --product petctl
```

Expected:

```text
Suite "FFmpegVideoImporter" passed
full test suite passed
Build complete!
```

- [ ] **Step 5: Manual verify with FFmpeg installed**

Run with a real green-screen video:

```bash
swift run petctl import-video \
  --state running \
  --input /absolute/path/to/running-green.mp4 \
  --key-color 00FF00 \
  --fps 30 \
  --package /absolute/path/to/pet
```

Expected files:

```text
/absolute/path/to/pet/animations/running/frames/0001.png
/absolute/path/to/pet/animations/running/animation.json
/absolute/path/to/pet/animations/running/asset-report.json
```

- [ ] **Step 6: Commit**

```bash
git add Sources/OpenCodingDesktopPetCore/Assets Sources/PetCtl Tests/OpenCodingDesktopPetTests/FFmpegVideoImporterTests.swift
git commit -m "feat: import green-screen pet videos"
```

### Task 14: Pet Asset Factory Skill

**Files:**
- Create: `skills/pet-asset-factory/SKILL.md`
- Create: `skills/pet-asset-factory/templates/asset-recipe.schema.json`
- Create: `skills/pet-asset-factory/templates/prompts.md`
- Create: `skills/pet-asset-factory/scripts/validate_recipe.py`

- [ ] **Step 1: Add recipe schema**

Create `skills/pet-asset-factory/templates/asset-recipe.schema.json`:

```json
{
  "$schema": "https://json-schema.org/draft/2020-12/schema",
  "type": "object",
  "required": ["petId", "states"],
  "properties": {
    "petId": { "type": "string" },
    "states": {
      "type": "array",
      "items": {
        "type": "object",
        "required": ["name", "motion", "durationSeconds", "loop", "backgroundColor", "firstFrameEqualsLastFrame"],
        "properties": {
          "name": { "type": "string" },
          "motion": { "type": "string" },
          "durationSeconds": { "type": "integer", "minimum": 1 },
          "loop": { "type": "boolean" },
          "backgroundColor": { "type": "string", "pattern": "^[0-9A-Fa-f]{6}$" },
          "firstFrameEqualsLastFrame": { "type": "boolean" }
        }
      }
    }
  }
}
```

- [ ] **Step 2: Add skill instructions**

Create `skills/pet-asset-factory/SKILL.md`:

```markdown
---
name: pet-asset-factory
description: Generate Open Coding Desktop Pet asset recipes, image prompts, video prompts, and local import instructions for green-screen loop animations.
---

# Pet Asset Factory

Use this skill when creating or preparing animated pet assets for Open Coding Desktop Pet.

Workflow:

1. Read the target pet character brief.
2. Create `asset-recipe.json` using `templates/asset-recipe.schema.json`.
3. Generate a first-frame prompt and an end-frame prompt. For looped states, use the same canonical pose for both.
4. Generate a video prompt that requires pure green background `#00FF00`, no shadows, no reflections, no text, no logos, and a return to the starting pose.
5. Provide `petctl import-video` instructions for local chroma key and package writing.

Do not assume a specific video provider. If the user names Luma, Kling, Runway, Bedrock, or ComfyUI, format provider-specific notes separately from the provider-neutral recipe.
```

- [ ] **Step 3: Add prompt template**

Create `skills/pet-asset-factory/templates/prompts.md`:

```markdown
# Prompt Template

## First / Last Frame

Character: {{character_description}}
Style: {{style}}
Pose: neutral loop anchor pose for {{state_name}}
Background: pure flat green #00FF00
Constraints: no text, no logos, no shadows, no reflections, no extra limbs, centered full body, clean silhouette

## Video

Animate the character performing: {{motion}}.
The first frame and final frame must match the supplied canonical pose exactly.
Use pure flat green #00FF00 background throughout.
Keep camera locked, no zoom, no pan, no scene change.
```

- [ ] **Step 4: Add recipe validator**

Create `skills/pet-asset-factory/scripts/validate_recipe.py`:

```python
#!/usr/bin/env python3
import json
import sys

required_state_keys = {
    "name",
    "motion",
    "durationSeconds",
    "loop",
    "backgroundColor",
    "firstFrameEqualsLastFrame",
}

def main() -> int:
    if len(sys.argv) != 2:
        print("usage: validate_recipe.py asset-recipe.json", file=sys.stderr)
        return 2
    with open(sys.argv[1], "r", encoding="utf-8") as handle:
        recipe = json.load(handle)
    if not recipe.get("petId"):
        print("missing petId", file=sys.stderr)
        return 1
    states = recipe.get("states")
    if not isinstance(states, list) or not states:
        print("states must be a non-empty list", file=sys.stderr)
        return 1
    for state in states:
        missing = required_state_keys - set(state)
        if missing:
            print(f"state {state.get('name', '<unknown>')} missing {sorted(missing)}", file=sys.stderr)
            return 1
    print("recipe valid")
    return 0

if __name__ == "__main__":
    raise SystemExit(main())
```

- [ ] **Step 5: Verify skill assets**

Run:

```bash
python3 skills/pet-asset-factory/scripts/validate_recipe.py /tmp/nonexistent.json
```

Expected:

```text
usage: validate_recipe.py asset-recipe.json
```

Exit code should be `2`.

- [ ] **Step 6: Commit**

```bash
git add skills/pet-asset-factory
git commit -m "docs: add pet asset factory skill"
```

---

## Final Verification

After all tasks in both stages:

```bash
swift test
swift build
./scripts/build-app.sh
swift build --product petctl
./scripts/parity-smoke.sh
git status --short
```

Expected:

```text
full test suite passed
Build complete!
Built .build/OpenCodingDesktopPet.app
Build complete! for petctl
Parity smoke prerequisites passed. Complete artifacts/parity/manual-checklist.md manually.
git status is clean
```

## Completion Definition

Parity stage is complete only when:

- `.app` bundle can be opened.
- menu bar item can show/hide, open settings, reload, and quit.
- overlay position/size/click-through preferences persist.
- Codex missing/unavailable state does not show failed.
- selected Codex-compatible pet persists.
- spritesheet rows include idle, running-left, running-right, waving, jumping, failed, waiting, running, review.
- live parity report exists under `artifacts/parity/`.

Extension stage is complete only when:

- terminal event types and policy engine are tested.
- command classifier recognizes build/test/install/git/ssh/danger commands.
- language context adapter recognizes TypeScript, Python, Go, Java, and Swift marker files.
- `petctl` builds and validates pet packages.
- `pet-asset-factory` skill exists in the project and can validate a recipe.
