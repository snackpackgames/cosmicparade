#!/usr/bin/env bash
# scripts/assign-uids.sh — Give every scene and resource that lacks one its uid.
#
# Run after adding a hand-written .tscn or .tres, then commit the header change with it.
# Only the header line changes; a file that already has a uid is left alone. The work is in
# `common/uid_assigner.gd`; `scripts/check-uids.sh` decides which files need it.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/config.sh"
cd "$PROJECT_ROOT"

mapfile -t FILES < <(bash "$SCRIPT_DIR/check-uids.sh" --list)
if [[ ${#FILES[@]} -eq 0 ]]; then
  echo "Every scene and resource already has a uid."
  exit 0
fi

"$GODOT" --headless --path "$PROJECT_ROOT" --script res://common/uid_assigner.gd -- \
  "${FILES[@]/#/res://}"

bash "$SCRIPT_DIR/check-uids.sh"
