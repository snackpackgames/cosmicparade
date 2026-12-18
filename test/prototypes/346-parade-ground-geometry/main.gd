extends Node3D
## PROTOTYPE (#346) -- throwaway. Should the solo parade ground be plain hexes or a mixed-polygon
## tiling? Three static 3D grounds, cycled with the bottom bar or the arrow keys:
##
##   A -- plain flat-top hexes, the realm's own grid. Fusion has no home of its own, so a meld or
##        burgeon is shown by tinting the main spaces the influence covers.
##   B -- octagons and diamonds (4.8.8), the README's example. A diamond touches four octagons;
##        a meld or burgeon lights the diamond between the tiles that make it.
##   C -- hexes, squares and triangles (3.4.6.4): the realm's hexes pushed apart. Hexes never share
##        an edge; every pair meets across a square, every trio at a triangle, and those small
##        shapes are where fusion lights.
##
## The same mock pageant sits on each: eight tiles in four domains near the centre, blight over the
## east, influence reaching one step. Hover a space to see what "adjacent" means on that ground.
## No rules, no scoring, no terrain: geometry, a camera and a tint (map #345's scope).

const Tilings := preload("res://tilings.gd")
const VARIANT_NAMES := [
	"A: Plain hexes",
	"B: Octagons + diamonds (4.8.8)",
	"C: Hexes + squares + triangles (3.4.6.4)",
]
const DOMAINS := {
	"Forest": Color("3f9b4a"),
	"Flame": Color("e8682a"),
	"Wetland": Color("2a9fb0"),
	"Grassland": Color("d8c040"),
}
const MELD := Color("d070ff")
## Where the eight mock tiles are aimed; each snaps to the nearest free main space.
const TILE_AIMS := [
	[Vector2(0, 0), "Forest"], [Vector2(1.7, 1.0), "Forest"], [Vector2(-1.7, 1.0), "Flame"],
	[Vector2(0, -2.1), "Wetland"], [Vector2(1.7, -1.0), "Flame"], [Vector2(-1.7, -1.1), "Wetland"],
	[Vector2(0, 2.3), "Grassland"], [Vector2(3.3, 0.2), "Grassland"],
]
const MAIN_TOP := 0.2
const MINOR_MODES := ["flush", "sunken", "raised"]
const INFLUENCE_MODES := ["off", "fusion on small shapes", "tint everything"]

var variant_index := 0
var radius := 5.5
var show_tiles := true
var show_blight := true
var influence_mode := 1
var minor_mode := 0
var top_down := false
var yaw := 0.0
var distance := 11.0
var spaces: Array = []
var hovered := -1
var camera: Camera3D
var board: Node3D
var panel_label: Label
var bar_label: Label


func _ready() -> void:
	_build_world()
	_build_ui()
	_rebuild()
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		_capture(args[0])


## Renders every variant, angled and top-down, to <dir>/variant_<x>_<view>.png, then quits.
func _capture(directory: String) -> void:
	for index in VARIANT_NAMES.size():
		variant_index = index
		_rebuild()
		for view in ["angled", "top", "adjacency"]:
			top_down = view != "angled"
			hovered = _nearest_free_main(Vector2(0.8, 3.6)) if view == "adjacency" else -1
			_redraw()
			_place_camera()
			await get_tree().create_timer(0.8).timeout
			var image := get_viewport().get_texture().get_image()
			image.save_png("%s/variant_%s_%s.png" % [directory, "abc"[index], view])
	get_tree().quit()


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key and key.pressed and not key.echo:
		match key.keycode:
			KEY_LEFT: _set_variant(variant_index - 1)
			KEY_RIGHT: _set_variant(variant_index + 1)
			KEY_Q: yaw -= PI / 12.0
			KEY_E: yaw += PI / 12.0
			KEY_T: top_down = not top_down
			KEY_EQUAL, KEY_KP_ADD: radius += 0.5
			KEY_MINUS, KEY_KP_SUBTRACT: radius = maxf(2.5, radius - 0.5)
			KEY_1: show_tiles = not show_tiles
			KEY_2: show_blight = not show_blight
			KEY_3: influence_mode = (influence_mode + 1) % INFLUENCE_MODES.size()
			KEY_4: minor_mode = (minor_mode + 1) % MINOR_MODES.size()
			_: return
		if key.keycode in [KEY_EQUAL, KEY_KP_ADD, KEY_MINUS, KEY_KP_SUBTRACT]:
			_rebuild()
		else:
			_redraw()
	var button := event as InputEventMouseButton
	if button and button.pressed:
		if button.button_index == MOUSE_BUTTON_WHEEL_UP:
			distance = maxf(6.0, distance - 1.0)
		elif button.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			distance = minf(30.0, distance + 1.0)
		_place_camera()
	var motion := event as InputEventMouseMotion
	if motion:
		var picked := _pick(motion.position)
		if picked != hovered:
			hovered = picked
			_redraw()


