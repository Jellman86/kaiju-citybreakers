#!/usr/bin/env bash
# Runs every Lune suite in tests/lune at the same time, and prints only the failures.
# They need no Studio. Without Lune (`rokit install` provides it) they are skipped.
set -euo pipefail

if ! command -v lune >/dev/null 2>&1; then
	echo "Lune not found: unit tests skipped."
	exit 0
fi

out="$(mktemp -d)"
trap 'rm -rf "$out"' EXIT
declare -a names=() pids=()
for file in tests/lune/*.luau; do
	name="$(basename "$file" .luau)"
	lune run "$file" >"$out/$name" 2>&1 &
	names+=("$name")
	pids+=("$!")
done

failed=0
for index in "${!pids[@]}"; do
	name="${names[$index]}"
	if wait "${pids[$index]}"; then
		echo "$name: $(tail -n 1 "$out/$name")"
	else
		failed=1
		echo "$name FAILED"
		cat "$out/$name"
	fi
done
exit "$failed"
