#!/usr/bin/env bash
# Installs the tools Outhold is built with, user-local and checksum-verified, on Linux or WSL (no sudo):
# Godot 4.7.2 as ~/.local/bin/godot, and with --blender Blender 5.3.0 under ~/opt with a ~/.local/bin/blender
# wrapper (plus libSM and libICE from the distro's packages when the system lacks them). Then imports the
# project once. Safe to run again: installed versions are kept.
#   tools/setup.sh [--blender]
set -euo pipefail
GODOT_VERSION=4.7.2-stable
BLENDER_VERSION=5.3.0
BIN=$HOME/.local/bin
mkdir -p "$BIN" "$HOME/opt"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

unzip_to() {
	python3 -c 'import sys, zipfile; zipfile.ZipFile(sys.argv[1]).extractall(sys.argv[2])' "$1" "$2"
}

if ! "$BIN/godot" --version 2>/dev/null | grep -q "^${GODOT_VERSION%-stable}"; then
	base=https://github.com/godotengine/godot/releases/download/$GODOT_VERSION
	zip=Godot_v${GODOT_VERSION}_linux.x86_64.zip
	curl -fsSL -o "$work/$zip" "$base/$zip"
	curl -fsSL -o "$work/SHA512-SUMS.txt" "$base/SHA512-SUMS.txt"
	(cd "$work" && grep " $zip\$" SHA512-SUMS.txt | sha512sum -c -)
	unzip_to "$work/$zip" "$work/godot"
	install -m 755 "$work/godot/Godot_v${GODOT_VERSION}_linux.x86_64" "$BIN/godot"
fi
echo "godot: $("$BIN/godot" --version)"

if [ "${1:-}" = "--blender" ]; then
	dir=$HOME/opt/blender-$BLENDER_VERSION-linux-x64
	if [ ! -x "$dir/blender" ]; then
		base=https://download.blender.org/release/Blender${BLENDER_VERSION%.*}
		tar=blender-$BLENDER_VERSION-linux-x64.tar.xz
		curl -fsSL -o "$work/$tar" "$base/$tar"
		curl -fsSL -o "$work/sums" "$base/blender-$BLENDER_VERSION.sha256"
		(cd "$work" && grep " $tar\$" sums | sha256sum -c -)
		tar -xf "$work/$tar" -C "$HOME/opt"
	fi
	libs=$HOME/opt/blender-libs/root/usr/lib/x86_64-linux-gnu
	if LD_LIBRARY_PATH=$libs ldd "$dir/blender" | grep -q 'not found'; then
		mkdir -p "$HOME/opt/blender-libs/debs"
		(cd "$HOME/opt/blender-libs/debs" && apt-get download libsm6 libice6 && for d in *.deb; do dpkg-deb -x "$d" ../root; done)
	fi
	printf '#!/bin/sh\nLD_LIBRARY_PATH=%s${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH} exec %s "$@"\n' "$libs" "$dir/blender" > "$BIN/blender"
	chmod +x "$BIN/blender"
	echo "blender: $("$BIN/blender" -b --version 2>/dev/null | head -1)"
fi

case ":$PATH:" in *":$BIN:"*) ;; *) echo "add $BIN to PATH" ;; esac
cd "$(dirname "$0")/../godot"
"$BIN/godot" --headless --import > /dev/null 2>&1 || true
echo "imported; verify with godot/tools/verify.sh"
