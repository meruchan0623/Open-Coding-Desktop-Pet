#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

swift test
swift build
./scripts/build-app.sh

mkdir -p artifacts/parity
CHECKLIST="artifacts/parity/manual-checklist.md"

if [[ ! -f "$CHECKLIST" ]]; then
  cat > "$CHECKLIST" <<'MARKDOWN'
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
else
  echo "Existing $CHECKLIST preserved."
fi

echo "Parity smoke prerequisites passed. Complete $CHECKLIST manually."
