#!/usr/bin/env bash

set -euo pipefail

mkdir -p build

./scripts/check-standards.sh
stylua --check src
selene src
./scripts/check-keys.sh
rojo build default.project.json --output build/KaijuCitybreakers.rbxlx

echo "Checks passed and build/KaijuCitybreakers.rbxlx was generated."
