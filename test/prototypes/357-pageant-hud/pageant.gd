extends RefCounted
## PROTOTYPE (#357) -- throwaway. A mock solo pageant, just enough to drive a HUD: a radius-3
## 3.4.6.4 ground, a bag, draw 3 / place 1, a one-step projection, melds and burgeons on the small
## shapes, three demands, one objective, a spreading blight, a cleanse target, a round limit and
## the reward roll. Rules are simplified from map #345's decisions; only the HUD is on trial.

signal changed
## A shape newly formed and paid: where (world XZ), what, and how many points.
signal paid(centre: Vector2, label: String, points: int)
signal ended

const Tilings := preload("res://tilings.gd")
const DOMAINS := ["Forest", "Flame", "Wetland", "Grassland"]
const ROUND_LIMIT := 10
const CLEANSE_TARGET := 0.75
const SPREAD := 2
const DEMANDS := [
	{"name": "Meld", "shape": "square", "fusion": "meld", "points": 2},
	{"name": "Burgeon", "shape": "square", "fusion": "burgeon", "points": 2},
	{"name": "Meld of three", "shape": "triangle", "fusion": "meld", "points": 5},
]
const OBJECTIVES := [
	"A chain of 6", "3 burgeon stacks of three at once", "2 melds of three at once",
]
const TIERS := [
	{"name": "Bronze", "min": 0, "faces": ["4 adherents", "6 adherents", "8 adherents",
		"1 clay", "1 glaze", "1 fuel"]},
	{"name": "Silver", "min": 15, "faces": ["8 adherents", "12 adherents", "16 adherents",
		"2 clay", "1 glaze", "2 fuel"]},
	{"name": "Gold", "min": 30, "faces": ["15 adherents", "20 adherents", "25 adherents",
		"3 clay", "2 glaze", "3 fuel"]},
]

var spaces: Array = []
var hexes: Array[int] = []
var bag: Array[String] = []
var bag_size := 0
var drawn: Array[String] = []
var round_number := 0
var score := 0
var objective := 0
var objective_met := false
var outcome := ""
var dice: Array = []
var demand_counts := [0, 0, 0]
var rng := RandomNumberGenerator.new()
var _formed := {}


func _init(seed_value: int) -> void:
	rng.seed = seed_value
	spaces = Tilings.hexes_and_squares(8.3)
	_link()
	for index in spaces.size():
		var space: Dictionary = spaces[index]
		space["tile"] = ""
		space["blight"] = false
		if space["kind"] == "hex":
			hexes.append(index)
			space["blight"] = space["centre"].length() > 7.0
	for i in 16:
		bag.append(DOMAINS[rng.randi_range(0, 3)])
	bag_size = bag.size()
	objective = rng.randi_range(0, OBJECTIVES.size() - 1)
	_formed = _shapes_formed()


# --- the round -----------------------------------------------------------------------------------

func start_round() -> void:
	round_number += 1
	step_blight()
	var copy := bag.duplicate()
	drawn.clear()
	for i in mini(3, copy.size()):
		drawn.append(copy.pop_at(rng.randi_range(0, copy.size() - 1)))
	changed.emit()


func place(card: int, hex: int) -> void:
	var domain := drawn[card]
	bag.erase(domain)
	spaces[hex]["tile"] = domain
	_resolve()
	_end_turn()


func pass_turn() -> void:
	_end_turn()


func withdraw() -> void:
	_finish("Withdrew")


func _end_turn() -> void:
	drawn.clear()
	if cleansed() >= CLEANSE_TARGET:
		_finish("Cleansed")
	elif round_number >= ROUND_LIMIT:
		_finish("Round limit")
	else:
		start_round()


func _finish(how: String) -> void:
	outcome = how
	var count := 1 + (2 if how == "Cleansed" else 0) + (1 if objective_met else 0)
	var tier := tier_index()
	dice.clear()
	for i in count:
		var faces: Array = TIERS[tier]["faces"]
		dice.append(faces[rng.randi_range(0, faces.size() - 1)])
	changed.emit()
	ended.emit()


func tier_index() -> int:
	var best := 0
	for index in TIERS.size():
		if score >= TIERS[index]["min"]:
			best = index
	return best


# --- rules (simplified) --------------------------------------------------------------------------

## Domains on a hex: its tile's own, plus every lattice neighbour's tile (a one-step projection).
func domains_on(hex: int) -> Array:
	var found := []
	if spaces[hex]["tile"] != "":
		found.append(spaces[hex]["tile"])
	for other in spaces[hex]["lattice"]:
		var tile: String = spaces[other]["tile"]
		if tile != "" and not tile in found:
			found.append(tile)
	return found


## "meld", "burgeon" or "" for a small shape, from the tiles on its hexes. (Simplified: the real
## rule reads every domain on a hex; here projection only wards against the blight, so the mock
## score stays readable.)
func fusion_of(shape: int) -> String:
	var sets: Array = []
	for hex in spaces[shape]["hexes"]:
		var on := [spaces[hex]["tile"]] if spaces[hex]["tile"] != "" else []
		if on.is_empty():
			return ""
		sets.append(on)
	for domain in sets[0]:
		if sets.all(func(found): return domain in found):
			return "burgeon"
	var distinct := {}
	for found in sets:
		for domain in found:
			distinct[domain] = true
	return "meld" if distinct.size() >= 2 else ""


