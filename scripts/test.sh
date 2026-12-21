#!/bin/bash
# scripts/test.sh — Run GUT tests
# Usage:
#   bash scripts/test.sh              # run all tests
#   bash scripts/test.sh combat       # run tests in test/unit/combat/
#   bash scripts/test.sh combat/test_hitbox.gd  # run a single test file

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
source "$SCRIPT_DIR/config.sh"

run_gut() {
  if [[ -z "$1" ]]; then
    # Writes the JUnit report CI reads, so scripts/check_test_count.sh can be run
    # locally against the same artifact. .gitignore already covers test_results.*.
    "$GODOT" -v --headless -s addons/gut/gut_cmdln.gd -gdir=res://test/unit/ -ginclude_subdirs -gjunit_xml_file="$PROJECT_ROOT/test_results.xml" -gexit --path "$PROJECT_ROOT"
  elif [[ "$1" == *.gd ]]; then
    # -gtest= only adds the file to whatever -gdir already collected, so -gdir=
    # clears .gutconfig.json's dirs (res://test/unit/) to run just this file.
    # Don't narrow with -gselect instead: it resolves the script list before the
    # pre-run hook runs, so a file that fails to parse would be dropped with exit
    # code 0 instead of being reported as a failure by test/hooks/pre_run_hook.gd.
    "$GODOT" -v --headless -s addons/gut/gut_cmdln.gd -gdir= -gtest="res://test/unit/$1" -gexit --path "$PROJECT_ROOT"
  else
    "$GODOT" -v --headless -s addons/gut/gut_cmdln.gd -gdir="res://test/unit/$1/" -ginclude_subdirs -gexit --path "$PROJECT_ROOT"
  fi
}

# The whole run is kept in logs/test_run.log (gitignored), so follow-up
# questions about it can grep that file instead of re-running the suite.
mkdir -p "$PROJECT_ROOT/logs"
OUTPUT_LOG="$PROJECT_ROOT/logs/test_run.log"
run_gut "$@" 2>&1 | tee "$OUTPUT_LOG"
GUT_EXIT=${PIPESTATUS[0]}

if grep -qE 'Could not find type "|not declared in the current scope|Could not resolve class' "$OUTPUT_LOG"; then
  echo ""
  echo "NOTE: this run logged unknown-type errors. If you just added a class_name script, the"
  echo "global class cache doesn't know it yet. Rebuild it, then re-run the tests:"
  echo "  bash scripts/import.sh"
fi

echo ""
echo "Full output: logs/test_run.log (grep it rather than re-running the suite)."

exit "$GUT_EXIT"
