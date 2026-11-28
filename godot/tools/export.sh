#!/usr/bin/env bash
# Release builds for Linux and Windows (x86_64) into ../build/ (git-ignored), from godot/export_presets.cfg.
# Needs the Godot 4.7.2 export templates installed.
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p ../build/linux ../build/windows
godot --headless --import
for preset in Linux Windows; do
	godot --headless --export-release "$preset"
done
ls -la ../build/linux ../build/windows
