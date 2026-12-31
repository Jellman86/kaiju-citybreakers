#!/usr/bin/env bash
# Measures how loud every sound of the game is; see measure.py. PYTHON is one that has numpy.
# LUNE is how to run a Lune script here: "lune run", or a wrapper that does so elsewhere.
set -euo pipefail
cd "$(dirname "$0")/../.."
${LUNE:-lune run} tools/sound/dump.luau | grep '^{' | "${PYTHON:-python3}" tools/sound/measure.py "$@"