func _set_variant(index: int) -> void:
	variant_index = wrapi(index, 0, VARIANT_NAMES.size())
	_rebuild()


# --- state ---------------------------------------------------------------------------------------

## Builds the tiling, its edge adjacency, the mock tiles and the blight.
func _rebuild() -> void:
	match variant_index:
		0: spaces = Tilings.hexes(radius)
		1: spaces = Tilings.octagons(radius)
		2: spaces = Tilings.hexes_and_squares(radius)
	_link_edges()
	for space in spaces:
		space["tile"] = ""
		space["blight"] = false
	for aim in TILE_AIMS:
		var index := _nearest_free_main(aim[0])
		if index >= 0:
			spaces[index]["tile"] = aim[1]
	for space in spaces:
		if space["main"]:
			var centre: Vector2 = space["centre"]
			var angle := rad_to_deg(centre.angle())
			space["blight"] = space["tile"] == "" and centre.length() > radius * 0.45 \
					and angle > -50.0 and angle < 50.0
	for space in spaces:
		if not space["main"]:
			var all_blighted := true
			for other in space["edges"]:
				all_blighted = all_blighted and spaces[other]["blight"]
			space["blight"] = all_blighted and not space["edges"].is_empty()
	hovered = -1
	_redraw()


## Two spaces are edge-adjacent when they share an edge, found by matching edge midpoints.
func _link_edges() -> void:
	var by_edge := {}
	for index in spaces.size():
		var points: PackedVector2Array = spaces[index]["points"]
		spaces[index]["edges"] = []
		for k in points.size():
			var middle := (points[k] + points[(k + 1) % points.size()]) * 0.5
			var key := Vector2i(roundi(middle.x * 50.0), roundi(middle.y * 50.0))
			by_edge.get_or_add(key, []).append(index)
	for indices in by_edge.values():
		if indices.size() == 2:
			spaces[indices[0]]["edges"].append(indices[1])
			spaces[indices[1]]["edges"].append(indices[0])


## The main spaces one step from a main space: across a shared edge, or across one small shape.
func _main_reach(index: int) -> Dictionary:
	var direct := []
	var through := []
	for other in spaces[index]["edges"]:
		if spaces[other]["main"]:
			direct.append(other)
	for other in spaces[index]["edges"]:
		if not spaces[other]["main"]:
			for beyond in spaces[other]["edges"]:
				if beyond != index and spaces[beyond]["main"] and not beyond in direct \
						and not beyond in through:
					through.append(beyond)
	return {"direct": direct, "through": through}


func _nearest_free_main(aim: Vector2) -> int:
	var best := -1
	var best_distance := INF
	for index in spaces.size():
		var space: Dictionary = spaces[index]
		var gap: float = space["centre"].distance_to(aim)
		if space["main"] and space["tile"] == "" and gap < best_distance:
			best = index
			best_distance = gap
	return best


## The domains whose tile influence reaches each space, a tile reaching every main space one step
## away and every small shape it touches. Returns index -> Array of domain names, one per tile.
func _influence() -> Dictionary:
	var reach := {}
	for index in spaces.size():
		var domain: String = spaces[index]["tile"]
		if domain == "":
			continue
		var touched: Array = spaces[index]["edges"].duplicate()
		var mains := _main_reach(index)
		touched.append_array(mains["through"])
		for other in touched:
			if spaces[other]["tile"] == "":
				reach.get_or_add(other, []).append(domain)
	return reach


# --- drawing -------------------------------------------------------------------------------------

