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
