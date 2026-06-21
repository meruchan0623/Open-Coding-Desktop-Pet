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

## Coding Agent State Motion Library

Use these motions when generating a complete Open Coding Desktop Pet package:

| State | Motion | Notes |
| --- | --- | --- |
| `idle` | Gentle breathing, occasionally looking at the laptop | Keep silhouette stable for low distraction. |
| `running` | Fast focused typing on a tiny laptop | Main fallback for active Codex work. |
| `editing` | Writing code on screen, small cursor-like glow | Can reuse `running` asset if package is small. |
| `testing` | Checking a short list, tapping enter, waiting for result | Good for `pytest`, `vitest`, `swift test`, `go test`. |
| `building` | Stacking small glowing code blocks, then returning to start pose | Good for compile/build/package commands. |
| `installing` | Receiving small package cubes and placing them into a bag | Good for package-manager installs. |
| `linting` | Inspecting code with a magnifier/checklist | Good for eslint, ruff, swiftlint, prettier. |
| `waiting` | Looking up and raising one hand politely | Use when Codex waits for approval or user input. |
| `failed` | Reading an error panel, worried but determined | Avoid overly negative motion; it will play repeatedly. |
| `debugging` | Comparing two small panels, thinking, then nodding | Repeated failure / investigation state. |
| `review` | Holding a checklist and pointing to a diff screen | Good for PR/diff/review states. |
| `shipping` | Putting a small package onto an upload arrow | Good for push/deploy/release. |
| `remote-risk` | Holding a warning sign and pointing at terminal prompt | High-risk commands; must be very readable. |
| `success` | Small celebratory hop, returning exactly to start pose | Short loop, useful after tests pass. |
| `writing-swift` | Typing Swift with a tiny blue code panel and focused expression | Use when editing `.swift` files. |
| `writing-typescript` | Typing TypeScript/React with a small component preview panel | Use when editing `.ts` / `.tsx` files. |
| `writing-javascript` | Typing JavaScript with a small browser-like panel | Use when editing `.js` / `.jsx` files. |
| `writing-python` | Typing Python with a compact terminal and script panel | Use when editing `.py` files. |
| `writing-go` | Typing Go with small server blocks or package icons | Use when editing `.go` files. |
| `writing-java` | Typing Java with a structured class/file panel | Use when editing `.java` files. |
| `writing-rust` | Typing Rust with small crate/block motifs | Use when editing `.rs` files. |
| `writing-markdown` | Writing documentation with a small markdown preview | Use when editing `.md` / `.mdx` files. |
| `writing-json` | Editing structured config blocks | Use when editing `.json` / `.jsonl` files. |
| `writing-yaml` | Editing deployment or workflow config blocks | Use when editing `.yaml` / `.yml` files. |
| `writing-shell` | Editing a shell script with a compact terminal prompt | Use when editing shell scripts or Dockerfile-like files. |

## Provider-Neutral Video Prompt

```text
Create a seamless looping green-screen character animation for a macOS desktop pet.

Character: {{character_description}}
Style: {{style}}
State: {{state_name}}
Motion: {{motion}}
Duration: {{duration_seconds}} seconds
Frame rate target: 24 or 30 fps
Canvas: square or portrait, centered full body
Background: pure flat chroma green #00FF00

Loop requirement:
- The first frame and final frame must match the same canonical pose.
- The character must return to the starting pose before the last frame.
- Keep camera locked. No zoom, no pan, no scene change.
- No shadows, no reflections, no text, no logos, no subtitles.
- Keep the silhouette clean. No extra limbs, no cut-off body parts.
- Do not add props outside the character's immediate hands/laptop unless requested by the state.
```

## First / Last Frame Anchor Prompt

```text
Generate the canonical first-and-last frame for a looped desktop pet animation.

Character: {{character_description}}
Style: {{style}}
State: {{state_name}}
Pose: stable neutral anchor pose before and after motion {{motion}}
Composition: centered full body, transparent-looking clean silhouette, enough margin around character
Background: pure flat chroma green #00FF00
Constraints: no text, no logos, no shadows, no reflections, no extra limbs, no cropped body
```

## Open Coding Desktop Pet Import

After exporting the video, import it locally:

```bash
swift run petctl import-video \
  --state {{state_name}} \
  --input /absolute/path/to/{{state_name}}.mp4 \
  --package /absolute/path/to/pet-package \
  --key-color 00FF00 \
  --fps 30
```

Then validate the package:

```bash
swift run petctl validate /absolute/path/to/pet-package
```

## Local Prompt Pack Command

For a full state-by-state Markdown prompt pack:

```bash
swift run petctl prompts \
  --pet-id {{pet_id}} \
  --character "{{character_description}}" \
  --style "{{style}}" \
  --package /absolute/path/to/pet-package \
  > prompt-pack.md
```
