# The realm is composed from nodes that draw themselves

## Intent

`realm/` is one flat directory of 56 scripts, and the things standing on the board are not
things in the scene. A placed piece is a `BoardPlacement` — a `RefCounted` — and one
`FurnitureView` node draws every piece, plus the carried ghost, out of meshes it builds in code.
Carrying is a state machine (`Carry`) that holds one of two adapter subclasses, `CarriedPiece` or
`CarriedWing`, each wrapping its own thing behind the `Carried` interface. `realm.gd:434` casts
`carry.carried as CarriedPiece` to get the piece back out, which is a type test of the kind
`adr/0018` forbids.

The maintainer wants three things:

1. **Order.** Board code in a board directory, influence in an influence directory.
2. **Composition, not specialisation.** Pieces and wings have no reason to need their own
   implementation of "carriable". Being carriable — and projecting influence, holding an offering,
   reading influence — are **components** a thing has, as **child nodes**, so any other system
   can compose them.
3. **Nothing draws outside its own node.** Every visible thing is a scene that draws itself. A
   parent may instance child scenes and tell them their state, but never builds meshes on their
   behalf.

### Why now

M1 is closed and M2 (terrain generation, map
[#181](https://github.com/snackpackgames/cosmicparade/issues/181)) is about to add a `terrain/`
system that reads realm types and draws biome ground and features. Biome ground and features are
exactly the kind of thing rule 3 governs, so the rule and the layout should land before terrain
code is written against the current shape.

## Goals

- `realm/board/` and `realm/influence/` exist and hold everything listed under *Layout* below.
- `common/` holds the shared carry (`Carry`, `Carriable`, `HexCursor`) and `HexCoordinates`, with
  no dependency on `realm/`.
- **`BoardPiece` is a node.** It is constructed from an authored resource and draws itself. Its
  behaviours are child component nodes: `Carriable`, `InfluenceProjector`, `Vessel`,
  `InfluenceReader`, present only when the recipe has them.
- **Wings are composed the same way**: the existing `Wing` node gains a `Carriable` child built
  from its `WingShape`.
- `Carry` only ever talks to a `Carriable`. `Carried`, `CarriedPiece` and `CarriedWing` are gone.
- `FurnitureView`, `RefusalDisplay` and `SpillDisplay` are gone; what they drew is drawn by the
  thing it belongs to.
- The game behaves exactly as it does today.

## Non-goals

- **No behaviour change.** No new rule, criterion, verb or visual. Placeholder art stays
  placeholder; a refusal mark, spill post or ghost tint looks as it does now.
- **No change to the derivations.** `Elevation`, `Meld`, regions and effects keep their rules and
  stay pure functions of zones (`adr/0014`, `adr/0017`). Only where zones *come from* changes.
- **No parade or terrain code.** `common/` is shaped so they can compose it, but nothing outside
  `realm/` uses it yet.

## Anti-goals

- **A derivation that needs a scene tree.** Height, meld and placement surveys must still be
  evaluable for a hypothetical pose without moving, adding or rendering a node. A component
  node's answers (`zone_over(hexes)`, a rule's verdict) must be callable on a node that is not in
  the tree and is not at that pose.
- **Type tests coming back under a new name.** Behaviour is decided by which components a node
  has, never by its class.
- **Two sources of truth per component.** An authored spec configures its node once at
  construction; nothing reads the spec back through the node afterwards to decide behaviour.

## Constraints

- `CLAUDE.md`: every script declares a `class_name`; `.uid` sidecars travel with their files;
  `test/unit/` mirrors source; new `class_name` scripts need `bash scripts/import.sh`; signals up,
  calls down.
- `adr/0013`: `common/` is "cross-cutting source used by more than one system and owned by none".
  Carry is used by one system today. Moving it now is a deliberate exception made ahead of the
  parade's tile placement and `terrain/`; the ADR below records it.
- `adr/0016`: the carry verb, its signals, sticky orientation, the grab-hex pivot, the closed
  criterion vocabulary and the three unpaired feedback signals are unchanged.
- `adr/0018`: the board never asks what is standing on it. Its "read the slot" wording becomes
  "ask whether the node has the component".
- Layer table: furniture bodies stay on `furniture` (2), hexes on `realm_space` (1). Pointer
  picking keeps building its mask per context.

## Approaches

Three ways to make carrying composable were considered.

- **A. Plain data objects.** `Carriable` as a `RefCounted` assembled from parts (shape, rules,
  destination), handed over by whatever is lifted. Closest to today's data-first style and fully
  headless, but it keeps things-on-the-board out of the scene, which is the root of the drawing
  problem.
- **B. Godot node components (chosen).** `Carriable`, and every other piece behaviour, is a child
  node on the thing that has it. Idiomatic Godot composition; anything with the node is carriable.
  Costs: one node per placed piece (today there are none), and pieces lifted from inventory must
  be constructed on lift.
- **C. Authored resource slot.** A `carriable` export on `BoardPiece` and `WingShape`, like
  `zone_source` today. Good for per-type data, but destination and passengers are runtime state,
  so A's runtime object would still be needed underneath.

The maintainer chose **B**, and extended it from carrying to all four piece behaviours. Authored
data stays in resources: a resource is the **recipe**, and `BoardPiece` is the **instance**
constructed from it.

## Design

### Layout

```
common/
  hex_coordinates.gd            (from realm/)
  carry/
    carry.gd                    the verb: lift / aim / rotate / place / cancel
    carriable.gd                the component
    carry_rule.gd               base of anything that can refuse a target
    carry_verdict.gd            (was PlacementVerdict)
    hex_cursor.gd               the one targeted hex; pick mask and collider hook injected
realm/
  realm.gd, realm.tscn          composition root
  altar_reading.gd, swell*.gd, adherent_balance.gd, fruit.gd, …   economy and fixtures' meaning
  debug_readout.gd, meld_readout.gd, requirement_list.gd           UI that stays with realm
  board/
    realm_board.gd/.tscn, hex_space.gd/.tscn, board_material.gd, *.gdshader, hex_seam.gdshaderinc
    hex_prism_bake.gd, hex_prism_bake_runner.gd
    realm_geometry.gd, realm_state.gd, footprint.gd
    wing.gd/.tscn, placed_wing.gd, wing_shape.gd
    board_piece.gd/.tscn        the node
    piece_definition.gd         the recipe (was the BoardPiece resource); furniture/shrine/altar extend it
    placement_*.gd, *_criterion.gd
    siting_rule.gd, wing_attach_rule.gd
  influence/
    domain.gd, influence_zone.gd, elevation.gd, meld*.gd, effect_match.gd
    influence_effect*.gd
    influence_projector.gd, vessel.gd, influence_reader.gd   (component nodes)
    *_spec.gd                                                (their recipes)
```

`test/unit/` mirrors this: `test/unit/common/carry/`, `test/unit/realm/board/`,
`test/unit/realm/influence/`. Authored instances stay at `data/realm/<type>/`, re-pointed to the
renamed scripts.

### The recipe and the instance

`PieceDefinition extends GameData` replaces today's `BoardPiece` resource. `Furniture`, `Shrine`
and `Altar` extend it. It carries the piece's name and one **spec resource per component it has**:

| Spec (resource) | Node it configures | Replaces |
|---|---|---|
| `CarriableSpec`: footprint shape, anchor, orientation count, criteria | `Carriable` | `shape`, `anchor`, `criteria` on `BoardPiece` |
| `InfluenceProjectionSpec`: domain *or* "from vessel", reach | `InfluenceProjector` | `DomainProjection`, the projecting half of `OfferingVessel` |
| `VesselSpec` | `Vessel` (holds the offering at runtime) | the holding half of `OfferingVessel` |
| `InfluenceReadingSpec` | `InfluenceReader` | `InfluenceReading` |

`BoardPiece.create(definition) -> BoardPiece` instances `board_piece.tscn`, adds one child per spec
present, configures each child from its spec, and gives the piece its placeholder art. A spec that
is absent means the component is absent, the same "presence is the capability" rule `adr/0018`
uses today. Specs hold only immutable authored values; per-placement state (a vessel's offering)
lives on the node, so the `for_placement()` copy-on-mutate mechanism goes away.

`BoardPiece` replaces `BoardPlacement`. It holds `definition`, `orientation` and `hexes`. Moving
it is a pose change on the same node, so per-placement state travels by identity, as `relocated()`
guaranteed (`adr/0009`).

`ZoneSource`'s capability questions (`can_hold_offering`, `holds_offering`, …) become component
lookups on the node: `piece.vessel()` returns the `Vessel` child or null.

### Carrying

`Carriable` (node) holds a shape (offsets plus an orientation count) and a list of `CarryRule`s.
It answers, for any pose, without moving: `hexes_at(target, orientation)` and
`verdict_at(target, orientation)`. Both pieces and wings use the same grab-hex pivot maths, which
today exists twice (`Footprint.occupied`, `CarriedWing._anchor_at`).

The **rules** are where pieces and wings differ:

- A piece's siting is a `SitingRule` ("on the board and unoccupied"), followed by its criteria.
- A wing's siting is a `WingAttachRule` (`RealmGeometry.can_attach`).

Criteria keep `PlacementContext`; the context a criterion reads is built by the realm, injected
into the rule when the `Carriable` is configured, so `common/` never sees `RealmState`.

**Writing** is not the component's job. Following signal-up, call-down, `Carry` calls
`carriable.lift()`, `commit(target, orientation)` and `restore()`, and `Carriable` **emits**
`detached`, `committed(hexes, orientation)` and `restored`. Its owner answers:

- `BoardPiece` removes itself from, or places itself into, `RealmState`'s occupancy index.
- `Wing` lifts or re-attaches itself in `RealmGeometry` and carries its passengers along, exactly
  as `CarriedWing` does today.

A piece lifted from inventory is a `BoardPiece` constructed on lift with no hexes, which keeps
"unplaced is derived from having no hexes" (#127). **The carried node is the ghost**: it draws
itself in a held state, tinted allowed or refused by the last verdict, and has no collision while
held.

A wing bought by a Swell is the same case: its `Wing` node is constructed on lift, with no hexes
on the board, rather than existing only once attached. *(Builder's-eye call.)*

Placed `BoardPiece` nodes are children of one `Pieces` node under `Realm`, beside `RealmBoard`.
`RealmState` indexes them, and does not parent them, so a piece can be judged and indexed without
being in the tree. *(Builder's-eye call.)*

`Carry` emits `lifted(carriable)`. The realm reads requirements from
`carriable.describe_requirements()` and the candidate zone from the owner's `InfluenceProjector`
if it has one, with no cast.

### Each thing draws itself

| Today | Becomes |
|---|---|
| `FurnitureView` draws every piece and the ghost | each `BoardPiece` draws its own placeholder prisms and its own body on `furniture`; the ghost is the held piece |
| `RefusalDisplay` lays slabs over other nodes' hexes | `hex_space.tscn` gains a `RefusalMark` child; the realm tells the failing hexes to show it |
| `SpillDisplay` draws posts past the rim | the `InfluenceProjector` draws its own zone's off-board coordinates while its piece is held |

The rule is recorded as an ADR so terrain inherits it: biome ground is drawn by the hex, and a
terrain feature is a scene that draws itself.

### Decision records

- **New ADR: each visible thing is a scene that draws itself.**
- **New ADR: pieces and wings are composed from component nodes built from authored specs.**
  Amends `adr/0018`'s wording (component lookup replaces slot read), records the `common/`
  exception to `adr/0013`, and records `PieceDefinition` → `BoardPiece` (recipe → instance).
- `CLAUDE.md → Conventions`: the data-in-`.tres` convention gains the recipe/instance clause, and
  the `GameData` and test-mirror notes pick up the new directories.

## Effect on open work

Map [#181](https://github.com/snackpackgames/cosmicparade/issues/181)'s tickets name
`realm/meld_region.gd`, `realm/hex_space.gd` and similar paths. Those move to `realm/influence/`
and `realm/board/`. The decisions do not change. The map's notes need their paths updated when
this merges.

## Left to the builder

- Phasing. A sensible order: (1) pure file moves with no code change; (2) the drawing refactor
  for refusal and spill; (3) the recipe/instance split and component nodes; (4) `Carriable` and
  `Carry` into `common/`, deleting the adapters and `FurnitureView`; (5) the ADRs and `CLAUDE.md`.
  Each phase keeps the suite green.
- How a `PlacementContext` reaches a criterion inside a `CarryRule` (an injected callable or a
  context-provider object), provided `common/` gains no realm dependency.
- Whether `HexCursor`'s collider hook is a method name or a callable.
- Test helpers for constructing pieces headless.
