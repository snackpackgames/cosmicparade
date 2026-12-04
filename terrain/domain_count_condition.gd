class_name DomainCountCondition
extends SpawnCondition
## The count of zones of one domain on one side of the seam lies within a range.

enum Side { INSIDE, OUTSIDE }

@export var side := Side.INSIDE
@export var domain := Domain.Kind.FOREST
@export var minimum := 1
## `-1` means no maximum.
@export var maximum := -1


func holds(seam: SeamContext) -> bool:
	var counts := seam.inside_counts if side == Side.INSIDE else seam.outside_counts
	var count: int = counts.get(domain, 0)
	return count >= minimum and (maximum < 0 or count <= maximum)


func describe() -> String:
	var side_name := "inside" if side == Side.INSIDE else "outside"
	var domain_name: String = Domain.Kind.find_key(domain)
	var text := "%s %s >= %d" % [side_name, domain_name.capitalize(), minimum]
	if maximum >= 0:
		text += " and <= %d" % maximum
	return text
