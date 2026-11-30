# Wings become scenes, and the board becomes a tree

## Intent

`RealmBoard` holds its hex spaces as one flat pile. At the opening radius that is 37 anonymous
children; at the concentric ceiling it is 91, and every wing after that adds six or seven more to
the same heap. Nothing in the scene tree says which hexes arrived together, and there is nowhere
to put behaviour that belongs to a wing rather than to a hex or to the whole board.

The maintainer wants each wing to arrive as **its own instantiated node holding its own hex
spaces**, for two reasons given in those words: a place to hang specialised behaviour, and
cleaner project organisation.

### Why this does not contradict `adr/0015`

That ADR says, in bold:

> **A wing is just more board.** Wings sit on the same flat-top axial lattice as the core and no
> rule knows a hex is on a wing — influence crosses the seam, elevation reads across it,
> footprints may span it. There is no second coordinate space, no seam flag, and no sub-board.

Every clause of that is about **coordinates and rules**. It is satisfied so long as no rule asks
which wing a hex belongs to, and the board still answers `hex_space(hex)` by coordinate alone.
The ADR is not about the scene tree, and the data model already treats wings as units:
`RealmGeometry.wings` is an `Array[PlacedWing]`, each carrying `shape`, `steps` and `anchor`, and
`wing_index_at(hex)` already exists.

What would violate it is a rule — placement, influence, elevation, picking — branching on wing
membership. That is an anti-goal below, not a consequence of this change.

## Goals

1. **A wing is a node.** `realm/wing.tscn`, instantiated once per placed wing, holding that
   wing's hex spaces, with `wing.gd` as the place wing-specific behaviour goes.
2. **The board's tree is readable.** `Core` plus one `Wing` per wing, rather than 91 anonymous
   `HexSpace` children.
3. **A wing is a transform.** The wing node sits at its anchor and its spaces sit at offsets from
   it, so a wing can be moved, tweened or offset as one node.
4. **Nothing a player sees changes.** Every hex space ends at the same world position it has
   today.
5. **No rule learns about wings.** `hex_space(hex)`, `HexCursor`, placement, influence and
   elevation all behave exactly as they do now.

## Non-goals

- **Animating a wing.** Goal 3 makes it possible; no animation is built here.
- **Animating a relocation.** The node now survives a move (below), so a tween becomes possible.
  None is built here.
- **Per-wing gameplay state.** The node is a place for it later. Nothing consults a wing now.
- **Authoring the four figures as scenes.** `data/realm/wing_shape/*.tres` already carry the
  offsets and `distinct_orientations`. Four wing scenes would be a second source of truth for the
  same shapes; one scene filled at runtime from its `WingShape` is the whole design.

## Anti-goals

Things that would make this a failure even if it worked:

- **A wing-local coordinate reaching the rules.** `HexCursor.hex_under_pointer` reads `collider.hex`
  off whatever body the ray struck (`hex_cursor.gd:60`). If a space under a wing carried a
  wing-local offset there, the pointer would report the wrong hex — and *that* would be the
  second coordinate space `adr/0015` forbids.
- **Any hex moving.** A core space must end where it is today, to the float.
- **The board's lookup learning about groups.** `_spaces` stays keyed by board coordinate and
  `hex_space(hex)` stays a dictionary read, whatever node happens to parent the space.

## Constraints

