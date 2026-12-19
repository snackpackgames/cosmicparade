#!/usr/bin/env bash
# Mirrors .claude/skills/ into .agents/skills/, where agents other than Claude
# Code look for skills. .claude/skills/ is the source; never edit the mirror by
# hand (a deny rule in .claude/settings.json blocks Claude from doing so).
#
#   bash scripts/sync-skills.sh          # make .agents/skills/ match
#   bash scripts/sync-skills.sh --check  # exit 1 if the mirror has drifted
#
# Skills listed in CLAUDE_ONLY are project-owned Claude Code workflows and stay
# out of the mirror. Every other skill is copied exactly, and the mirror holds
# nothing else. --check ignores CRLF versus LF, since git normalizes both.
# Ported from Rubbley's scripts/sync-skills.sh.

set -euo pipefail

CLAUDE_ONLY=(
	aseprite
	groom-backlog
	pixel-composer
	unslop
	wayfinder-chart
	wayfinder-handoff
)

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source_dir="$root/.claude/skills"
mirror_dir="$root/.agents/skills"

claude_only() {
	local name
	for name in "${CLAUDE_ONLY[@]}"; do
		[ "$name" = "$1" ] && return 0
	done
	return 1
}

expected=()
for dir in "$source_dir"/*/; do
	name="$(basename "$dir")"
	claude_only "$name" || expected+=("$name")
done

case "${1:-}" in
	"")
		rm -rf "$mirror_dir"
		mkdir -p "$mirror_dir"
		for name in "${expected[@]}"; do
			cp -Rp "$source_dir/$name" "$mirror_dir/$name"
		done
		;;
	--check)
		drift=false
		for name in "${expected[@]}"; do
			diff -r -q --strip-trailing-cr "$source_dir/$name" "$mirror_dir/$name" >&2 || drift=true
		done
		for dir in "$mirror_dir"/*/; do
			[ -d "$dir" ] || continue
			name="$(basename "$dir")"
			if [ ! -d "$source_dir/$name" ] || claude_only "$name"; then
				echo "Unexpected skill in the mirror: .agents/skills/$name" >&2
				drift=true
			fi
		done
		if $drift; then
			echo ".agents/skills/ has drifted from .claude/skills/; run bash scripts/sync-skills.sh" >&2
			exit 1
		fi
		;;
	*)
		echo "Usage: bash scripts/sync-skills.sh [--check]" >&2
		exit 2
		;;
esac
