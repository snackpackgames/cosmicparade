#!/usr/bin/env bash
# Stop hook: gdlint on the .gd files this branch changed, before Claude ends a turn.
#
# Covers every .gd file changed since the branch left main, committed or not,
# with the same exclusions as scripts/lint.sh. On a lint error it exits 2:
# Claude Code then sends stderr back to Claude, which keeps working until lint
# passes. Claude Code stops honouring the block after eight in a row.
#
# This is the gate CI runs (scripts/lint.sh), scoped to changed files so it
# takes about a second. If gdlint isn't installed it skips lint; the pre-push
# hook and CI still lint. It also checks the .agents/skills mirror when a skill
# changed (scripts/sync-skills.sh), and scene/resource uids when a .tscn or
# .tres changed (scripts/check-uids.sh).

set -uo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
cd "$root" || exit 0
cat >/dev/null # hook input; not needed

base="$(git merge-base HEAD origin/main 2>/dev/null || git rev-parse HEAD 2>/dev/null)" || exit 0
changed="$(
	{
		git diff --name-only --diff-filter=ACMR "$base" --
		git ls-files --others --exclude-standard
	} | sort -u
)"
[ -n "$changed" ] || exit 0

failed=()

if grep -qE '^\.(claude|agents)/skills/' <<<"$changed" && [ -x scripts/sync-skills.sh ]; then
	scripts/sync-skills.sh --check >&2 || failed+=("skills mirror (run scripts/sync-skills.sh)")
fi

files=()
while IFS= read -r file; do
	case "$file" in
		addons/* | .worktrees/* | .claude/* | .agents/* | */node_modules/*) ;;
		*.gd) [ -f "$file" ] && files+=("$file") ;;
	esac
done <<<"$changed"

if [ "${#files[@]}" -gt 0 ]; then
	if command -v gdlint >/dev/null 2>&1; then
		gdlint=(gdlint)
	elif python -c "import gdtoolkit" >/dev/null 2>&1; then
		gdlint=(python -m gdtoolkit.linter)
	else
		gdlint=()
	fi
	if [ "${#gdlint[@]}" -gt 0 ]; then
		for ((i = 0; i < ${#files[@]}; i += 200)); do
			"${gdlint[@]}" "${files[@]:i:200}" >&2 || failed+=("gdlint")
		done
	fi
fi

# A hand-written .tscn/.tres has no uid until the editor saves it (scripts/check-uids.sh).
if grep -qE '\.(tscn|tres)$' <<<"$changed"; then
	bash scripts/check-uids.sh >&2 || failed+=("scene/resource uids (run bash scripts/assign-uids.sh)")
fi

if [ "${#failed[@]}" -gt 0 ]; then
	echo "Not done yet: these gates fail on files this branch changed: ${failed[*]}." >&2
	echo "Fix them, then finish. CI runs bash scripts/lint.sh over the whole project." >&2
	exit 2
fi
exit 0
