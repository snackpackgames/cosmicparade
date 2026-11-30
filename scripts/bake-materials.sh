#!/usr/bin/env bash
# scripts/bake-materials.sh — Bake a Material Maker graph into the maps the game samples.
#
# Takes one or more committed `.ptex` graphs, exports each through Material Maker's
# command-line exporter, downsamples the maps to tessera scale and writes them beside the
# graph, then records the graph's SHA-256 so `test_cobble_assets.gd` and
# `test_ground_assets.gd` can tell when the bakes have fallen behind their source.
#
# This is a maintainer convenience and not part of CI: the textures are committed, so a
# contributor without Material Maker uses them rather than regenerating them
# (`documentation/plans/2026-11-29-cobbled-ground-design.md`).
#
# Material Maker 1.7's exporter has four defects this works around:
#   * it crashes on a null rendering device unless the `mm_wait_device.gd` autoload
#     installed through `override.cfg` is present (upstream #1506). This script VERIFIES
#     both files and tells you how to add them; it does not install them. Writing an
#     autoload into third-party software the repo does not own would also leave it live in
#     ordinary GUI sessions.
#   * it never exits after a successful export (upstream #1373), so its output is watched
#     for the completion marker and the process is stopped here.
#   * despite documenting wildcards, it exports only the FIRST input, so it is invoked
#     once per file.
#   * it parses `--size` and ignores it: output is always 2048 square, which is why the
#     downsample below is this script's job and not the exporter's.
# `Done` alone is not proof of success either -- it also prints after a target it could
# not resolve -- so the log is checked for the success line as well.
#
# The export target is named HERE rather than inside the `.ptex`, so that a graph saved
# from the GUI never silently changes which maps the game gets.
#
# Usage: bash scripts/bake-materials.sh <file.ptex> [...]

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/config.sh"

# The maps the board's shaders sample. Material Maker also exports a heightmap and an
# `ORMMaterial3D` `.tres`; both are discarded -- the `.tres` is Godot 3 syntax under a
# `format=3` header and will not load in 4.7, and nothing reads the heightmap yet.
#
# Emission is conditional. A riser's web of divine light is emissive and a lid's ground is
# not, so a graph that wires nothing to its material's emission port bakes without one
# rather than committing a black PNG the game would sample for nothing.
MAPS=(albedo normal orm)
EMISSION_PORT=3
# How many pixels square the maps are written at, unless a `<graph>.ptex.size` beside the
# graph says otherwise. 256 spans two world units at `HexSpace.UV_SCALE`, about one hex;
# the lid's ground spans four and asks for 512, which is the same texel density. The size
# is data beside the art rather than a table in here, so a new graph needs no edit to this
# script.
DEFAULT_TILE_SIZE=256
TARGET="Godot/Godot 4 ORM"
TIMEOUT=300

die() {
  echo "bake-materials: $*" >&2
  exit 1
}

