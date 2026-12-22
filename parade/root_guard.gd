class_name RootGuard
extends RefCounted
## A root on the parade ground: each tile it covers may shrug off `charges` flips. It is asked at
## the time, so it guards tiles that arrive after it too (#349).
## https://github.com/snackpackgames/cosmicparade/issues/349

var where: TileWhere
var whose: TileWhose
var boosted := false
var charges := 1
## Charges already spent, per target.
var spent: Dictionary[PlacedTile, int] = {}


static func create(
	new_where: TileWhere, new_whose: TileWhose, new_boosted: bool, new_charges: int
) -> RootGuard:
	var guard := RootGuard.new()
	guard.where = new_where
	guard.whose = new_whose
	guard.boosted = new_boosted
	guard.charges = new_charges
	return guard


## Charges this guard still holds for `target`: 0 unless the target matches.
func left_for(rooter: PlacedTile, target: PlacedTile) -> int:
	if not TileMatch.is_match(rooter, target, where, whose, boosted):
		return 0
	return maxi(charges - spent.get(target, 0), 0)
