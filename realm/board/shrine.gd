class_name Shrine
extends PieceDefinition
## A shrine: one hex, freely placed, projecting a disc of whatever its vessel holds. The reach is
## authored in an `InfluenceProjectionSpec` that projects from its vessel, and the vessel is a
## `VesselSpec`; what is in the vessel is per-placement state, held by each piece's own `Vessel`
## node, not on this shared resource.
## https://github.com/snackpackgames/cosmicparade/issues/74
## https://github.com/snackpackgames/cosmicparade/issues/75
