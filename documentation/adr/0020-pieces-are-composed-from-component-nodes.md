# Pieces are composed from component nodes

Behaviours of things on the realm board are child component nodes, configured once from authored
resources. A `.tres` is the recipe and a node in the scene is the instance built from it. This
records the shape the realm node composition refactor settled, and amends `adr/0018`.

## Recipe and instance

`PieceDefinition` (a `GameData`; `Furniture`, `Shrine` and `Altar` extend it) is the recipe. It
carries the piece's name and one spec resource per component the piece has: `CarriableSpec`,
`InfluenceProjectionSpec`, `VesselSpec`, `InfluenceReadingSpec`. `BoardPiece.create(definition,
state)` instances `board_piece.tscn`, adds one child per spec present, and configures each child
from its spec. The children are named `Carriable`, `InfluenceProjector`, `Vessel` and
`InfluenceReader` and are looked up by name through `piece.carriable()`, `piece.projector()`,
`piece.vessel()` and `piece.reader()`, each returning the child or null.

A spec configures its node once, at construction. Specs hold only immutable authored values;
per-placement state, such as a vessel's offering, lives on the node. Nothing reads a spec back
through the node afterwards to decide behaviour, so there is one source of truth per component.

## Presence is the capability

`adr/0018` decided behaviour from the slots a piece carries. It is amended: the board now asks
whether the node has the component, where it used to read the slot. A piece with no `Vessel`
child cannot hold an offering, and no code asks what kind of piece it is. Reading authored data
off a definition is still not a type test.

## Components signal, owners write

A component answers questions and emits signals; it does not write to shared state. `Carriable`
answers `hexes_at(target, orientation)` and `verdict_at(target, orientation)` for any pose
without moving, and emits `detached`, `held`, `committed(hexes, orientation, origin)` and `restored`.
The owner answers: `BoardPiece` removes itself from or places itself into `RealmState`'s
occupancy index, and `Wing` lifts or re-attaches itself in `RealmGeometry` and carries its
passengers along. This keeps `Carry` and `Carriable` free of `RealmState`, and keeps placement
surveys callable on a node that is not in the tree.

A wing is composed the same way: the `Wing` node gains a `Carriable` child built from its
`WingShape`. `Carry` only ever talks to a `Carriable`, so the `Carried`, `CarriedPiece` and
`CarriedWing` adapters are deleted, along with `BoardPlacement`, `ZoneSource`, `DomainProjection`,
`OfferingVessel` and `InfluenceReading`.

## `common/carry/` and `adr/0013`

`adr/0013` holds that `common/` is for source used by more than one system and owned by none.
`common/carry/` (`Carry`, `Carriable`, `CarryRule`, `CarryVerdict`, `CarryRequirement`,
`HexCursor`) and `common/hex_coordinates.gd` are used by the realm alone today. They moved ahead
of need, as a deliberate exception, because the parade's tile placement and `terrain/` will
compose them and neither should depend on `realm/`. `common/` has no dependency on `realm/`: the
realm injects the placement context into a `CarryRule`, and `HexCursor` gets its pick mask and
collider hook as exported settings (`pick_mask`, `hex_property`). The rest of the realm's code is split into `realm/board/` and
`realm/influence/`.

## Alternatives considered

- **Plain data objects.** `Carriable` as a `RefCounted` assembled from parts. Fully headless and
  close to the old data-first style, but it keeps things on the board out of the scene, which is
  the root of the drawing problem (`adr/0019`).
- **Node components (chosen).** Each behaviour is a child node on the thing that has it. Costs
  one node per placed piece, and a piece lifted from inventory is constructed on lift.
- **An authored resource slot.** A `carriable` export on the piece, like the old `zone_source`.
  Fine for per-type data, but destination and passengers are runtime state, so a runtime object
  would still be needed underneath.

## Consequences

A new piece kind is a new definition with the specs it needs, not a new class in the board. Any
system can give its own thing a `Carriable` and reuse `Carry`. Moving a piece is a pose change on
the same node, so a fed vessel stays fed and rearranging stays free (`adr/0009`).
