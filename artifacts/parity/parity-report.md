# Codex Pet Parity Report

## Automated Verification

- `swift test`: passed with 38 tests in 10 suites.
- `swift build`: passed.
- `./scripts/build-app.sh`: passed and built `.build/OpenCodingDesktopPet.app`.
- `./scripts/parity-smoke.sh`: passed and preserved/generated `artifacts/parity/manual-checklist.md`.

## Live Scenarios

Live screenshot verification has not been completed in this run. The parity harness is ready, but the rows below must be filled with real Codex Desktop and OpenCodingDesktopPet screenshots before claiming visual parity.

| Scenario | Expected | Observed | Evidence |
|---|---|---|---|
| Codex idle | idle | pending | `artifacts/parity/open-pet-idle.png` |
| Codex running command | running | pending | `artifacts/parity/open-pet-running.png` |
| Codex waiting approval | waiting | pending | `artifacts/parity/open-pet-waiting.png` |
| Codex failure | failed | pending | `artifacts/parity/open-pet-failed.png` |
| Codex complete | idle/review | pending | `artifacts/parity/open-pet-review.png` |

## Remaining Differences

- Automated parity prerequisites are passing.
- Manual visual parity remains pending until real scenario screenshots are captured and reviewed.
