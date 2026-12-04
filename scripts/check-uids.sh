#!/usr/bin/env bash
# scripts/check-uids.sh — Fail if any of the project's scenes or resources has no uid.
#
# A .tscn or .tres keeps its uid inside its own header, and gets one only when the editor saves
# that file. A hand-written one arrives without, and the first person to save it in the editor
# then gets an unrelated diff. `bash scripts/assign-uids.sh` fixes every file this lists.
#
# Pure bash, no Godot, so it runs inside `scripts/lint.sh` — in the pre-push hook and in CI's
# lint job, which has no Godot. `--list` prints the files and always exits 0.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR/.."

# addons/ is vendored; test/prototypes/ are separate Godot projects; .claude/ and .agents/
# hold vendored skill examples.
missing=()
while IFS= read -r -d '' file; do
  head -n 1 "$file" | grep -q ' uid="uid://' || missing+=("${file#./}")
done < <(
  find . \( -name "*.tscn" -o -name "*.tres" \) \
    -not -path "./.git/*" \
    -not -path "./.godot/*" \
    -not -path "./addons/*" \
    -not -path "./test/prototypes/*" \
    -not -path "./.worktrees/*" \
    -not -path "./.claude/*" \
    -not -path "./.agents/*" \
    -print0 | sort -z
)

if [[ "${1:-}" == "--list" ]]; then
  [[ ${#missing[@]} -eq 0 ]] || printf '%s\n' "${missing[@]}"
  exit 0
fi

if [[ ${#missing[@]} -gt 0 ]]; then
  echo "These scenes and resources have no uid:"
  printf '  %s\n' "${missing[@]}"
  echo "Run: bash scripts/assign-uids.sh"
  exit 1
fi
echo "Every scene and resource has a uid."