func _redraw() -> void:
	for child in board.get_children():
		child.queue_free()
	var reach := _influence() if show_tiles and influence_mode > 0 else {}
	var highlight := {}
	if hovered >= 0:
		highlight[hovered] = Color.WHITE
		var mains := _main_reach(hovered)
		for other in spaces[hovered]["edges"]:
			highlight[other] = Color("ffe680")
		for other in mains["through"]:
			highlight[other] = Color("80c8ff")
	for index in spaces.size():
		var space: Dictionary = spaces[index]
		var top := MAIN_TOP
		if not space["main"]:
			top += [0.0, -0.12, 0.08][minor_mode]
		var colour := Color("8a8478") if space["main"] else Color("a49c8c")
		var glow := Color.BLACK
		if show_blight and space["blight"]:
			colour = Color("1c1a12")
			glow = Color("3a4a10") * 0.5
		var domains: Array = reach.get(index, [])
		if not domains.is_empty() and not (show_blight and space["blight"]):
			var fused := _fusion(domains)
			# On plain hexes the main spaces are the only place fusion can show. On the mixed
			# grounds, "fusion on small shapes" tints a main space only by a single domain's
			# reach and leaves melds and burgeons to the small shapes.
			var tint_all := influence_mode == 2 or variant_index == 0
			if space["main"] and (tint_all or _single_domain(domains)):
				var strength := 0.3 if not tint_all else (0.45 if domains.size() == 1 else 0.75)
				colour = colour.lerp(fused if tint_all else DOMAINS[domains[0]], strength)
				if domains.size() > 1 and tint_all:
					glow = fused * 0.5
			elif not space["main"] and domains.size() > 1:
				colour = fused
				glow = fused * 0.8
		if highlight.has(index):
			colour = colour.lerp(highlight[index], 0.6)
		_add_prism(space["points"], space["centre"], 0.93, 0.0, top, colour, glow)
		if show_tiles and space["tile"] != "":
			var domain_colour: Color = DOMAINS[space["tile"]]
			_add_prism(space["points"], space["centre"], 0.7, top, top + 0.18, domain_colour,
					domain_colour * 0.25)
	_refresh_panel(reach)


func _single_domain(domains: Array) -> bool:
	for domain in domains:
		if domain != domains[0]:
			return false
	return true


## A meld (two or more domains) shows the meld colour; a burgeon (one domain, twice) shows that
## domain brighter; a single reach shows the domain itself.
func _fusion(domains: Array) -> Color:
	var distinct := {}
	for domain in domains:
		distinct[domain] = true
	if distinct.size() > 1:
		return MELD
	var colour: Color = DOMAINS[domains[0]]
	return colour.lightened(0.35) if domains.size() > 1 else colour


func _add_prism(points: PackedVector2Array, centre: Vector2, inset: float, bottom: float,
		top: float, colour: Color, glow: Color) -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ring := PackedVector2Array()
	for point in points:
		ring.append(centre + (point - centre) * inset)
	for k in ring.size():
		var a := ring[k]
		var b := ring[(k + 1) % ring.size()]
		tool.add_vertex(Vector3(centre.x, top, centre.y))
		tool.add_vertex(Vector3(a.x, top, a.y))
		tool.add_vertex(Vector3(b.x, top, b.y))
		for corner in [Vector3(a.x, top, a.y), Vector3(b.x, top, b.y), Vector3(b.x, bottom, b.y),
				Vector3(a.x, top, a.y), Vector3(b.x, bottom, b.y), Vector3(a.x, bottom, a.y)]:
			tool.add_vertex(corner)
	tool.generate_normals()
	var material := StandardMaterial3D.new()
	material.albedo_color = colour
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.roughness = 0.8
	if glow != Color.BLACK:
		material.emission_enabled = true
		material.emission = glow
	var mesh := MeshInstance3D.new()
	mesh.mesh = tool.commit()
	mesh.material_override = material
	board.add_child(mesh)


func _pick(screen: Vector2) -> int:
	var origin := camera.project_ray_origin(screen)
	var direction := camera.project_ray_normal(screen)
	if absf(direction.y) < 0.001:
		return -1
	var travel := (MAIN_TOP - origin.y) / direction.y
	var hit := origin + direction * travel
	var point := Vector2(hit.x, hit.z)
	for index in spaces.size():
		if Geometry2D.is_point_in_polygon(point, spaces[index]["points"]):
			return index
	return -1


