extends GutTest
## Pins how the project connects signals.
##
## Lives at the root of test/unit/ for the same reason `test_project_settings.gd` does: the
## mirror rule governs tests of source files, and this test's subject is every source file at
## once.
##
## Both rules below are satisfied today and have never been violated. That is the point of
## writing them down now rather than after the first one bites -- the same standing as
## `test_every_face_is_wound_so_it_is_not_culled`, which cannot fail while CSG authors the
## winding but stays because the pipeline might change.
##
## `godot-master`'s `auditor_audit_signals.py` is meant to check the second of these and cannot:
## it ignores its path argument and hardcodes a scan of the working directory, so run from the
## repo root it reports the vendored skill trees' own example scripts and nothing of this
## project's. A test is the better shape anyway -- it runs in CI rather than when someone
## remembers.

## Where the game's own GDScript lives. Named rather than walked from the root, so the vendored
## skill trees under `.claude/` and `.agents/` cannot be swept up the way the linter once swept
## them -- and so `addons/` stays out, since GUT is not ours to police.
const SOURCE_DIRS := ["res://realm", "res://common", "res://ui"]
const TEST_DIRS := ["res://test"]


## Godot 3's `connect("name", target, "method")` still parses in Godot 4 and does nothing at
## all: no error, no connection. It is never correct, so it is banned in tests too.
func test_no_signal_is_connected_by_name() -> void:
	var offenders: Array[String] = []
	for path: String in _gdscript_in(SOURCE_DIRS + TEST_DIRS):
		var source := FileAccess.get_file_as_string(path)
		for line_number in source.split("\n").size():
			var line: String = source.split("\n")[line_number]
			if _is_comment(line):
				continue
			# Built from pieces: spelling it out would make this file match itself.
			if line.contains("connect(" + "\""):
				offenders.append("%s:%d" % [path, line_number + 1])
	assert_eq(
		offenders,
		[] as Array[String],
		"a string-named connect silently does nothing in Godot 4: %s" % str(offenders)
	)


## A lambda that captures a local cannot be auto-disconnected, so it outlives whatever it closed
## over and crashes when the signal fires. Banned in the game's own code.
##
## Tests are deliberately exempt: the hazard is a long-lived emitter outliving its target, and a
## test's objects are freed with the test. A rule that forbade them there would be a constraint
## without a reason.
func test_no_signal_is_connected_to_a_lambda_in_the_games_own_code() -> void:
	var offenders: Array[String] = []
	for path: String in _gdscript_in(SOURCE_DIRS):
		var source := FileAccess.get_file_as_string(path)
		var lines := source.split("\n")
		for line_number in lines.size():
			var line: String = lines[line_number]
			if _is_comment(line):
				continue
			if line.contains(".connect(func"):
				offenders.append("%s:%d" % [path, line_number + 1])
	assert_eq(
		offenders,
		[] as Array[String],
		"a capturing lambda is never auto-disconnected: %s" % str(offenders)
	)


## Proves the walk reaches real files. Without it, a typo in `SOURCE_DIRS` would make both rules
## above pass by scanning nothing at all -- the quietest way for a guard to stop guarding.
func test_the_scan_actually_reads_the_projects_scripts() -> void:
	var source := _gdscript_in(SOURCE_DIRS)
	assert_gt(source.size(), 40, "the source walk found almost nothing")
	assert_has(source, "res://realm/realm.gd", "the realm's own orchestrator must be scanned")
	assert_gt(_gdscript_in(TEST_DIRS).size(), 40, "the test walk found almost nothing")


func _is_comment(line: String) -> bool:
	return line.strip_edges().begins_with("#")


## Every `.gd` under `roots`, recursively. This file is skipped: it carries both banned patterns
## as the text it searches for, and would otherwise be its own first offender.
func _gdscript_in(roots: Array) -> Array[String]:
	var found: Array[String] = []
	var mine: String = (get_script() as Script).resource_path
	var pending: Array[String] = []
	pending.assign(roots)
	while not pending.is_empty():
		var directory: String = pending.pop_back()
		var handle := DirAccess.open(directory)
		if handle == null:
			continue
		for name in handle.get_directories():
			pending.append("%s/%s" % [directory, name])
		for name in handle.get_files():
			if not name.ends_with(".gd"):
				continue
			var path := "%s/%s" % [directory, name]
			if path != mine:
				found.append(path)
	return found
