class_name Atmosphere
extends RefCounted
## The kiln atmosphere a tile was fired in. It picks the glaze variant (adr/0022).

enum Kind { OXIDATION, REDUCTION }


static func name_of(kind: Kind) -> String:
	return "Oxidation" if kind == Kind.OXIDATION else "Reduction"