# --- world and panel -----------------------------------------------------------------------------

func _build_world() -> void:
	var environment := WorldEnvironment.new()
	environment.environment = Environment.new()
	environment.environment.background_mode = Environment.BG_COLOR
	environment.environment.background_color = Color("120c24")
	environment.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.environment.ambient_light_color = Color("8080a0")
	environment.environment.ambient_light_energy = 0.6
	add_child(environment)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, 30, 0)
	sun.shadow_enabled = true
	add_child(sun)
	camera = Camera3D.new()
	add_child(camera)
	board = Node3D.new()
	add_child(board)
	_place_camera()


func _place_camera() -> void:
	var pitch := deg_to_rad(89.0 if top_down else 52.0)
	var offset := Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch)) * distance
	camera.position = offset
	camera.look_at(Vector3.ZERO, Vector3.UP if not top_down else Vector3(-sin(yaw), 0, -cos(yaw)))


func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var panel := PanelContainer.new()
	panel.anchor_left = 1.0
	panel.anchor_right = 1.0
	panel.offset_left = -430
	panel.offset_top = 12
	panel.offset_right = -12
	layer.add_child(panel)
	panel_label = Label.new()
	panel_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	panel.add_child(panel_label)
	var bar := HBoxContainer.new()
	bar.anchor_top = 1.0
	bar.anchor_bottom = 1.0
	bar.offset_top = -52
	bar.offset_left = 12
	bar.offset_bottom = -12
	layer.add_child(bar)
	for index in VARIANT_NAMES.size():
		var button := Button.new()
		button.text = VARIANT_NAMES[index]
		button.focus_mode = Control.FOCUS_NONE
		button.pressed.connect(_set_variant.bind(index))
		bar.add_child(button)
	bar_label = Label.new()
	bar.add_child(bar_label)


func _refresh_panel(reach: Dictionary) -> void:
	var counts := {}
	var degree := {}
	for space in spaces:
		counts[space["kind"]] = counts.get(space["kind"], 0) + 1
		degree.get_or_add(space["kind"], {})[space["edges"].size()] = true
	var lines := ["PROTOTYPE #346 -- %s" % VARIANT_NAMES[variant_index], ""]
	lines.append("Ground radius %.1f  (+/- to change)" % radius)
	for kind in counts:
		lines.append("  %d %s  (edge neighbours: %s)" % [counts[kind], kind,
				", ".join(degree[kind].keys().map(func(n): return str(n)))])
	var melds := 0
	var burgeons := 0
	for index in reach:
		var distinct := {}
		for domain in reach[index]:
			distinct[domain] = true
		if distinct.size() > 1:
			melds += 1
		elif reach[index].size() > 1:
			burgeons += 1
	lines.append("Spaces showing a meld: %d   a burgeon: %d" % [melds, burgeons])
	lines.append("")
	if hovered >= 0:
		var space: Dictionary = spaces[hovered]
		var mains := _main_reach(hovered)
		var kinds := {}
		for other in space["edges"]:
			kinds[spaces[other]["kind"]] = kinds.get(spaces[other]["kind"], 0) + 1
		lines.append("Hovered: %s%s%s" % [space["kind"],
				"  [tile: %s]" % space["tile"] if space["tile"] != "" else "",
				"  [blighted]" if space["blight"] else ""])
		lines.append("  shares an edge with (yellow): %s" % str(kinds))
		lines.append("  main spaces across an edge: %d" % mains["direct"].size())
		lines.append("  main spaces across one small shape (blue): %d" % mains["through"].size())
		if reach.has(hovered):
			lines.append("  influence reaching it: %s" % ", ".join(reach[hovered]))
	else:
		lines.append("Hover a space to see its neighbours.")
	lines.append("")
	lines.append("1 tiles: %s   2 blight: %s" % [show_tiles, show_blight])
	lines.append("3 influence: %s" % INFLUENCE_MODES[influence_mode])
	lines.append("4 small shapes: %s" % MINOR_MODES[minor_mode])
	lines.append("Q/E rotate, T top-down, wheel zoom, arrows switch variant")
	panel_label.text = "\n".join(lines)
	bar_label.text = "   < > or the buttons switch variant"
