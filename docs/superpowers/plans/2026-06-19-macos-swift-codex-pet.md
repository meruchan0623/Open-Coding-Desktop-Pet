# macOS Swift Codex Pet Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Build a native macOS Swift desktop pet that reads Codex local session state, normalizes it, and drives persistent high-quality pet animations.

**Architecture:** The app is a SwiftPM AppKit executable split into small source folders for overlay windowing, animation playback, pet package loading, normalized state, and Codex status adaptation. The first adapter reads Codex SQLite/JSONL state; later adapters can support Claude Code and language/script context without changing the renderer.

**Tech Stack:** Swift 6.2, SwiftPM, AppKit, AVFoundation, XCTest, SQLite command-line access through `/usr/bin/sqlite3` for the first MVP.

---

## File Structure

- `Package.swift`: SwiftPM package definition.
- `Sources/OpenCodingDesktopPet/main.swift`: app entrypoint.
- `Sources/OpenCodingDesktopPet/App/AppDelegate.swift`: app lifecycle and menu.
- `Sources/OpenCodingDesktopPet/App/AppController.swift`: wires adapter, state engine, package loader, overlay, and animation.
- `Sources/OpenCodingDesktopPet/Overlay/OverlayWindowController.swift`: transparent floating window.
- `Sources/OpenCodingDesktopPet/Overlay/PetOverlayView.swift`: hosts animation layers.
- `Sources/OpenCodingDesktopPet/Animation/AnimationTypes.swift`: animation manifest models.
- `Sources/OpenCodingDesktopPet/Animation/SpritesheetAnimator.swift`: spritesheet frame calculation and timer.
- `Sources/OpenCodingDesktopPet/Animation/VideoLoopAnimator.swift`: AVFoundation loop player with fade hooks.
- `Sources/OpenCodingDesktopPet/Animation/AnimationEngine.swift`: chooses per-state animator and handles transitions.
- `Sources/OpenCodingDesktopPet/State/NormalizedState.swift`: normalized session and pet state.
- `Sources/OpenCodingDesktopPet/State/StateEngine.swift`: priority and hold policy.
- `Sources/OpenCodingDesktopPet/Adapters/SessionStateAdapter.swift`: adapter protocol.
- `Sources/OpenCodingDesktopPet/Adapters/Codex/CodexPaths.swift`: Codex home and DB path lookup.
- `Sources/OpenCodingDesktopPet/Adapters/Codex/CodexSQLiteReader.swift`: reads `threads`.
- `Sources/OpenCodingDesktopPet/Adapters/Codex/CodexRolloutParser.swift`: maps JSONL events.
- `Sources/OpenCodingDesktopPet/Adapters/Codex/CodexStatusAdapter.swift`: polling adapter.
- `Sources/OpenCodingDesktopPet/Pets/PetPackage.swift`: package model.
- `Sources/OpenCodingDesktopPet/Pets/PetPackageLoader.swift`: Codex and new package parsing.
- `Tests/OpenCodingDesktopPetTests/CodexRolloutParserTests.swift`: JSONL mapping tests.
- `Tests/OpenCodingDesktopPetTests/PetPackageLoaderTests.swift`: package parsing tests.
- `Tests/OpenCodingDesktopPetTests/StateEngineTests.swift`: state priority/hold tests.
- `Tests/OpenCodingDesktopPetTests/SpritesheetAnimatorTests.swift`: frame calculation tests.
- `Tests/OpenCodingDesktopPetTests/Fixtures/`: JSON fixtures and pet packages.

## Tasks

### Task 1: Project Scaffold

**Files:**
- Create: `Package.swift`
- Create: `Sources/OpenCodingDesktopPet/main.swift`
- Create: `Sources/OpenCodingDesktopPet/App/AppDelegate.swift`
- Create: `Sources/OpenCodingDesktopPet/App/AppController.swift`

- [ ] Create SwiftPM executable package files.
- [ ] Build with `swift build`.
- [ ] Commit: `chore: scaffold swift app`.

### Task 2: Normalized State Core

**Files:**
- Create: `Sources/OpenCodingDesktopPet/State/NormalizedState.swift`
- Create: `Sources/OpenCodingDesktopPet/State/StateEngine.swift`
- Create: `Tests/OpenCodingDesktopPetTests/StateEngineTests.swift`

- [ ] Add tests for priority: dragging > waiting > failed > review > running > idle.
- [ ] Add tests for `failed` hold and continuous `running`.
- [ ] Implement `NormalizedPetState`, `NormalizedSessionSnapshot`, and `StateEngine`.
- [ ] Run `swift test --filter StateEngineTests`.
- [ ] Commit: `feat: add normalized state engine`.

