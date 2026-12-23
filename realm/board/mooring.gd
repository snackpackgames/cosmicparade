class_name Mooring
extends Node3D
## The Shipyard Mooring's pier, as a node: it groups the pier's hex spaces the way a `Wing` groups
## a wing's, moors the ship at its berth, and carries the pier. The pier is board, so
## like a wing it projects nothing and asks nothing of the ground. Unlike a wing it can never be
## removed, only moved, and its fixture moves with it.
## https://github.com/snackpackgames/cosmicparade/issues/243

## Emitted at the end of every `lay_posts`, so a caller can count how often the posts are laid.
signal posts_laid

## The berth the ship floats at, in the pier's unrotated frame: open water, never board, standing
## off the pier so it touches only the pier's far end and the doubled ship has water round it.
const SHIP_BERTH := Vector2i(2, 1)
## The ship's waterline, measured from the board's surface: below the deck's underside, so the deck
## and the rock hide the wake where it reaches under them instead of glowing over their tops.
const SHIP_HEIGHT := -0.25
## How much larger than the model's authored size the ship is moored. Scaling the whole scene keeps
## hull, sails, wake and bob in proportion, and leaves the `.blend` at its own size.
const SHIP_SCALE := 2.0
## How long the ship takes to fade out when its pier is lifted, and back in when it is set down.
## The posts and their puddles fade with it.
## How far along its heading the ship glides when it sails out.
const SAIL_DISTANCE := 12.0
const SHIP_FADE_SECONDS := 0.3
## The posts the deck stands on, one per corner of the pier that the rock does not already hold
## up, each reaching the board's base and standing in a cosmic puddle there, or the rock top where
## the rock stops short of the deck.
## https://github.com/snackpackgames/cosmicparade/issues/285
const POST_RADIUS := 0.06
const PUDDLE_DIAMETER := 0.5
## How far under the board's base a puddle lies, so it never fights the post's foot for depth.
const PUDDLE_DROP := 0.01
const PUDDLE_SHADER := preload("res://realm/board/cosmic_puddle.gdshader")
## Corners are matched to a thousandth of a world unit, well under any real distance on the board.
const CORNER_PRECISION := 1000.0
## A rock top this close under the deck's underside, or above it, still holds the edge up.
const ROCK_HOLDS_TOLERANCE := 0.001

var mooring: PlacedWing
## The board's own pier-edge material, handed over before the first lay, so the posts and the
## pier's edges are one material.
var post_material: Material

## How long the sails take to open, and then the glide along the ship's heading, each way. Zero
## skips both, which is how the tests run it.
var sail_seconds := 2.5

var _drawn_anchor: Vector2i
var _berth_position := Vector3.ZERO
# Per-carry state, reset by `begin_carry`.
var _state: RealmState
var _origin_anchor := Vector2i.ZERO
var _origin_steps := 0
var _detached := false
var _ship_fade: Tween
# How shown the ship, posts and puddles are, 0 to 1: the one value the fade animates, which posts
# laid mid-fade read so they join it rather than popping in.
var _shown := 1.0
var _posts: Array[MeshInstance3D] = []
var _puddles: Array[MeshInstance3D] = []
var _puddle_material: ShaderMaterial
var _puddle_mesh: PlaneMesh
# Posts of one length share one mesh, so a lay allocates a mesh per distinct length, not per post.
var _post_meshes: Dictionary[int, CylinderMesh] = {}


func configure(placed: PlacedWing) -> void:
	mooring = placed
	# The node sits at the root so its hexes are placed in pier-local space, as a wing's are.
	position = HexCoordinates.center_of(placed.anchor)
	_drawn_anchor = placed.anchor
	var moored := ship()
	moored.position = (
		HexCoordinates.center_of(HexCoordinates.rotate(SHIP_BERTH, placed.steps))
		+ Vector3(0.0, SHIP_HEIGHT, 0.0)
	)
	var along := HexCoordinates.center_of(HexCoordinates.rotate(Vector2i(0, 1), placed.steps))
	_berth_position = moored.position
	moored.rotation = Vector3(0.0, atan2(along.x, along.z), 0.0)
	moored.scale = Vector3.ONE * SHIP_SCALE


