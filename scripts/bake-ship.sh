#!/usr/bin/env bash
# scripts/bake-ship.sh — Export the Mooring's ship from its Blender source.
#
# Takes `assets/realm/ship/source/ship.blend`, the file a maintainer opens to reshape the ship,
# exports it as glTF binary to `assets/realm/ship/ship.glb`, re-imports it, and records the
# `.blend`'s SHA-256 so `test_ship_assets.gd` can tell when the model has fallen behind its source.
#
# This is a maintainer convenience and not part of CI: the `.glb` and its `.import` are committed,
# so a contributor without Blender uses them rather than regenerating them. The `.blend` sits in a
# `.gdignore`d folder because Godot 4 would otherwise import it itself, which fails wherever
# Blender is not configured (CI) and builds a second, competing ship scene wherever it is.
#
# The export takes no materials and no animations: the ship's look is Godot shaders and its motion
# is Godot animation, both in `realm/board/ship.tscn`. Modifiers are applied, so a Subdivision or
# Screw added in Blender reaches the game; transforms are not, so each part keeps its origin, which
# is what the sails fold about (`documentation/plans/2026-12-09-mooring-ship-design.md`).
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/config.sh"
cd "$PROJECT_ROOT"

SOURCE="assets/realm/ship/source/ship.blend"
TARGET="assets/realm/ship/ship.glb"

die() {
  echo "ERROR: $*" >&2
  exit 1
}

if [[ -z "${BLENDER:-}" ]]; then
  die "BLENDER is not set.
Add the path to your Blender executable to .env (see .env.example):
  BLENDER=\"/path/to/blender\""
fi
[[ -x "$BLENDER" ]] || die "BLENDER ($BLENDER) is not an executable file."
[[ -f "$SOURCE" ]] || die "$SOURCE is missing — there is nothing to bake."

echo "Exporting $SOURCE..."
# Exported outside the project and moved into place only once it is written, so a failed export
# leaves the committed model untouched, and an open editor never sees (or imports) the staging
# file. The trap removes it however the script ends.
staging_dir="$(mktemp -d)"
trap 'rm -rf "$staging_dir"' EXIT
staging="$staging_dir/ship.glb"
# The path reaches Blender's Python through sys.argv, after `--`, never pasted into the code, so
# no character in it can break the export.
"$BLENDER" --background "$SOURCE" --python-exit-code 1 --python-expr "
import sys
import bpy
bpy.ops.export_scene.gltf(
    filepath=sys.argv[sys.argv.index('--') + 1],
    export_format='GLB',
    export_yup=True,
    export_materials='NONE',
    export_animations=False,
    export_apply=True,
)
" -- "$staging" >/dev/null || die "Blender could not export the ship; the committed model is unchanged."
[[ -s "$staging" ]] || die "the export wrote nothing; the committed model is unchanged."
mv "$staging" "$TARGET"

sha256sum "$SOURCE" | cut -d' ' -f1 >"$SOURCE.sha256"
echo "  $(basename "$TARGET")"
echo "  $(basename "$SOURCE").sha256"

bash "$SCRIPT_DIR/import.sh" >/dev/null
[[ -f "$TARGET.import" ]] || die "Godot did not import $TARGET."
echo "Done."
