#!/usr/bin/env bash
set -euo pipefail

EVENT_DIR="$HOME/.open-coding-pet"
EVENT_FILE="$EVENT_DIR/events.jsonl"
RC_FILE="${1:-$HOME/.zshrc}"
START_MARKER="# >>> open-coding-desktop-pet shell hook >>>"
END_MARKER="# <<< open-coding-desktop-pet shell hook <<<"

mkdir -p "$EVENT_DIR"
touch "$EVENT_FILE"
touch "$RC_FILE"

if grep -Fq "$START_MARKER" "$RC_FILE"; then
  echo "Open Coding Desktop Pet shell hook already installed in $RC_FILE"
  exit 0
fi

cat >> "$RC_FILE" <<'ZSH'

# >>> open-coding-desktop-pet shell hook >>>
open_coding_pet_json_escape() {
  python3 -c 'import json,sys; print(json.dumps(sys.stdin.read())[1:-1])' 2>/dev/null || sed 's/\\/\\\\/g; s/"/\\"/g'
}

open_coding_pet_write_event() {
  local phase="$1"
  local exit_code="${2:-}"
  local now command_json cwd_json
  now="$(date -u +"%Y-%m-%dT%H:%M:%SZ")"
  command_json="$(printf '%s' "${OPEN_CODING_PET_LAST_CMD:-}" | open_coding_pet_json_escape)"
  cwd_json="$(printf '%s' "$PWD" | open_coding_pet_json_escape)"
  if [[ "$phase" == "finished" ]]; then
    printf '{"source":"shell","sessionId":"%s","cwd":"%s","command":"%s","phase":"finished","exitCode":%s,"finishedAt":"%s"}\n' \
      "$$" "$cwd_json" "$command_json" "${exit_code:-0}" "$now" >> "$HOME/.open-coding-pet/events.jsonl"
  else
    printf '{"source":"shell","sessionId":"%s","cwd":"%s","command":"%s","phase":"started","startedAt":"%s"}\n' \
      "$$" "$cwd_json" "$command_json" "$now" >> "$HOME/.open-coding-pet/events.jsonl"
  fi
}

open_coding_pet_preexec() {
  OPEN_CODING_PET_LAST_CMD="$1"
  open_coding_pet_write_event started
}

open_coding_pet_precmd() {
  local exit_code=$?
  if [[ -n "${OPEN_CODING_PET_LAST_CMD:-}" ]]; then
    open_coding_pet_write_event finished "$exit_code"
    unset OPEN_CODING_PET_LAST_CMD
  fi
}

autoload -Uz add-zsh-hook
add-zsh-hook preexec open_coding_pet_preexec
add-zsh-hook precmd open_coding_pet_precmd
# <<< open-coding-desktop-pet shell hook <<<
ZSH

echo "Installed Open Coding Desktop Pet shell hook in $RC_FILE"
echo "Events will be appended to $EVENT_FILE"
echo "Restart your shell or run: source \"$RC_FILE\""