## The ship moored at the berth.
func ship() -> Ship:
	return $Ship


## Opens the sails, then glides the ship out along its own heading while it fades.
func sail_out() -> void:
	var moored := ship()
	moored.depart()
	if sail_seconds > 0.0:
		await get_tree().create_timer(sail_seconds).timeout
	await _glide(_away_position(), 0.0)


## The reverse: the ship glides back in from the open water and folds its sails at the berth.
func sail_in() -> void:
	var moored := ship()
	moored.position = _away_position()
	moored.set_shown(0.0)
	await _glide(_berth_position, 1.0)
	moored.return_to_berth()


func _away_position() -> Vector3:
	return _berth_position + ship().basis.z.normalized() * SAIL_DISTANCE


func _glide(target: Vector3, shown: float) -> void:
	var moored := ship()
	if sail_seconds <= 0.0:
		moored.position = target
		moored.set_shown(shown)
		return
	var tween := create_tween().set_parallel()
	tween.tween_property(moored, "position", target, sail_seconds)
	tween.tween_method(moored.set_shown, moored.shown(), shown, sail_seconds)
	await tween.finished


## Where the node stands, as against where the pier now says it belongs.
func drawn_at() -> Vector2i:
	return _drawn_anchor


func carriable() -> Carriable:
	return $Carriable


## Readies the carriable for one carry, mirroring `Wing.begin_carry`. The grab hex is read in the
## shape's unrotated frame, so a rotation in hand pivots on it.
func begin_carry(state: RealmState, grabbed: Vector2i) -> Carriable:
	_state = state
	_detached = false
	var placed := state.geometry.mooring
	var carriable_node := carriable()
	var rules: Array[CarryRule] = [MooringAttachRule.new(state.geometry)]
	carriable_node.configure(
		placed.shape.offsets.duplicate(), placed.shape.distinct_orientations, rules
	)
	carriable_node.grab_offset = HexCoordinates.rotate(grabbed - placed.anchor, -placed.steps)
	_wire(carriable_node)
	return carriable_node


func _wire(carriable_node: Carriable) -> void:
	if carriable_node.detached.is_connected(_on_detached):
		return
	carriable_node.detached.connect(_on_detached)
	carriable_node.held.connect(_on_held)
	carriable_node.committed.connect(_on_committed)
	carriable_node.restored.connect(_on_restored)


func _ghost() -> PrismStack:
	return $Ghost


# The pier is a leaf, so it can always be lifted; its fixture leaves the board with it.
func _on_detached() -> void:
	var placed := _state.geometry.mooring
	_origin_anchor = placed.anchor
	_origin_steps = placed.steps
	if _state.geometry.lift_mooring().is_empty():
		return
	_state.follow_mooring()
	_detached = true
	_fade_ship(false)


func _on_held(held_hexes: Array[Vector2i], verdict: CarryVerdict) -> void:
	_ghost().draw_ghost(held_hexes, _state.zones(), verdict.allowed)


## Sets the pier down and stands the same fixture on it again: a pose change, never a new piece.
func _on_committed(
	_committed_hexes: Array[Vector2i], committed_orientation: int, origin: Vector2i
) -> void:
	_ghost().clear()
	if not _detached:
		return
	if _state.geometry.remoor(committed_orientation, origin).is_empty():
		return
	_state.follow_mooring()
	_detached = false
	_fade_ship(true)


## Cancel means nothing happened: the pier goes back where it was lifted from.
func _on_restored() -> void:
	_ghost().clear()
	if not _detached:
		return
	_state.geometry.remoor(_origin_steps, _origin_anchor)
	_state.follow_mooring()
	_detached = false
	_fade_ship(true)


# The ship has no berth while its pier is in hand, so it fades out on the lift and back in once the
# pier is down; the board re-poses it at the new berth while it is still faded. The posts and
# puddles ride the same fade.
func _fade_ship(shown: bool) -> void:
	if _ship_fade != null:
		_ship_fade.kill()
	_ship_fade = create_tween()
	_ship_fade.tween_method(_set_shown, _shown, 1.0 if shown else 0.0, SHIP_FADE_SECONDS)


