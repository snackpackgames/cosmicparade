# The parade ground is hexes with squares and triangles between

Decided on map [#345](https://github.com/snackpackgames/cosmicparade/issues/345), in [#346](https://github.com/snackpackgames/cosmicparade/issues/346) (geometry), [#352](https://github.com/snackpackgames/cosmicparade/issues/352) (placement)
and [#360](https://github.com/snackpackgames/cosmicparade/issues/360) (places). Answers the README's former open question *Parade ground geometry*.

The solo parade ground is the rhombitrihexagonal tiling (3.4.6.4): hexes, squares and triangles,
all flush and at the same height, on a ground of radius 3. Prototype:
`test/prototypes/346-parade-ground-geometry/`, on the branch
`research/346-parade-ground-geometry-prototype`.

- **The hexes are the realm's lattice spread apart.** They sit on `HexCoordinates`' axial
  lattice, scaled by a pitch of `1 + √3` for unit edges. Hexes never share an edge with each other.
- **A square is a lattice edge** (an adjacent hex pair) and **a triangle is a lattice corner** (a
  mutually adjacent trio). A square or triangle exists only where all its hexes are on the ground.
- **Size: 37 hexes, 90 squares and 54 triangles**, 181 spaces in all.
- **Adjacent** means lattice neighbours, which share a square. **Within N steps** is hex distance
  on the lattice. Each hex has 6 neighbours.
- **Places are hexes only.** Squares and triangles only display fusion and are never places. A meld
  or burgeon belongs to the 2 or 3 mutually adjacent hexes that form it, and is in a trigger's place
  when any of those hexes is.
- **Tiles stand on hexes only.** Any hex without a tile is valid, blighted or not, with no
  adjacency requirement. Squares and triangles never hold a tile.
- **The player places with the realm's carry verb** (`common/carry/`, `adr/0020`). There is no
  rotation, because rules are directionless (`adr/0024`).

## Considered options

- **Plain repeating hexes.** Rejected: fusion would be tinted onto the spaces themselves, where it
  competes with tile and blight colours.
- **Octagons and diamonds (4.8.8).** Rejected: "adjacent" is ambiguous, with 4 neighbours across an
  edge and 4 more across a diamond, and it needs a wholly new grid system.

## Consequences

- Fusion has a physical home, so the main spaces never need a fusion tint. This answers the
  parade-tile half of *Communicating domain influence*.
- The board is busier, and only about 1 space in 5 is a hex.
- The neighbour maths is the hex maths plus an edge and corner addressing scheme, not a second
  grid system.
