class_name HexPrismBakeRunner
extends SceneTree
## The entry point `scripts/bake-meshes.sh` runs: bakes both of the hex prism's faces and
## commits them to `assets/realm/`.
##
## A `SceneTree` rather than a scene with a script, because the one thing this has to get right
## is waiting. CSG defers its mesh update, and **how long it defers by is not ours to decide**:
## one frame is enough inside an already-running tree, and it is not enough here. Waiting a
## fixed number of frames is therefore the wrong shape -- it worked once, then stopped, and the
## failure is a bake that reports an empty CSG tree rather than anything that points at timing.
##
## So this retries: it bakes every frame until the trees give something, up to `MAX_FRAMES`, and
## only then gives up. A future Godot changing the deferral by a frame costs nothing.
##
## It lives in `realm/` beside `hex_prism_bake.gd` because `scripts/` holds bash and not
## GDScript (CLAUDE.md), and a hex's prism is realm geometry.
## https://github.com/snackpackgames/cosmicparade/issues/165

const SOURCE := "res://assets/realm/hex_prism_source.tscn"
## How many frames to let CSG take before calling the source broken rather than slow. Generous
## on purpose: the cost of waiting too long is a slower bake, and the cost of waiting too little
## is a bake that fails for a reason its own message disclaims.
## `test_hex_prism_assets.gd` measures what CSG actually needs and fails if this cannot cover it.
const MAX_FRAMES := 30
## Which tree goes where, and which share of it to keep.
const FACES := [
	["Lid", HexPrismBake.KEEP_UP, "res://assets/realm/hex_lid.res"],
	["Riser", HexPrismBake.KEEP_SIDES, "res://assets/realm/hex_riser.res"],
]

var _source: Node3D
var _frames := 0


func _initialize() -> void:
	var scene: PackedScene = load(SOURCE)
	if scene == null:
		_die("cannot load %s" % SOURCE)
		return
	_source = scene.instantiate()
	root.add_child(_source)


## Tries once a frame until CSG has something to give, then writes both faces.
##
## Returning false keeps the loop running for another frame. An empty bake is treated as "not
## yet" until the budget runs out, because an empty CSG tree and a CSG tree that has not
## computed are indistinguishable from here -- and the second is overwhelmingly the likelier.
##
## Both faces are baked before either is written. A run that saved the lid and then found the
## riser empty would leave the board half replaced and still exit reporting what it managed --
## the defect `bake-materials.sh` was hardened against at the end of #165.
func _process(_delta: float) -> bool:
	if _source == null:
		return true
	_frames += 1
	var baked: Array[ArrayMesh] = []
	for face: Array in FACES:
		var tree: CSGCombiner3D = _source.get_node_or_null(face[0] as String)
		if tree == null:
			_die("%s has no node named %s" % [SOURCE, face[0]])
			return true
		var mesh := HexPrismBake.bake(tree, face[1] as int)
		if mesh == null:
			if _frames < MAX_FRAMES:
				return false
			_die(
				(
					"%s baked nothing after %d frames -- its CSG tree is empty"
					% [face[0], _frames]
				)
			)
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
