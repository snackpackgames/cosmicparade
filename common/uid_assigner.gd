class_name UidAssigner
extends SceneTree
## The entry point `scripts/assign-uids.sh` runs: gives each scene or resource named on the
## command line the uid the editor would have given it on its first save.
##
## A hand-written `.tscn`/`.tres` has no uid until the editor saves *that file* -- opening the
## project is not enough. Re-saving it through the editor works but rewrites far more than the
## header: it drops default-valued properties, adds node ids, and copies shader defaults into
## materials, which would freeze them. `ResourceSaver.set_uid` touches only the header line.
##
## It lives in `common/` because `scripts/` holds bash and not GDScript (CLAUDE.md), and every
## system's scenes and resources need it.


func _init() -> void:
	var failed := false
	for path in OS.get_cmdline_user_args():
		var err := assign(path)
		if err == OK:
			print("uid: %s" % path)
		else:
			push_error("could not give %s a uid: %s" % [path, error_string(err)])
			failed = true
	quit(1 if failed else 0)


## Gives `path` a fresh uid. Leaves a file that already has one alone, so running this twice
## never changes an id something else already refers to.
static func assign(path: String) -> Error:
	if not FileAccess.file_exists(path):
		return ERR_FILE_NOT_FOUND
	if has_uid(path):
		return OK
	return ResourceSaver.set_uid(path, ResourceUID.create_id())


## Whether the header of the text scene or resource at `path` carries a uid.
static func has_uid(path: String) -> bool:
	var file := FileAccess.open(path, FileAccess.READ)
	return file != null and file.get_line().contains(' uid="uid://')