### Task 3: Codex Rollout Parser

**Files:**
- Create: `Sources/OpenCodingDesktopPet/Adapters/SessionStateAdapter.swift`
- Create: `Sources/OpenCodingDesktopPet/Adapters/Codex/CodexRolloutParser.swift`
- Create: `Tests/OpenCodingDesktopPetTests/CodexRolloutParserTests.swift`
- Create fixtures under `Tests/OpenCodingDesktopPetTests/Fixtures/rollouts/`.

- [ ] Add tests for running, waiting, failed, review, and idle JSONL inputs.
- [ ] Implement line-by-line JSON parsing.
- [ ] Run `swift test --filter CodexRolloutParserTests`.
- [ ] Commit: `feat: parse codex rollout state`.

### Task 4: Codex SQLite Reader and Polling Adapter

**Files:**
- Create: `Sources/OpenCodingDesktopPet/Adapters/Codex/CodexPaths.swift`
- Create: `Sources/OpenCodingDesktopPet/Adapters/Codex/CodexSQLiteReader.swift`
- Create: `Sources/OpenCodingDesktopPet/Adapters/Codex/CodexStatusAdapter.swift`

- [ ] Implement Codex home lookup.
- [ ] Implement `sqlite3` process call to read recent threads as JSON lines.
- [ ] Implement 1-second polling adapter with `AsyncStream`.
- [ ] Run `swift build`.
- [ ] Commit: `feat: add codex status adapter`.

### Task 5: Pet Package Loader

**Files:**
- Create: `Sources/OpenCodingDesktopPet/Pets/PetPackage.swift`
- Create: `Sources/OpenCodingDesktopPet/Pets/PetPackageLoader.swift`
- Create: `Tests/OpenCodingDesktopPetTests/PetPackageLoaderTests.swift`
- Create fixtures under `Tests/OpenCodingDesktopPetTests/Fixtures/pets/`.

- [ ] Add tests for Codex `pet.json + spritesheet`.
- [ ] Add tests for new `animations/<state>/animation.json`.
- [ ] Implement loader and fallback rules.
- [ ] Run `swift test --filter PetPackageLoaderTests`.
- [ ] Commit: `feat: load pet packages`.

### Task 6: Animation Engine

**Files:**
- Create: `Sources/OpenCodingDesktopPet/Animation/AnimationTypes.swift`
- Create: `Sources/OpenCodingDesktopPet/Animation/SpritesheetAnimator.swift`
- Create: `Sources/OpenCodingDesktopPet/Animation/VideoLoopAnimator.swift`
- Create: `Sources/OpenCodingDesktopPet/Animation/AnimationEngine.swift`
- Create: `Tests/OpenCodingDesktopPetTests/SpritesheetAnimatorTests.swift`

- [ ] Add tests for Codex row/column frame positions.
- [ ] Implement spritesheet frame schedule.
- [ ] Implement video loop layer scaffold with configurable fade duration.
- [ ] Implement engine state switching.
- [ ] Run `swift test --filter SpritesheetAnimatorTests`.
- [ ] Commit: `feat: add animation engine`.

### Task 7: Overlay Window

**Files:**
- Create: `Sources/OpenCodingDesktopPet/Overlay/OverlayWindowController.swift`
- Create: `Sources/OpenCodingDesktopPet/Overlay/PetOverlayView.swift`
- Modify: `Sources/OpenCodingDesktopPet/App/AppController.swift`

- [ ] Implement transparent floating window.
- [ ] Add dragging and resize support.
- [ ] Wire animation engine into overlay.
- [ ] Run `swift build`.
- [ ] Commit: `feat: show native pet overlay`.

### Task 8: App Wiring and Verification

**Files:**
- Modify: `Sources/OpenCodingDesktopPet/App/AppController.swift`
- Modify: `Sources/OpenCodingDesktopPet/App/AppDelegate.swift`
- Create: `README.md`

- [ ] Load Codex-compatible pet from `~/.codex/pets` when available.
- [ ] Fallback to generated simple runtime sprite placeholder if no package exists.
- [ ] Start `CodexStatusAdapter`.
- [ ] Feed snapshots into `StateEngine`.
- [ ] Feed state changes into `AnimationEngine`.
- [ ] Document run instructions.
- [ ] Run `swift test`.
- [ ] Run `swift build`.
- [ ] Commit: `feat: wire codex pet app`.