func _resolve() -> void:
	for hex in hexes:
		if not domains_on(hex).is_empty():
			spaces[hex]["blight"] = false
	_refresh_small_blight()
	var now := _shapes_formed()
	for key in now:
		if _formed.get(key, "") == now[key]:
			continue
		var shape: int = key
		for index in DEMANDS.size():
			var demand: Dictionary = DEMANDS[index]
			if demand["shape"] == spaces[shape]["kind"] and demand["fusion"] == now[key]:
				score += demand["points"]
				demand_counts[index] += 1
				paid.emit(spaces[shape]["centre"], demand["name"], demand["points"])
	_formed = now
	if not objective_met:
		var triangles := now.keys().filter(func(k): return spaces[k]["kind"] == "triangle")
		var stacks := triangles.filter(func(k): return now[k] == "burgeon").size()
		var melds := triangles.size() - stacks
		objective_met = [_longest_chain() >= 6, stacks >= 3, melds >= 2][objective]


func _shapes_formed() -> Dictionary:
	var found := {}
	for index in spaces.size():
		if spaces[index]["kind"] != "hex" and not spaces[index]["hexes"].is_empty():
			var fusion := fusion_of(index)
			if fusion != "":
				found[index] = fusion
	return found


## The blight's next step: up to SPREAD open hexes next to it, most blighted neighbours first.
func next_blight() -> Array[int]:
	var candidates: Array[int] = []
	for hex in hexes:
		if spaces[hex]["blight"] or spaces[hex]["tile"] != "" or not domains_on(hex).is_empty():
			continue
		if _blighted_neighbours(hex) > 0:
			candidates.append(hex)
	candidates.sort_custom(func(a, b):
		var na := _blighted_neighbours(a)
		var nb := _blighted_neighbours(b)
		return na > nb or (na == nb and a < b))
	return candidates.slice(0, SPREAD)


func step_blight() -> void:
	for hex in next_blight():
		spaces[hex]["blight"] = true
	_refresh_small_blight()


func cleansed() -> float:
	var clean := hexes.filter(func(hex): return not spaces[hex]["blight"]).size()
	return float(clean) / hexes.size()


func _blighted_neighbours(hex: int) -> int:
	return spaces[hex]["lattice"].filter(func(other): return spaces[other]["blight"]).size()


func _refresh_small_blight() -> void:
	for space in spaces:
		if space["kind"] != "hex":
			space["blight"] = not space["hexes"].is_empty() \
					and space["hexes"].all(func(hex): return spaces[hex]["blight"])


func _longest_chain() -> int:
	var seen := {}
	var best := 0
	for hex in hexes:
		if spaces[hex]["tile"] == "" or seen.has(hex):
			continue
		var stack := [hex]
		var size := 0
		seen[hex] = true
		while not stack.is_empty():
			var at: int = stack.pop_back()
			size += 1
			for other in spaces[at]["lattice"]:
				if spaces[other]["tile"] != "" and not seen.has(other):
					seen[other] = true
					stack.append(other)
		best = maxi(best, size)
	return best


# --- geometry ------------------------------------------------------------------------------------

## Edge adjacency by shared edge midpoints, then each small shape's hexes (a square's two by edge,
## a triangle's three by distance) and each hex's lattice neighbours (across one square).
func _link() -> void:
	var by_edge := {}
	for index in spaces.size():
		var points: PackedVector2Array = spaces[index]["points"]
		spaces[index]["edges"] = []
		for k in points.size():
			var middle := (points[k] + points[(k + 1) % points.size()]) * 0.5
			by_edge.get_or_add(Vector2i(roundi(middle.x * 50.0), roundi(middle.y * 50.0)), []) \
					.append(index)
	for indices in by_edge.values():
		if indices.size() == 2:
			spaces[indices[0]]["edges"].append(indices[1])
			spaces[indices[1]]["edges"].append(indices[0])
	for space in spaces:
		space["hexes"] = []
		space["lattice"] = []
	for index in spaces.size():
		var space: Dictionary = spaces[index]
		if space["kind"] == "square":
			space["hexes"] = space["edges"].filter(func(o): return spaces[o]["kind"] == "hex")
		elif space["kind"] == "triangle":
			for other in spaces.size():
				if spaces[other]["kind"] == "hex" \
						and spaces[other]["centre"].distance_to(space["centre"]) < 1.7:
					space["hexes"].append(other)
	for space in spaces:
		if space["kind"] == "square" and space["hexes"].size() == 2:
			spaces[space["hexes"][0]]["lattice"].append(space["hexes"][1])
			spaces[space["hexes"][1]]["lattice"].append(space["hexes"][0])
	# Edge shapes clipped to fewer hexes than they need take no part in fusion.
	for space in spaces:
		var needed := 2 if space["kind"] == "square" else 3
		if space["kind"] != "hex" and space["hexes"].size() < needed:
			space["hexes"] = []
			space["kind"] = "edge_" + space["kind"]
