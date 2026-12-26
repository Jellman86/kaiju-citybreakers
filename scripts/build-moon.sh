#!/usr/bin/env bash
# Makes a copy of the last build with the moon switched on (docs/MOON_TEST.md).
# Never publish that copy over the live place.
set -euo pipefail
cd "$(dirname "$0")/.."
source="${1:-build/KaijuCitybreakers.rbxlx}"
target="${2:-build/KaijuCitybreakers-moon.rbxlx}"
python3 - "$source" "$target" <<'PY'
import sys
source, target = sys.argv[1:]
text = open(source, encoding="utf-8").read()
off = "local MOON_OPEN = false"
# WorldPlan, MapRoster and KaijuRoster.
assert text.count(off) == 3, f"expected 3 switches, found {text.count(off)}"
open(target, "w", encoding="utf-8").write(text.replace(off, "local MOON_OPEN = true"))
PY
echo "Moon build: $target"
