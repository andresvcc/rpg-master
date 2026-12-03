#!/usr/bin/env bash
# Reconstruye la base esculpida (chico y chica) y su ropa a medida, y reimporta en Godot.
# Uso (desde la raíz del repo):  tools/rebuild_base.sh [m|f|ropa]
#   sin argumento: las dos bases + la ropa de las dos (~10-15 min en total)
#   m / f: solo esa base y su ropa;  ropa: solo la ropa (si solo tocaste build_base_ropa.py)
# Variables: BLENDER (por defecto "blender"), GODOT (por defecto "godot"), HEAD (escala de la cabeza, 0.8)
set -euo pipefail
cd "$(dirname "$0")/.."
BLENDER="${BLENDER:-blender}"
GODOT="${GODOT:-godot}"
KK="$PWD/assets/characters/Knight.glb"
base() {  # $1 = m|f
  local src="assets_src/base/male1.obj"; [ "$1" = f ] && src="assets_src/base/female.obj"
  echo "== base $1 (tarda varios minutos: reduce la malla, la pesa y la exporta)"
  "$BLENDER" -b -P tools/blender/build_base.py -- "$PWD/$src" "$KK" "$PWD/assets/base/base_$1.glb" "$1" 2>&1 | grep -E "^OK|escalada|pesos de brazo|Error|Traceback|line [0-9]+" || true
}
ropa() {
  echo "== ropa $1"
  "$BLENDER" -b -P tools/blender/build_base_ropa.py -- "$PWD/assets/base/base_$1.glb" "$PWD/assets/base/ropa_$1.glb" "$1" 2>&1 | grep -E "^OK|Error|Traceback|line [0-9]+" || true
}
case "${1:-all}" in
  m|f) base "$1"; ropa "$1" ;;
  ropa) ropa m; ropa f ;;
  *) base m; base f; ropa m; ropa f ;;
esac
echo "== reimportando en Godot"
"$GODOT" --headless --path . --import >/dev/null 2>&1 || true
echo "listo"