- Godot 4.7.2-stable, GDScript, GUT, `gdlint` at `max-line-length: 100`.
- `HexCoordinates.CIRCUMRADIUS` is the single source of truth for hex size.
- `adr/0014`: a hex's height is derived from influence; nothing authored encodes one.
- `.uid` sidecars are committed; `.tscn` pairs with its `.gd` in the same directory.
- Both board shaders derive their UVs from **world** position, so the ground runs across the
  whole board rather than restarting per hex (#163). This survives re-parenting untouched, since
  `MODEL_MATRIX` accounts for the whole chain — but it is the reason goal 4 matters: a space that
  ended up at a different world position would sample different ground.

## Approaches

Two were considered; the maintainer chose the second.

### Considered: the wing as a label

The wing node stays at the origin and its spaces keep absolute positions, exactly as they are
today. The node groups and names, and nothing else.

Cheaper: `HexSpace` keeps owning its position outright, and nothing about positioning changes.
Its cost is that "move the wing" is not a transform — animating or sliding one means walking its
spaces.

### Chosen: the wing as a transform

The wing node sits at `HexCoordinates.center_of(anchor)` and each of its spaces sits at the
offset from that anchor. Moving the wing moves its hexes.

Its cost, stated plainly because it is the reason the other option was recommended: a hex space's
**identity** must remain the board coordinate while its **position** becomes relative to its
parent. Those two facts, which are one fact today, come apart.

The maintainer chose this knowing that, on the grounds that a wing node exists precisely to have
behaviour applied to it, and a node you cannot move is a weak place to start.

## The design

### Where a hex space sits

`HexSpace.configure` currently does both jobs at once:

```gdscript
func configure(space_hex: Vector2i, lid: Material, riser: Material) -> void:
    hex = space_hex
    var centre := HexCoordinates.center_of(space_hex)
    position.x = centre.x
    position.z = centre.z
```

It gains a fourth argument — the hex its position is measured from:

```gdscript
func configure(space_hex: Vector2i, lid: Material, riser: Material, frame: Vector2i) -> void
```

`hex` is still the board coordinate, always. `position.x` and `position.z` become
`center_of(space_hex) - center_of(frame)`. The core passes `Vector2i.ZERO`, which is the identity
and leaves core spaces exactly where they are. A wing passes its own `anchor`.

This keeps positioning inside `HexSpace`, where it is today — the parent supplies the frame
rather than the position. The alternative, having the parent assign `position` after configuring,
splits the job across two objects for no gain.

**The split this creates, named so it is deliberate:** `position.y` is still set by `set_depth`
from the hex's own depth, and is absolute, because a hex's height follows the influence on it and
not its wing. So x and z are measured from the frame and y is not. Both `configure` and
`set_depth` must say so in their doc comments.

### What the board builds

`RealmBoard` gains two children of its own and parents spaces into them:

```
RealmBoard
├ Core                              Node3D, at the origin
│ ├ HexSpace   hex=(0,0)    pos (0.0, 0, 0.00)
│ └ … one per core hex
├ Wing                              wing.tscn, at center_of(anchor)
│ ├ HexSpace   hex=(5,-1)   pos (0.0, 0, 0.00)    relative to the anchor
│ └ … one per wing hex
└ Wing                              one per placed wing, in geometry order
```

`Core` is a plain `Node3D` and not a `Wing`: the core is generated from a radius and grows by
rings, a wing is an authored figure placed at an anchor, and one type for both would lie about
the model.

`_spaces` stays a `Dictionary[Vector2i, HexSpace]` keyed by board coordinate. `hex_space(hex)` is
unchanged. Nothing outside `RealmBoard` can tell which node parents a space.

### How the board learns the grouping

`set_hexes(hexes: Array[Vector2i])` cannot express grouping. The board takes a **layout** — two
lists — rather than the geometry object:

```gdscript
func set_layout(core: Array[Vector2i], wings: Array[PlacedWing]) -> void
```

Taking `RealmGeometry` was the first instinct and is wrong, for a reason worth recording.
`RealmGeometry` can only express *a disc plus legally-attached wings*, while the board today
accepts any hex set — and every existing board test depends on that. `test_realm_board.gd`'s
`HEXES` is `[(0,0), (1,0), (0,1)]`, which is no disc of any radius, and its `GROWN` adds `(5,0)`,
which shares no edge with them and so `_is_attachable` would refuse it. A geometry-only entry
point would force every board test onto radius-3-or-larger geometries with legal `attach` calls,
coupling tests of the *view* to the rules of wing attachment.

Two lists keep the board a view of whatever it is handed. It also answers the preview, which has
no geometry to offer: `_refresh_preview` switches off by passing nothing, and `set_layout([], [])`
says that where no `RealmGeometry` can — `core_radius = 0` still yields the origin hex.

`realm.gd` builds the two lists from the geometry it already holds:
`HexCoordinates.disc(Vector2i.ZERO, state.geometry.core_radius)` and `state.geometry.wings`.

**`build` collapses into `set_layout`.** It survives today only as the first call
(`realm.gd:79`); two geometry-taking entry points differing solely in whether they free is a
smell, and reconciliation already handles an empty board as its starting case.

### Matching a wing to its node

Wings are keyed by **`PlacedWing` object identity**, never by index.

`RealmGeometry.lift_wing` is `wings.remove_at(index)` (`realm_geometry.gd:99`), so lifting any
wing but the last shifts every later wing's index down. Index matching would then hand wing B's
hexes to the node sitting at wing A's anchor, and free the node whose children `_spaces` still
holds — `hex_space(hex)` returning a freed object, which is a crash rather than a cosmetic
regression. Object identity is stable across `remove_at`, and `CarriedWing` already holds the
same `PlacedWing` instances.

The board therefore keeps `Dictionary[PlacedWing, Wing]` alongside `_spaces`. A mid-list lift
then disturbs exactly one wing, which is what test 4 below promises.

Reconciliation keeps the property #59 bought: work proportional to the change. A space whose hex
is still present stays the same node; spaces that arrived are added to their group; spaces that
went away are freed.

### A wing survives its own relocation

Keying by object identity is necessary but not sufficient, because today a relocation destroys
the object. `CarriedWing.detach` calls `lift_wing`, which does `wings.remove_at(index)`, and
`commit` calls `attach`, which constructs a **new** `PlacedWing` (`realm_geometry.gd:70, 99`).
The same is true of `restore` on a cancel. So across a move there is nothing for a node to be
keyed to, and the transform this design is built on would buy nothing for the one case it is for.

The geometry gains a **carried slot** rather than a flag on the wing:

```gdscript
var carried: PlacedWing      # null unless a wing is in hand
func reattach(steps: int, anchor: Vector2i) -> Array[Vector2i]
```

- `lift_wing(index)` moves the wing into `carried` instead of dropping it.
- `reattach(steps, anchor)` re-anchors **that same object** and appends it; `CarriedWing.commit`
  and `restore` call it in place of `attach`.

A slot is chosen over a `carried` flag on `PlacedWing` because only one wing is ever in hand, and
a flag would have to be respected by `hexes()`, `_recache()`, `has_hex` and `wing_index_at`. With
a slot, a carried wing is simply absent from `wings`, so every one of those is untouched and a
carried wing's hexes stop being drawn exactly as they do today.

`set_layout` takes it as a third argument:

```gdscript
func set_layout(core: Array[Vector2i], wings: Array[PlacedWing], carried: PlacedWing) -> void
```

The board keeps the carried wing's `Wing` node parked — holding no spaces, since its hexes are
off the board for the duration — and refills it at the new anchor on commit. **A carried wing
looks exactly as it does today:** its hexes vanish from the board while it is in hand. What
changes is only that the node is the same node afterwards.

### `wing.gd`

```gdscript
class_name Wing
extends Node3D

func configure(placed: PlacedWing) -> void
func hexes() -> Array[Vector2i]
```

It positions itself at its anchor, names itself from `placed.shape.shape_name` so the tree reads
`Wing "triangle"` rather than `Wing2`, and holds its spaces. It has no behaviour beyond that
yet — being the place behaviour can go is the point.

### Files

| File | Change |
|---|---|
| `realm/wing.tscn` | **New.** Root `Wing` (`Node3D` + `wing.gd`), no authored children. |
| `realm/wing.gd` | **New.** `class_name Wing`. |
| `realm/realm_board.gd` | `set_hexes` and `build` → `set_layout`; builds `Core`; instantiates a `Wing` per placed wing; parents spaces into groups; gains `space_count()`. |
| `realm/hex_space.gd` | `configure` takes a frame; `position.x/z` measured from it. |
| `realm/realm.gd` | Five call sites (`79, 178, 190, 211, 335`) pass a core list, a wing list and the carried wing. |
| `realm/realm_geometry.gd` | Gains `carried` and `reattach`; `lift_wing` parks rather than drops. |
| `realm/carried_wing.gd` | `commit` and `restore` call `reattach` instead of `attach`. |
| `test/unit/realm/test_realm_geometry.gd` | The carried slot and `reattach`. |
| `test/unit/realm/test_carried_wing.gd` | A relocation keeps the same `PlacedWing`. |
| `test/unit/realm/test_realm.gd` | Three `get_child_count()` assertions (61, 98, 91) count the board's direct children and become `space_count()`. |
| `test/unit/realm/test_wing.gd` | **New.** |
| `test/unit/realm/test_realm_board.gd` | Grouping, reconciliation, and that lookup is unchanged. |
| `test/unit/realm/test_hex_space.gd` | The frame, and that `Vector2i.ZERO` is the identity. |
| `test/unit/realm/test_hex_cursor.gd` | Builds a board; follows the interface change. |

## What the tests have to pin

Five, in rough order of what would hurt most:

1. **Every hex ends where it is today.** The change is meant to be invisible. A test should build
   a board with a wing and assert each space's **`global_position`** equals
   `HexCoordinates.center_of(hex)` in x and z, whatever parents it. This is the one that catches a
   frame applied twice, or not at all.
2. **A space under a wing reports its board coordinate.** The anti-goal. Assert `space.hex` is the
   board hex and that `HexCursor` answers with it, not with a wing-local offset.
3. **The board's lookup does not know about groups.** `hex_space(hex)` answers for a core hex and
   a wing hex identically, and `_spaces` is keyed by board coordinate.
4. **Reconciliation still costs the change, not the board.** A wing arriving leaves core spaces
   as the same node instances; a wing leaving frees exactly its own.
5. **The frame's identity element.** `configure(hex, lid, riser, Vector2i.ZERO)` positions a space
   exactly where today's `configure(hex, lid, riser)` does.

6. **A relocated wing is the same node.** Lift a wing, commit it elsewhere, and assert the board
   holds the identical `Wing` instance at the new anchor — and that its spaces report their new
   board coordinates. This is the test that proves the chosen approach delivers what it was
   chosen for; without it the design is the cheaper option wearing a transform.

**Why `space_count()` rather than `get_child_count()`:** seven assertions across two files count
the board's direct children to prove a Swell or a wing lift moved hexes on the board and not only
in the geometry (`test_realm_board.gd:87, 94, 102, 128`, `test_realm.gd:171, 252, 274`). Under
grouping those all become 1-plus-N and stop testing what they were written to test. `space_count()`
is `_spaces.size()` and keeps them honest.

## Left to the builder

- Whether `Core` is authored in `realm_board.tscn` or created in code. Authored is more honest —
  it is structure, not generated state — and `realm_board.tscn` now exists to hold it.
- Whether `wing.gd` exposes `hexes()` at all before anything calls it. YAGNI says no; the
  Interfaces block above names it because a test will want it.
- Node naming. `Wing "triangle"` reads better than `Wing2` in the remote tree, and
  `shape.shape_name` already carries the word.

## Spec

Issue: this change needs its own issue. `adr/0015` is the decision it argues from, and
`documentation/plans/2026-11-29-authored-hex-prism-design.md` is the prior art for how a hex
space is built and positioned.
