class_name PieceDefinition
extends GameData
## The recipe for one thing that stands on the realm board: its name and one spec per component
## it has. `BoardPiece.create` builds the instance, one component child per spec present; a spec
## that is absent means the component is absent. Furniture, shrines and the Altar are all board
## pieces, and `RealmState` keeps one occupancy index over all three — footprints never overlap is
## one rule, not three.
## https://github.com/snackpackgames/cosmicparade/issues/51
## https://github.com/snackpackgames/cosmicparade/issues/74
## https://github.com/snackpackgames/cosmicparade/issues/77

@export var piece_name: String = ""

## Whether it draws a body on its footprint. False for a piece that only holds ground, like the
## Shipyard Mooring's fixture: it keeps the pier clear and opens its ring, and the pier is its look.
## https://github.com/snackpackgames/cosmicparade/issues/285
@export var draws_body := true

## The footprint it occupies, the hex it arrives under and the gates on where it may be placed.
@export var carriable: CarriableSpec

## What it projects over the hexes it occupies; at most one per piece. Absent for a piece that
## projects nothing, and the piece then contributes `null`, never an empty zone: #37's depth tally
## counts zones, so an empty entry would be miscounted as coverage.
## https://github.com/snackpackgames/cosmicparade/issues/37
## https://github.com/snackpackgames/cosmicparade/issues/135
@export var projection: InfluenceProjectionSpec

## The capability to hold an offering. What a vessel holds is per-placement, on the node.
## https://github.com/snackpackgames/cosmicparade/issues/135
@export var vessel: VesselSpec

## The capability to read influence; at most one per piece. Its presence is the capability.
## https://github.com/snackpackgames/cosmicparade/issues/128
@export var reading: InfluenceReadingSpec

## The verbs it offers when selected, as an action ring; at most one per piece. Its presence is the
## capability: a piece with a spec is selected into a ring and never lifted directly.
## https://github.com/snackpackgames/cosmicparade/issues/239
@export var actions: ActionRingSpec
