#!/usr/bin/env bash
# scripts/bake-meshes.sh — Bake the hex prism's two faces from its CSG source.
#
# Takes `assets/realm/hex_prism_source.tscn`, the scene a maintainer opens to reshape a hex,
# and writes `assets/realm/hex_lid.res` and `assets/realm/hex_riser.res` beside it. Run this
# after changing the shape; until you do, the game looks exactly as it did and
# `test/unit/realm/board/test_hex_prism_assets.gd` fails to say so.
#
# Unlike `bake-materials.sh`, this bake records no hash. Material Maker is not in CI, so a hash
# is the only thing that can notice a stale texture bake. Godot *is* in CI and CSG bakes
# headlessly, so the test re-bakes the source and compares the arrays directly — which also
# catches a hand-edited `.res` and a bake run against a different Godot build.
#
# The work is in `realm/board/hex_prism_bake_runner.gd`; this only drives it and reports. The runner
# bakes both faces before writing either, so a failure leaves the committed meshes untouched
# rather than replacing half the board.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/config.sh"
cd "$PROJECT_ROOT"

RUNNER="res://realm/board/hex_prism_bake_runner.gd"
SOURCE="assets/realm/hex_prism_source.tscn"

die() {
  echo "ERROR: $*" >&2
  exit 1
}

[[ -f "$SOURCE" ]] || die "$SOURCE is missing — there is nothing to bake."

echo "Baking $SOURCE..."
# --quit is not passed: the runner quits itself, with a non-zero code when it cannot bake.
"$GODOT" --headless --path "$PROJECT_ROOT" --script "$RUNNER" || die \
  "the bake failed; the committed meshes are unchanged."

for mesh in assets/realm/hex_lid.res assets/realm/hex_riser.res; do
  [[ -s "$mesh" ]] || die "$mesh was not written, or is empty."
done

echo "Bake complete. Commit the .res files and their .uid sidecars."
