#!/bin/sh
# Render the Part 2 stills with software OpenGL. Needs xvfb and Godot 4.8.
# Usage: GODOT=/path/to/godot tools/screenshots.sh [output-dir]
set -eu
ROOT=$(CDPATH= cd -- "$(dirname "$0")/.." && pwd)
OUT=${1:-/opt/cursor/artifacts}
GODOT=${GODOT:-godot}
mkdir -p "$OUT"
export YARDFPV_SHOT_DIR="$OUT"
export LIBGL_ALWAYS_SOFTWARE=1
export GALLIUM_DRIVER=llvmpipe
cd "$ROOT"
exec xvfb-run -a -s "-screen 0 1600x900x24" \
	"$GODOT" --path game \
	--display-driver x11 \
	--rendering-method gl_compatibility \
	--rendering-driver opengl3 \
	-- --shots
