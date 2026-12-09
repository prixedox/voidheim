#!/usr/bin/env bash
# Builds Outhold's release: imports the project, exports the Linux and Windows presets
# (godot/export_presets.cfg) into build/, and zips each as build/outhold-<version>-<target>.zip, the
# version read from project.godot's application/config/version (the same one Version.text() shows), with
# the player's README (docs/release/README.txt). The store text is docs/release/store.md.
#
# Needs Godot 4.7.2's export templates. If they're missing, install them once:
#   Godot editor: Editor > Manage Export Templates > Download and Install, or
#   download Godot_v4.7.2-stable_export_templates.tpz from https://godotengine.org/download/archive/
#   and unzip its templates/ folder into ~/.local/share/godot/export_templates/4.7.2.stable/
# The icon and splash come from tools/blender/icon.py (blender -b -P tools/blender/icon.py).
#
# Usage: tools/release.sh [linux|windows]   (both when none is given)
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
GODOT="${GODOT:-godot}"
PROJECT="$ROOT/godot"
VERSION="$(sed -n 's/^config\/version="\(.*\)"$/\1/p' "$PROJECT/project.godot")"
VERSION="${VERSION:-dev}"
ENGINE="$("$GODOT" --version | sed -E 's/^([0-9]+\.[0-9]+(\.[0-9]+)?)\.([a-z0-9]+).*/\1.\3/')"
TEMPLATES="${XDG_DATA_HOME:-$HOME/.local/share}/godot/export_templates/$ENGINE"

if [ ! -d "$TEMPLATES" ]; then
	echo "No export templates at $TEMPLATES." >&2
	echo "Install Godot $ENGINE's export templates first (see the top of this script)." >&2
	exit 1
fi

if [ $# -eq 0 ]; then targets=(linux windows); else targets=("$@"); fi

echo "Importing..."
"$GODOT" --headless --path "$PROJECT" --import >/dev/null

for target in "${targets[@]}"; do
	case "$target" in
		linux) preset="Linux"; out="$ROOT/build/linux/outhold.x86_64" ;;
		windows) preset="Windows"; out="$ROOT/build/windows/outhold.exe" ;;
		*) echo "Unknown target: $target (linux or windows)" >&2; exit 1 ;;
	esac
	rm -rf "$(dirname "$out")"
	mkdir -p "$(dirname "$out")"
	echo "Exporting $preset $VERSION..."
	"$GODOT" --headless --path "$PROJECT" --export-release "$preset" "$out"
	# The player's README (docs/release/README.txt) rides in every zip.
	cp "$ROOT/docs/release/README.txt" "$(dirname "$out")/"
	zip="$ROOT/build/outhold-$VERSION-$target.zip"
	rm -f "$zip"
	# zip where it's installed, else Python's (a fresh WSL has no zip).
	if command -v zip >/dev/null; then
		(cd "$(dirname "$out")" && zip -qr "$zip" .)
	else
		(cd "$(dirname "$out")" && python3 -m zipfile -c "$zip" *)
	fi
	echo "  $zip"
done
