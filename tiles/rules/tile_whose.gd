class_name TileWhose
extends GameData
## Whose tiles a tile rule means: by owner and by domain kinship (map #214, ticket #216).

enum Owner { ANY, OWN, RIVAL }
enum Kinship { ANY, SHARES, DIFFERS }

@export var owner: Owner = Owner.ANY
@export var kinship: Kinship = Kinship.ANY
