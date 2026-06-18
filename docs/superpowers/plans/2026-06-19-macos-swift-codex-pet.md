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

- [x] Create SwiftPM executable package files.
- [x] Build with `swift build`.
- [x] Commit included in the current `feat: build native codex desktop pet` implementation commit.

### Task 2: Normalized State Core

**Files:**
- Create: `Sources/OpenCodingDesktopPet/State/NormalizedState.swift`
- Create: `Sources/OpenCodingDesktopPet/State/StateEngine.swift`
- Create: `Tests/OpenCodingDesktopPetTests/StateEngineTests.swift`

- [x] Add tests for priority: dragging > waiting > failed > review > running > idle.
- [x] Add tests for `failed` hold and continuous `running`.
- [x] Implement `NormalizedPetState`, `NormalizedSessionSnapshot`, and `StateEngine`.
- [x] Run `swift test` full suite, covering `StateEngineTests`.
- [x] Commit included in the current `feat: build native codex desktop pet` implementation commit.

### Task 3: Codex Rollout Parser

**Files:**
- Create: `Sources/OpenCodingDesktopPet/Adapters/SessionStateAdapter.swift`
- Create: `Sources/OpenCodingDesktopPet/Adapters/Codex/CodexRolloutParser.swift`
- Create: `Tests/OpenCodingDesktopPetTests/CodexRolloutParserTests.swift`
- Create fixtures under `Tests/OpenCodingDesktopPetTests/Fixtures/rollouts/`.

- [x] Add tests for running, waiting, failed, review, and idle JSONL inputs.
- [x] Implement line-by-line JSON parsing.
- [x] Run `swift test` full suite, covering `CodexRolloutParserTests`.
- [x] Commit included in the current `feat: build native codex desktop pet` implementation commit.

### Task 4: Codex SQLite Reader and Polling Adapter

**Files:**
- Create: `Sources/OpenCodingDesktopPet/Adapters/Codex/CodexPaths.swift`
- Create: `Sources/OpenCodingDesktopPet/Adapters/Codex/CodexSQLiteReader.swift`
- Create: `Sources/OpenCodingDesktopPet/Adapters/Codex/CodexStatusAdapter.swift`

- [x] Implement Codex home lookup.
- [x] Implement `sqlite3` process call to read recent threads as JSON lines.
- [x] Implement 1-second polling adapter with `AsyncStream`.
- [x] Run `swift build`.
- [x] Commit included in the current `feat: build native codex desktop pet` implementation commit.

### Task 5: Pet Package Loader

**Files:**
- Create: `Sources/OpenCodingDesktopPet/Pets/PetPackage.swift`
- Create: `Sources/OpenCodingDesktopPet/Pets/PetPackageLoader.swift`
- Create: `Tests/OpenCodingDesktopPetTests/PetPackageLoaderTests.swift`
- Create fixtures under `Tests/OpenCodingDesktopPetTests/Fixtures/pets/`.

- [x] Add tests for Codex `pet.json + spritesheet`.
- [x] Add tests for new `animations/<state>/animation.json`.
- [x] Implement loader and fallback rules.
- [x] Run `swift test` full suite, covering `PetPackageLoaderTests`.
- [x] Commit included in the current `feat: build native codex desktop pet` implementation commit.

### Task 6: Animation Engine

**Files:**
- Create: `Sources/OpenCodingDesktopPet/Animation/AnimationTypes.swift`
- Create: `Sources/OpenCodingDesktopPet/Animation/SpritesheetAnimator.swift`
- Create: `Sources/OpenCodingDesktopPet/Animation/VideoLoopAnimator.swift`
- Create: `Sources/OpenCodingDesktopPet/Animation/AnimationEngine.swift`
- Create: `Tests/OpenCodingDesktopPetTests/SpritesheetAnimatorTests.swift`

- [x] Add tests for Codex row/column frame positions.
- [x] Implement spritesheet frame schedule.
- [x] Implement frame sequence playback.
- [x] Implement video loop layer with configurable loop crossfade.
- [x] Implement engine state switching.
- [x] Run `swift test` full suite, covering `SpritesheetAnimatorTests`.
- [x] Commit included in the current `feat: build native codex desktop pet` implementation commit.

### Task 7: Overlay Window

**Files:**
- Create: `Sources/OpenCodingDesktopPet/Overlay/OverlayWindowController.swift`
- Create: `Sources/OpenCodingDesktopPet/Overlay/PetOverlayView.swift`
- Modify: `Sources/OpenCodingDesktopPet/App/AppController.swift`

- [x] Implement transparent floating window.
- [x] Add dragging support.
- [x] Add resize support.
- [x] Wire animation engine into overlay.
- [x] Run `swift build`.
- [x] Commit included in the current `feat: build native codex desktop pet` implementation commit.

### Task 8: App Wiring and Verification

**Files:**
- Modify: `Sources/OpenCodingDesktopPet/App/AppController.swift`
- Modify: `Sources/OpenCodingDesktopPet/App/AppDelegate.swift`
- Create: `README.md`

- [x] Load Codex-compatible pet from `~/.codex/pets` when available.
- [x] Fallback to generated simple runtime sprite placeholder if no package exists.
- [x] Start `CodexStatusAdapter`.
- [x] Feed snapshots into `StateEngine`.
- [x] Feed state changes into `AnimationEngine`.
- [x] Document run instructions.
- [x] Run `swift test`.
- [x] Run `swift build`.
- [x] Commit included in the current `feat: build native codex desktop pet` implementation commit.
