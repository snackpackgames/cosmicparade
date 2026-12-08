class_name Kiln
extends RefCounted
## Fires tiles from the stock and lustres them in the cabinet. Firing is deterministic and
## immediate (#219); shrines gate clays only (#220).

const ROMAN := ["", "I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X"]

var roster: TileRoster
var stock: MaterialStock
var cabinet: Cabinet
var bond_tier: int
var grail_capacity := 1


func _init(tile_roster: TileRoster, material_stock: MaterialStock, tile_cabinet: Cabinet) -> void:
	roster = tile_roster
	stock = material_stock
	cabinet = tile_cabinet
	bond_tier = tile_roster.starting_bond_tier


func clay_refusal(clay: Clay, reading: AltarReading) -> String:
	var missing: Array[String] = []
	for domain in clay.domains:
		if reading.count_for(domain) < 1:
			missing.append("a " + TileColours.domain_name(domain))
	if missing.is_empty():
		return ""
	return "Needs %s shrine reaching the Altar" % " and ".join(missing)


func fire_refusal(clay: Clay, glaze: Glaze, fuel: Fuel, reading: AltarReading) -> String:
	var refusal := clay_refusal(clay, reading)
	if not refusal.is_empty():
		return refusal
	if stock.count(clay) < 1:
		return "No %s in stock" % clay.clay_name
	if stock.count(glaze) < 1:
		return "No %s in stock" % glaze.glaze_name
	if stock.count(fuel) < 1:
		return "No %s in stock" % fuel.fuel_name
	return ""


## The tile a firing would make. It uses nothing.
func preview(clay: Clay, glaze: Glaze, fuel: Fuel) -> Tile:
	return Tile.create(clay, glaze, fuel.atmosphere)


func fire(clay: Clay, glaze: Glaze, fuel: Fuel, reading: AltarReading) -> Tile:
	if not fire_refusal(clay, glaze, fuel, reading).is_empty():
		return null
	stock.take(clay)
	stock.take(glaze)
	stock.take(fuel)
	var tile := preview(clay, glaze, fuel)
	cabinet.add(tile)
	return tile


func fire_many(
	clay: Clay, glaze: Glaze, fuel: Fuel, reading: AltarReading, times: int
) -> Array[Tile]:
	var fired: Array[Tile] = []
	for i in times:
		var tile := fire(clay, glaze, fuel, reading)
		if tile == null:
			break
		fired.append(tile)
	return fired


func most_firable(clay: Clay, glaze: Glaze, fuel: Fuel, reading: AltarReading) -> int:
	if not clay_refusal(clay, reading).is_empty():
		return 0
	return mini(stock.count(clay), mini(stock.count(glaze), stock.count(fuel)))


## The first fuel of that atmosphere with stock, else the first of that atmosphere.
func fuel_for(atmosphere: Atmosphere.Kind) -> Fuel:
	var first: Fuel = null
	for fuel in roster.fuels:
		if fuel.atmosphere != atmosphere:
			continue
		if stock.count(fuel) > 0:
			return fuel
		if first == null:
			first = fuel
	return first


func lustre_refusal(candidate: Lustre) -> String:
	if candidate.tier > bond_tier:
		return "Needs bond tier %s" % _roman(candidate.tier)
	return ""


## Moves one copy to the lustred stack, free of cost. Null when refused.
func lustre(tile: Tile, chosen: Lustre) -> Tile:
	if tile.lustre != null or cabinet.count(tile) < 1 or not lustre_refusal(chosen).is_empty():
		return null
	cabinet.take(tile)
	var lustred := tile.with_lustre(chosen)
	cabinet.add(lustred)
	return lustred


## The debug raise, capped at the highest tier the lustre list offers.
func raise_bond() -> void:
	bond_tier = mini(bond_tier + 1, roster.lustre_list.highest_tier())


func _roman(value: int) -> String:
	return ROMAN[value] if value < ROMAN.size() else str(value)