[[ $# -gt 0 ]] || die "usage: bash scripts/bake-materials.sh <file.ptex> [...]"

if [[ -z "${MATERIAL_MAKER:-}" ]]; then
  die "MATERIAL_MAKER is not set.
Add it to .env beside GODOT:
  MATERIAL_MAKER=\"/path/to/material_maker_1_7_linux\"
See .env.example for reference."
fi

MM_BIN="$MATERIAL_MAKER/material_maker.x86_64"
[[ -x "$MM_BIN" ]] || die "no Material Maker executable at $MM_BIN"

for workaround in override.cfg mm_wait_device.gd; do
  [[ -f "$MATERIAL_MAKER/$workaround" ]] || die "missing $MATERIAL_MAKER/$workaround.
The export segfaults on a null rendering device without it (upstream #1506). Add an
autoload that waits for mm_renderer's rendering device, and point override.cfg at it:
  [autoload]
  mm_wait_device=\"*$MATERIAL_MAKER/mm_wait_device.gd\""
done

python3 -c "import PIL" 2>/dev/null || die "Pillow is not installed (pip install Pillow).
It downsamples the 2048-square export; the exporter cannot."

# The size this graph's maps are written at, from `<graph>.ptex.size` or the default.
tile_size_for() {
  local sidecar="$1.size" size
  [[ -f "$sidecar" ]] || { echo "$DEFAULT_TILE_SIZE"; return 0; }
  size="$(tr -d '[:space:]' <"$sidecar")"
  [[ "$size" =~ ^[0-9]+$ ]] || die "$sidecar holds '$size', which is not a pixel count"
  echo "$size"
}

# Whether this graph asks for an emission map: true when something is wired to its
# material node's emission port. Read from the graph itself, so the answer cannot drift
# from the art the way a list in here would.
#
# Three answers, not two. A graph this cannot read -- no material node, a shape Material
# Maker has since changed -- must not pass for a graph that simply has no emission: that
# would skip the map silently and still record the new hash below, leaving a committed bake
# drifted from its source with `test_the_bake_still_matches_the_graph_it_came_from` green.
# The hash is the only thing that ever tells anyone, so it must not be earned by accident.
wants_emission() {
  python3 -I -c '
import json, sys

try:
    graph = json.load(open(sys.argv[1]))
    material = next(
        node["name"] for node in graph["nodes"] if node.get("type") == "material")
    port = int(sys.argv[2])
    wired = any(
        c["to"] == material and c["to_port"] == port for c in graph["connections"])
except Exception as unreadable:
    print("cannot tell whether %s wants emission: %s" % (sys.argv[1], unreadable),
          file=sys.stderr)
    sys.exit(2)
sys.exit(0 if wired else 1)
' "$1" "$EMISSION_PORT"
}

# Exports one graph into $1, leaving Material Maker's whole output there. Returns 0 on a
# verified success, 2 when it crashed or resolved no target, 3 when it timed out.
export_one() {
  local out_dir="$1" ptex="$2" log start status app_pid
  log="$(mktemp -t bake-materials.XXXXXX.log)"
  start=$(date +%s)

  # Material Maker is run from its own install directory so it finds its bundled
  # libraries and node definitions.
  (cd "$MATERIAL_MAKER" && exec stdbuf -oL -eL "$MM_BIN" \
    --export-material --target "$TARGET" -o "$out_dir" "$ptex") >"$log" 2>&1 &
  app_pid=$!

  status=3
  while :; do
    if grep -q '^Done$' "$log" 2>/dev/null; then status=0; break; fi
    if ! kill -0 "$app_pid" 2>/dev/null; then wait "$app_pid"; status=2; break; fi
    if (($(date +%s) - start >= TIMEOUT)); then break; fi
    sleep 0.5
  done

  # SIGTERM avoids Material Maker's crashing shutdown path.
  kill -TERM "$app_pid" 2>/dev/null
  for _ in $(seq 1 20); do
    kill -0 "$app_pid" 2>/dev/null || break
    sleep 0.25
  done
  kill -KILL "$app_pid" 2>/dev/null

  if [[ "$status" -eq 0 ]] && ! grep -q 'succes\{1,2\}fully exported' "$log"; then
    status=2
  fi
  if [[ "$status" -ne 0 ]]; then
    echo "bake-materials: Material Maker's log is at $log" >&2
  else
    grep -m1 '^Using target ' "$log" >&2
    rm -f "$log"
  fi
  return "$status"
}

FAILED=0
for ptex in "$@"; do
  [[ -f "$ptex" ]] || die "no such graph: $ptex"
  abs_ptex="$(cd "$(dirname "$ptex")" && pwd)/$(basename "$ptex")"
  dest_dir="$(dirname "$abs_ptex")"
  base="$(basename "${abs_ptex%.ptex}")"
  out_dir="$(mktemp -d -t bake-materials.XXXXXX)"
  tile_size="$(tile_size_for "$abs_ptex")" || exit 1
  maps=("${MAPS[@]}")
  wants_emission "$abs_ptex"
  case $? in
    0) maps+=(emission) ;;
    1) ;;
    *) die "could not read $ptex to see which maps it wants" ;;
  esac

  echo "bake-materials: $base"
  export_one "$out_dir" "$abs_ptex"
  # Captured before anything else runs: `$?` inside an `if !` body is the negation's.
  status=$?
  if [[ "$status" -ne 0 ]]; then
    case "$status" in
      2) echo "bake-materials: $base FAILED (crashed, or exported nothing)" >&2 ;;
      3) echo "bake-materials: $base TIMED OUT after ${TIMEOUT}s" >&2 ;;
    esac
    FAILED=$((FAILED + 1))
    rm -rf "$out_dir"
    continue
  fi

  missing=""
  for map in "${maps[@]}"; do
    [[ -f "$out_dir/${base}_$map.png" ]] || missing="$missing ${base}_$map.png"
  done
  if [[ -n "$missing" ]]; then
    echo "bake-materials: $base exported without:$missing" >&2
    echo "bake-materials: the graph's material node is missing those outputs" >&2
    FAILED=$((FAILED + 1))
    rm -rf "$out_dir"
    continue
  fi

  # A box filter, so a downsampled texel is the plain average of the block it covers.
  # Anything sharper rings around the hard tessera edges this whole material is made of.
  for map in "${maps[@]}"; do
    python3 -I -c '
import sys
from PIL import Image
source, destination, size = sys.argv[1], sys.argv[2], int(sys.argv[3])
Image.open(source).resize((size, size), Image.BOX).save(destination)
' "$out_dir/${base}_$map.png" "$dest_dir/${base}_$map.png" "$tile_size" \
      || die "could not downsample ${base}_$map.png"
    echo "  ${base}_$map.png  ${tile_size}x${tile_size}"
  done

  # Nothing else keeps the bakes in step with the graph: edit the graph in Material Maker
  # and the game looks identical until someone re-bakes. The committed hash is what tells
  # them, through `test_the_bake_still_matches_the_graph_it_came_from`.
  sha256sum "$abs_ptex" | cut -d' ' -f1 >"$abs_ptex.sha256"
  echo "  $(basename "$abs_ptex").sha256"
  rm -rf "$out_dir"
done

if [[ "$FAILED" -gt 0 ]]; then
  die "$FAILED of $# graph(s) failed"
fi

# Godot will not load a PNG it has never imported, so the bakes are unusable -- including
# by the tests -- until the import runs.
"$GODOT" --headless --import --path "$PROJECT_ROOT" >/dev/null 2>&1
echo "bake-materials: baked $# graph(s) and reimported"
