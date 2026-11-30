class_name HexPrismBakeRunner
extends SceneTree
## The entry point `scripts/bake-meshes.sh` runs: bakes both of the hex prism's faces and
## commits them to `assets/realm/`.
##
## A `SceneTree` rather than a scene with a script, because the one thing this has to get right
## is waiting. CSG defers its mesh update to the end of the frame, so a bake taken in the same
## frame the source was added returns empty data. `_initialize` adds the source and `_process`
## runs a frame later, which is that wait expressed as the engine's own lifecycle rather than as
## an `await` whose timing is easy to get wrong.
##
## It lives in `realm/` beside `hex_prism_bake.gd` because `scripts/` holds bash and not
## GDScript (CLAUDE.md), and a hex's prism is realm geometry.
## https://github.com/snackpackgames/cosmicparade/issues/165

const SOURCE := "res://assets/realm/hex_prism_source.tscn"
## Which tree goes where, and which share of it to keep.
const FACES := [
	["Lid", HexPrismBake.KEEP_UP, "res://assets/realm/hex_lid.res"],
	["Riser", HexPrismBake.KEEP_SIDES, "res://assets/realm/hex_riser.res"],
]

var _source: Node3D


func _initialize() -> void:
	var scene: PackedScene = load(SOURCE)
	if scene == null:
		_die("cannot load %s" % SOURCE)
		return
	_source = scene.instantiate()
	root.add_child(_source)


## Runs one frame after `_initialize`, by which point CSG has computed.
##
## Both faces are baked before either is written. A run that saved the lid and then found the
## riser empty would leave the board half replaced and still exit reporting what it managed --
## the defect `bake-materials.sh` was hardened against at the end of #165.
func _process(_delta: float) -> bool:
	if _source == null:
		return true
	var baked: Array[ArrayMesh] = []
	for face: Array in FACES:
		var tree: CSGCombiner3D = _source.get_node_or_null(face[0] as String)
		if tree == null:
			_die("%s has no node named %s" % [SOURCE, face[0]])
			return true
		var mesh := HexPrismBake.bake(tree, face[1] as int)
		if mesh == null:
			_die("%s baked nothing -- its CSG tree is empty" % face[0])
			return true
		baked.append(mesh)

	for index in FACES.size():
		var path: String = FACES[index][2]
		var status := ResourceSaver.save(baked[index], path)
		if status != OK:
			_die("could not write %s (error %d)" % [path, status])
			return true
		print("baked %s" % path)
	return true


func _die(reason: String) -> void:
	printerr("bake-meshes: %s" % reason)
	quit(1)
