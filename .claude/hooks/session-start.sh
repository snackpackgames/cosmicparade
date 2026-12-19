#!/usr/bin/env bash
# SessionStart hook. Replaces two instructions that used to live in AGENTS.md:
#
# - Every session: install the pre-push hook (branch names, gdlint, freshness
#   checks) if it's missing.
# - Cloud sessions only: install gdtoolkit (4.x, as CI installs it) and download
#   the pinned Godot into .env with scripts/ensure-godot.sh, so tests and lint
#   work from the first command.
#
# Each step is skipped once done, so resumes and compactions stay fast.
# Output goes to stderr: SessionStart stdout would be added to Claude's context.

set -uo pipefail

cd "${CLAUDE_PROJECT_DIR:-.}" || exit 0

if [ -d .git/hooks ] && [ ! -f .git/hooks/pre-push ]; then
	bash scripts/install-hooks.sh >&2 || true
fi

if [ "${CLAUDE_CODE_REMOTE:-}" != "true" ]; then
	exit 0
fi

if ! command -v gdlint >/dev/null 2>&1; then
	python3 -m pip install -q "gdtoolkit==4.*" >&2
fi

if ! grep -qs '^GODOT=' .env; then
	bash scripts/ensure-godot.sh >&2
fi
