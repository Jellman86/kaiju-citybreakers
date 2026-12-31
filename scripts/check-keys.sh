#!/usr/bin/env bash

# Catches a misspelt or missing constant, which StyLua and Selene do not. The
# full type check is not clean yet (services build `self` in ways it cannot
# follow), so only this one, exact, class of error fails the build.
set -euo pipefail

mkdir -p build
rojo sourcemap default.project.json --output build/sourcemap.json >/dev/null
report="$(luau-lsp analyze --sourcemap=build/sourcemap.json --platform=roblox src 2>&1 || true)"
# Without this, a tool that failed to start would look like a pass.
if ! grep -q "TypeError" <<<"$report"; then
	echo "luau-lsp gave no report:" >&2
	echo "$report" >&2
	exit 1
fi
if grep "Key '.*' not found in table" <<<"$report"; then
	echo "A key is used that its table does not have." >&2
	exit 1
fi
echo "Table keys checked."
