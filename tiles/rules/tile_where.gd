class_name TileWhere
extends GameData
## Where a tile rule looks, drawn only from the adjacency graph (map #214, ticket #216).

enum Reach { THIS_TILE, ADJACENT, WITHIN, ANYWHERE }

@export var reach: Reach = Reach.ADJACENT
## Read only when `reach` is `WITHIN`.
@export var steps: int = 2
