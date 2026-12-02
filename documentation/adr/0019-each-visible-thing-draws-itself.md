# Each visible thing draws itself

Every visible thing in the game is a scene that draws itself. A parent may instance child scenes
and tell them their state, but it never builds meshes on their behalf. This records the rule the
realm node composition refactor settled, so that terrain is written against it from the start
([#181](https://github.com/snackpackgames/cosmicparade/issues/181)).

Before the refactor three nodes drew other things' geometry. `FurnitureView` built the prisms for
every placed piece and for the carried ghost out of meshes assembled in code, while the pieces
themselves were `RefCounted` data with nothing in the scene. `RefusalDisplay` laid slabs over
hexes that belonged to `RealmBoard`. `SpillDisplay` drew posts past the rim for a zone it did not
own. Each was a node that knew how another thing looked, so changing a hex, a piece or a zone
meant also changing a distant drawer.

## The rule

A node draws its own geometry and nobody else's. When something visible belongs to another node,
that node carries it as a child scene and the parent only sets its state.

- A `HexSpace` has a `RefusalMark` child. The realm tells the failing hexes to show it.
- An `InfluenceProjector` draws its own zone's off-board coordinates while its piece is held.
- A `BoardPiece` draws itself through a `PrismStack` child, and is its own ghost when carried:
  the held node tints allowed or refused by the last verdict.
- A `Wing` draws its held ghost through a `Ghost` `PrismStack` child.

`FurnitureView`, `RefusalDisplay` and `SpillDisplay` are deleted.

## Terrain inherits this

Biome ground is drawn by the hex it covers, and a terrain feature is its own scene that draws
itself ([#181](https://github.com/snackpackgames/cosmicparade/issues/181), `adr/0008`). Terrain
generation decides which hexes get which biome and where features spawn. It does not build their
meshes.

## What is not governed

Derivations stay pure. `Elevation`, `Meld` and placement surveys are functions of zones and must
still be evaluable for a hypothetical pose without adding, moving or rendering a node. Drawing is
a consequence of the answer, never an input to it.

Shared helpers that a node calls on itself, such as `PrismStack` building prism meshes for the
node that owns it, are fine. The rule is about whose geometry it is, not about which function
assembles it.

## Alternatives rejected

A single drawer per kind of thing, which is what `FurnitureView` was: it keeps the scene tree
small but ties every visual change to a node that owns none of the state. Drawing inside the
derivations: it would make a hypothetical pose require a scene tree.

## Consequences

A new visible thing adds a scene, not a case in someone else's drawer. A node can be previewed in
isolation, because everything it shows is under it.
