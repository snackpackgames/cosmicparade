class_name InfluenceProjectionSpec
extends GameData
## The authored influence a thing projects: a fixed domain, or the domain of what its vessel holds.
## https://github.com/snackpackgames/cosmicparade/issues/127

@export var domain: Domain.Kind = Domain.Kind.FOREST

## When true the domain comes from the vessel's offering and `domain` is ignored.
@export var from_vessel := false

## The radius of the discs the zone is grown from. 1 is the baseline.
@export var reach := 1