func _set_shown(amount: float) -> void:
	_shown = amount
	ship().set_shown(amount)
	var faded: Array[MeshInstance3D] = []
	faded.append_array(_posts)
	faded.append_array(_puddles)
	for mesh in faded:
		mesh.transparency = 1.0 - amount
		mesh.visible = amount > 0.0


## The posts under the deck and their puddles, rebuilt from scratch. `deck_tops` is each pier hex's
## top height, by board hex; `board_tops` is every hex on the board's top height, so a corner the
## rock shares is left to the rock while the rock reaches the deck's underside, and is otherwise
## posted down to the highest rock top that touches it. The board calls this on every layout and
## every rebuild, which is how a move, a Swell and a hex raised by influence all reach the posts.
## https://github.com/snackpackgames/cosmicparade/issues/292
func lay_posts(
	deck_tops: Dictionary[Vector2i, float], board_tops: Dictionary[Vector2i, float]
) -> void:
	_clear_posts()
	if _puddle_material == null:
		_puddle_material = ShaderMaterial.new()
		_puddle_material.shader = PUDDLE_SHADER
		_puddle_mesh = PlaneMesh.new()
		_puddle_mesh.size = Vector2(PUDDLE_DIAMETER, PUDDLE_DIAMETER)
	var rock_tops := {}
	for hex in board_tops:
		if deck_tops.has(hex):
			continue
		for offset in HexCoordinates.corner_offsets():
			var key := _corner_key(HexCoordinates.center_of(hex) + offset)
			rock_tops[key] = maxf(rock_tops.get(key, -INF), board_tops[hex])
	var reach := HexCoordinates.CIRCUMRADIUS + 0.01
	var seen := {}
	for pier_hex in deck_tops:
		for offset in HexCoordinates.corner_offsets():
			var corner := HexCoordinates.center_of(pier_hex) + offset
			var key := _corner_key(corner)
			if seen.has(key):
				continue
			seen[key] = true
			var deck := -INF
			for hex in deck_tops:
				if HexCoordinates.center_of(hex).distance_to(corner) <= reach:
					deck = maxf(deck, deck_tops[hex])
			var top := deck - PierSpace.DECK_THICKNESS
			var foot := HexSpace.BASE_Y
			if rock_tops.has(key):
				foot = rock_tops[key]
				if foot >= top - ROCK_HOLDS_TOLERANCE:
					continue
			var local := corner - Vector3(position.x, 0.0, position.z)
			_posts.append(_post(local, top, foot))
			if not rock_tops.has(key):
				_puddles.append(_puddle(local))
	_set_shown(_shown)
	posts_laid.emit()


func posts() -> Array[MeshInstance3D]:
	return _posts


func puddles() -> Array[MeshInstance3D]:
	return _puddles


static func _corner_key(point: Vector3) -> Vector2i:
	return Vector2i(roundi(point.x * CORNER_PRECISION), roundi(point.z * CORNER_PRECISION))


func _clear_posts() -> void:
	var holder := $Posts as Node3D
	for child in holder.get_children():
		holder.remove_child(child)
		child.queue_free()
	_posts.clear()
	_puddles.clear()


func _post(at: Vector3, top: float, foot: float) -> MeshInstance3D:
	var length := top - foot
	var post := MeshInstance3D.new()
	post.mesh = _post_mesh(length)
	post.material_override = post_material
	post.position = Vector3(at.x, foot + length / 2.0, at.z)
	($Posts as Node3D).add_child(post)
	return post


func _post_mesh(length: float) -> CylinderMesh:
	var key := roundi(length * CORNER_PRECISION)
	if not _post_meshes.has(key):
		var mesh := CylinderMesh.new()
		mesh.top_radius = POST_RADIUS
		mesh.bottom_radius = POST_RADIUS
		mesh.height = length
		mesh.radial_segments = 6
		mesh.rings = 1
		_post_meshes[key] = mesh
	return _post_meshes[key]


func _puddle(at: Vector3) -> MeshInstance3D:
	var puddle := MeshInstance3D.new()
	puddle.mesh = _puddle_mesh
	puddle.material_override = _puddle_material
	puddle.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	puddle.position = Vector3(at.x, HexSpace.BASE_Y - PUDDLE_DROP, at.z)
	($Posts as Node3D).add_child(puddle)
	return puddle
