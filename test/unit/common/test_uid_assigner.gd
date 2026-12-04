extends GutTest
## `UidAssigner` gives a hand-written scene or resource the uid the editor would have, and
## changes nothing else about the file.

const BODY := "\n[resource]\nmetadata/note = \"hand-written\"\n"
## Under `.godot/`: `set_uid` refuses `user://`, and git and `check-uids.sh` both ignore `.godot/`.
const PATH := "res://.godot/test_uid_assigner.tres"


func before_each() -> void:
	var file := FileAccess.open(PATH, FileAccess.WRITE)
	file.store_string("[gd_resource type=\"Resource\" format=3]\n" + BODY)
	file.close()


func after_each() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH))


func test_a_resource_without_a_uid_gets_one() -> void:
	assert_false(UidAssigner.has_uid(PATH), "the fixture starts without a uid")
	assert_eq(UidAssigner.assign(PATH), OK)
	assert_true(UidAssigner.has_uid(PATH))


func test_only_the_header_changes() -> void:
	UidAssigner.assign(PATH)
	assert_true(UidAssigner.has_uid(PATH))
	var text := FileAccess.get_file_as_string(PATH)
	assert_true(text.ends_with(BODY), "everything below the header is untouched")


func test_a_second_run_keeps_the_first_uid() -> void:
	UidAssigner.assign(PATH)
	var first := FileAccess.open(PATH, FileAccess.READ).get_line()
	UidAssigner.assign(PATH)
	assert_eq(FileAccess.open(PATH, FileAccess.READ).get_line(), first)


func test_a_missing_file_is_an_error() -> void:
	assert_eq(UidAssigner.assign("res://.godot/no_such_file.tres"), ERR_FILE_NOT_FOUND)
