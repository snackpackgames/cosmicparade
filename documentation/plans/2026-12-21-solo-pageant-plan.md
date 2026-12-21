# Solo Pageant Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** From the realm, the player sails to one blighted parade ground, plays a solo pageant of tile placement against a spreading blight, rolls for adherents and materials, and sails home to a realm that has aged by one parade.

**Architecture:**
- **Rules are plain objects, with no nodes.** `parade/` holds the ground (`ParadeBoard`), the rule evaluator (`RuleCascade`) and the round machine (`Pageant`). `scoring/` holds structures, demands, objectives and the reward roll. Everything runs and is tested without a scene.
- **The rules resolve fully, then the scene replays them.** Every `Pageant` action returns an ordered `Array[PageantEvent]`. The scene plays that log one beat at a time and then syncs to the board.
- **A `Game` root owns the trip.** It keeps the realm in memory, out of the tree, while the parade scene runs.

**Tech Stack:** Godot 4.7.2, GDScript, GUT 9.7.1.

**Spec:** the resolution comments on [Map: the solo pageant](https://github.com/snackpackgames/cosmicparade/issues/345). **Where two disagree, the later one wins: #360 amends #348 and #349.**

| Issue | Settles |
|---|---|
| [#346](https://github.com/snackpackgames/cosmicparade/issues/346) | the ground's geometry |
| [#347](https://github.com/snackpackgames/cosmicparade/issues/347) | end conditions, objectives, dice count |
| [#348](https://github.com/snackpackgames/cosmicparade/issues/348) | the round |
| [#349](https://github.com/snackpackgames/cosmicparade/issues/349) and [#360](https://github.com/snackpackgames/cosmicparade/issues/360) | rule evaluation |
| [#350](https://github.com/snackpackgames/cosmicparade/issues/350) | the round trip |
| [#351](https://github.com/snackpackgames/cosmicparade/issues/351) | the blight |
| [#352](https://github.com/snackpackgames/cosmicparade/issues/352) | placement |
| [#353](https://github.com/snackpackgames/cosmicparade/issues/353) | demands and score |
| [#354](https://github.com/snackpackgames/cosmicparade/issues/354) | the reward roll |
| [#357](https://github.com/snackpackgames/cosmicparade/issues/357) | camera and HUD; prototype on branch `research/357-pageant-hud-prototype` |
| [#358](https://github.com/snackpackgames/cosmicparade/issues/358) | no difficulty choice |
| [#359](https://github.com/snackpackgames/cosmicparade/issues/359) | the "While you were away" card |

The prototypes are throwaway. Read them for layout, and copy no code from them: their rules are simplified and wrong in places.

## Global Constraints

- **Vocabulary:** tile, bag, blight, meld, burgeon, demand, objective, adherents. Never "deck" or "card" for tiles (`adr/0026`). Solo has no opponent.
- **Hex order** is ascending `x` (q), then ascending `y` (r). Wherever a list of hexes or tiles is walked, it is walked in hex order.
- **Places are measured on hexes only.** Squares and triangles are never places. "Adjacent" is distance 1; "within N" is distance 1 to N.
- **A tile never counts, targets or triggers itself**, except through the place *this tile*.
- **Solo:** `OWN` and `ANY` match every tile, and `RIVAL` matches none. Kinship compares clay domains (`Tile.domains()`), never projected ones.
- **A tile flips at most once per cascade**, and always returns to the bag at the end of the cascade in which it makes its second flip.
- **Nothing in a pageant changes the `Bag`, the `BagSnapshot` or the `Cabinet`.**
- **All randomness** comes from the one `RandomNumberGenerator` given to `Pageant`. Never call `randi()`, `randf()`, `shuffle()` or `pick_random()` in `parade/` or `scoring/`.
- **Placeholder numbers** live in `.tres` data: radius 3, spread 2, round limit 10, cleanse target 75%, tier scores 0/15/30.
- **Directories:** `parade/` and `scoring/` are system directories named for their `area:` labels. Data goes in `data/<system>/<type>/`, and tests in `test/unit/<path>/`.
- **`adr/0019`:** a node draws only itself. A parent instances child scenes and sets their state.
- **Project conventions:**
  - Every new script declares a `class_name`. Run `bash scripts/import.sh` after adding one.
  - Hand-written `.tscn` and `.tres` files get uids from `bash scripts/assign-uids.sh`. Commit all `.uid` sidecars.
  - `bash scripts/lint.sh` must pass (line length 100). Use full `snake_case` names.
  - Every task ends with its scoped tests, then `bash scripts/test.sh` and `bash scripts/lint.sh`, all green before its commit.

## Review Focus

1. **A click that skips a cascade must not also place or lift.** While a log is playing, the click only finishes it. Pinned in Task 7.3.
2. **The bag runs empty.** The round still opens, nothing is drawn, only Pass and Withdraw work, and the blight still steps. Pinned in Task 6.1.
3. **The realm leaves and re-enters the tree.** Its camera is current again, its input works, and its stocks and pieces are untouched. Pinned in Task 12.1.
4. **Set sail or Sail home pressed twice.** The second press does nothing: one parade scene, one parade tick, rewards paid once. Pinned in Task 12.2.
5. **A flip chain that would loop** (two tiles that flip each other) ends, with each tile flipped once. Pinned in Task 3.2.

## Phases and dependencies

| Phase | Delivers | Blocked by |
|---|---|---|
| 1 | Blessing and *the blight reaches* in the tile vocabulary | none |
| 2 | The ground: lattice, board state, blight spread | none |
| 3 | The rule cascade | 1, 2 |
| 4 | Structures, demands and objectives | 3 |
| 5 | Reward tiers and the roll | none |
| 6 | The pageant's rounds, end and result | 4, 5 |
| 7 | The parade scene: ground, camera, carry, playback | 6 |
| 8 | The sidebar | 7 |
| 9 | The results panel | 8 |
| 10 | The parade report and the "While you were away" card | 5 |
| 11 | Setting sail from the realm | 10 |
| 12 | The Game root and the round trip | 9, 11 |
| 13 | ADRs and README | none |

Phase 11 waits on phase 10 because both edit `realm/realm.gd` and `realm/realm.tscn`.

---

## Phase 1: the tile vocabulary

### Task 1.1: Blessing replaces stay

**Files:**
- Delete: `tiles/rules/actions/stay_action.gd` and its `.uid`
- Create: `tiles/rules/actions/bless_action.gd`
- Modify: `data/tiles/lustre/{deep_roots,kindling,still_stone}.tres`, `tiles/view/tile_glyphs.gd`
- Test: `test/unit/tiles/rules/test_tile_effect.gd`, `test/unit/tiles/view/test_tile_glyphs.gd`, `test/unit/tiles/test_placeholder_roster.gd`

**Interfaces:**
- Produces: `class_name BlessAction extends TileEffect`, with `glyph_name() == &"bless"` and `lustre_only() == true`. `StayAction` and the `&"stay"` glyph no longer exist.

- [ ] **Step 1: Change the tests.** In all three files, replace `StayAction` with `BlessAction`, `&"stay"` with `&"bless"`, and the text `"Stay on the board instead of returning."` with `"Leave a blessing here when this tile returns."`.
- [ ] **Step 2: Run `bash scripts/test.sh tiles`.** Expect a parse error: `BlessAction` is unknown.
- [ ] **Step 3: Implement.** Model `bless_action.gd` on the deleted file. Point the three lustres' script reference at it; their names, tiers and spirits don't change. Replace the `&"stay"` rows in `TileGlyphs` with:

```gdscript
	&"bless":
	[
		"...##...",
		"...##...",
		".######.",
		".######.",
		"...##...",
		"...##...",
		"#......#",
		".######."
	],
```

- [ ] **Step 4: Run `bash scripts/import.sh`, then `bash scripts/test.sh tiles`.** Expect a pass. `grep -rn "stay_action\|StayAction" --include=*.gd --include=*.tres .` prints nothing.
- [ ] **Step 5: Commit.** `feat: the stay lustres leave a blessing instead`

### Task 1.2: The *blight reaches* trigger

**Files:**
- Create: `tiles/rules/events/blight_trigger.gd`
- Modify: `tiles/view/tile_glyphs.gd`
- Test: `test/unit/tiles/rules/test_tile_trigger.gd`, `test/unit/tiles/view/test_tile_glyphs.gd`

**Interfaces:**
- Produces: `class_name BlightTrigger extends TileTrigger`, with `glyph_name() == &"blight"`. `whose` is ignored.

- [ ] **Step 1: Write the failing tests.** Add `&"blight"` to the glyph names. In `test_tile_trigger.gd`, build a `BlightTrigger` for each place and assert `describe()`:
  - adjacent: `"Flips when the blight reaches an adjacent space."`
  - within 2: `"Flips when the blight reaches a space within 2 steps."`
  - anywhere: `"Flips when the blight reaches a space anywhere."`
  - this tile: `assert_false(trigger.is_valid())`
- [ ] **Step 2: Run `bash scripts/test.sh tiles`.** Expect `BlightTrigger` to be unknown.
- [ ] **Step 3: Implement** with `TilePhrase.reach(where)` for the last two. No placeholder tile uses the trigger, so don't add it to the list in `test_the_set_covers_every_vocabulary_entry`. The glyph:

```gdscript
	&"blight":
	[
		"#..##..#",
		".#.##.#.",
		"..####..",
		"###..###",
		"###..###",
		"..####..",
		".#.##.#.",
		"#..##..#"
	],
```

- [ ] **Step 4: Run the tests.** Expect a pass.
- [ ] **Step 5: Commit.** `feat: tiles can react to the blight reaching a space`

---

## Phase 2: the ground

### Task 2.1: The lattice and its shapes

**Files:**
- Create: `parade/parade_lattice.gd`, `parade/parade_shape.gd`
- Modify: `CLAUDE.md` (*Architecture*: one line each for `parade/` and `scoring/`, saying that both read tile and realm types, realm never reads `parade/`, and it reads `scoring/` only from the scene layer)
- Test: `test/unit/parade/test_parade_lattice.gd`

**Interfaces:**
- Produces:
  - `ParadeShape extends RefCounted`: `var hexes: Array[Vector2i]` (2 or 3, in hex order); `func is_triangle() -> bool`.
  - `ParadeLattice extends RefCounted`, all static:
    - `const SPREAD := 1.5773502691896257`, which is (1 + √3) / √3: how far the realm's lattice is pulled apart to fit the squares
    - `in_order(hexes: Array[Vector2i]) -> Array[Vector2i]`
    - `hexes(radius: int) -> Array[Vector2i]`, in hex order
    - `shapes(hexes: Array[Vector2i]) -> Array[ParadeShape]`, squares first, each kind ordered by its hexes
    - `center_of(hex: Vector2i) -> Vector3`, which is `HexCoordinates.center_of(hex) * SPREAD`
    - `corners_of(shape: ParadeShape) -> PackedVector3Array`, in angular order round the shape's centre

- [ ] **Step 1: Write the failing tests.**
  - `test_radius_three_is_181_spaces`: 37 hexes; 144 shapes, of which 54 satisfy `is_triangle()`.
  - `test_every_pair_in_a_shape_is_adjacent`: for every shape, every pair of its hexes has `HexCoordinates.distance == 1`.
  - `test_hexes_are_in_order`: `hexes(1)` equals `[(-1,0), (-1,1), (0,-1), (0,0), (0,1), (1,-1), (1,0)]`.
  - `test_small_shapes_have_unit_edges`: for one square and one triangle, `corners_of` returns 4 and 3 points, and each consecutive distance (closing the loop) is within 0.001 of 1.0.
- [ ] **Step 2: Run `bash scripts/test.sh parade`.** Expect unknown classes.
- [ ] **Step 3: Implement.** For `corners_of`, take each hex's corners (`center_of(hex)` plus `HexCoordinates.corner_offsets()`) nearest the average of the shape's hex centres: two per hex for a square, one per hex for a triangle.
- [ ] **Step 4: Run the tests.** Expect a pass.
- [ ] **Step 5: Commit.** `feat: the parade ground's lattice of hexes, squares and triangles`

### Task 2.2: The board's state

**Files:**
- Create: `parade/parade_board.gd`, `parade/placed_tile.gd`
- Create: `test/unit/parade/parade_test_tiles.gd` (a helper, not a test)
- Test: `test/unit/parade/test_parade_board.gd`

**Interfaces:**
- Consumes: `ParadeLattice`, `ParadeShape`.
- Produces:
  - `PlacedTile extends RefCounted`: `tile: Tile`, `hex: Vector2i`, `front_up := true`, `flips := 0`, `boosted := false`, `projection_steps := -1` (-1 projects nothing); `static func create(tile: Tile, hex: Vector2i) -> PlacedTile`; `func is_leaving() -> bool` (`flips >= 2`).
  - `ParadeBoard extends RefCounted`:
    - `_init(radius: int, starting_blight: Array[Vector2i])`; `hexes: Array[Vector2i]`; `shapes: Array[ParadeShape]`
    - `has_hex(hex) -> bool`, `tile_at(hex) -> PlacedTile` (or null), `tiles() -> Array[PlacedTile]` in hex order, `put(placed: PlacedTile) -> void`, `remove(placed: PlacedTile) -> void`
    - `domains_on(hex) -> Array[int]`, ascending: the tile's clay domains, every projection reaching the hex, every manifested zone
    - `add_zone(center: Vector2i, steps: int, domain: int) -> void`, lasting
    - `is_blighted(hex) -> bool`, `blight(hex) -> void`, `cleanse_held() -> Array[Vector2i]` (clears blight from every hex with a domain and returns those hexes)
    - `clean_percent() -> float`, 0 to 100
    - `distinct_domains(shape) -> int`, 0 when any of its hexes has no domain; `is_meld(shape) -> bool` (2 or more); `burgeon_domains(shape) -> Array[int]`
    - `has_blessing(hex) -> bool`, `leave_blessing(hex) -> void`, `use_blessing(hex) -> bool` (true, and clears it, when there was one)
    - `domain_shares() -> Dictionary[int, float]`: each domain present, against the fraction of all hexes carrying it
  - `ParadeTestTiles`, static helpers for every later phase:
    - `inert_effect()`: a `FlipAction` on adjacent `RIVAL` tiles; `inert_trigger()`: a `PlacedTrigger` on adjacent `RIVAL` tiles. Neither can act in solo.
    - `place(reach, steps := 1) -> TileWhere`, `whose(owner := ANY, kinship := ANY) -> TileWhose`
    - `tile(domains: Array, parts := {}) -> Tile`, where `parts` may hold `front`, `front_trigger`, `back`, `back_trigger`, `lustre`, and anything missing is inert

- [ ] **Step 1: Write the failing tests.** Use domains `Domain.Kind.FOREST` (0) and `Domain.Kind.FLAME` (4).
  - `test_a_tile_carries_its_clay_domains_on_either_face`: `domains_on` is `[0]` with `front_up` true, and again false.
  - `test_a_projection_reaches_its_steps`: a forest tile at the origin with `projection_steps = 1` gives `[0]` at `(1,0)` and `[]` at `(2,0)`.
  - `test_a_zone_outlives_its_tile`: `add_zone((0,0), 1, 4)` with no tile gives `[4]` at `(0,1)`.
  - `test_two_domains_meld_and_one_shared_domain_burgeons`: forest at the origin, flame at `(1,0)`: their square is a meld with 2 distinct domains and no burgeon. Swap the flame tile for `[0, 4]`: it is a meld, and `burgeon_domains` is `[0]`.
  - `test_an_empty_hex_never_fuses`: one tile alone gives `distinct_domains == 0` for all its squares.
  - `test_a_domain_cleanses_its_hex`: with `(1,0)` blighted, a forest tile put there makes `cleanse_held()` return `[(1,0)]`, and `is_blighted` is then false.
  - `test_clean_percent`: radius 3 with its outer ring blighted is within 0.1 of 51.35.
  - `test_a_blessing_is_used_once`: `use_blessing` is true, then false.
  - `test_domain_shares`: one forest tile with `projection_steps = 1` on radius 3 gives `{0: 7/37}` within 0.001.
- [ ] **Step 2: Run `bash scripts/test.sh parade`.** Expect unknown classes.
- [ ] **Step 3: Implement.** Derive domains on every call, as `RealmState.zones()` does, and store only tiles, zones, blight and blessings.
- [ ] **Step 4: Run the tests.** Expect a pass.
- [ ] **Step 5: Commit.** `feat: the parade board's tiles, domains, blight and blessings`

### Task 2.3: The ground's data and the blight's next step

**Files:**
- Create: `parade/parade_ground.gd`, `parade/blight_spread.gd`, `data/parade/ground/first_ground.tres`
- Test: `test/unit/parade/test_blight_spread.gd`, `test/unit/parade/test_parade_ground.gd`

**Interfaces:**
- Produces:
  - `ParadeGround extends GameData`: exports `ground_name: String`, `radius: int = 3`, `starting_blight: Array[Vector2i]`, `spread: int = 2`, `round_limit: int = 10`, `cleanse_target: int = 75` (percent); `const FIRST_PATH := "res://data/parade/ground/first_ground.tres"`; `func board() -> ParadeBoard`, a new one each call. Phase 6 adds the pools and tiers.
  - `BlightSpread.next(board: ParadeBoard, count: int) -> Array[Vector2i]`, static, changing nothing.

- [ ] **Step 1: Write the failing tests.**
  - `test_the_first_ground_blights_its_outer_ring`: `starting_blight` holds the same 18 hexes as `HexCoordinates.ring(Vector2i.ZERO, 3)`.
  - `test_the_most_surrounded_go_first`: on the first ground's board, `next(board, 2) == [Vector2i(-2,0), Vector2i(-2,2)]`. These ring-2 corners have 3 blighted neighbours; ring-2 edge hexes have 2.
  - `test_held_hexes_are_warded`: with an inert forest tile at `(-2,0)`, the result is `[Vector2i(-2,2), Vector2i(0,-2)]`.
  - `test_it_takes_what_it_can_and_stalls`: a radius-1 board blighted only at `(1,0)`, with tiles on every other hex but `(0,1)`, gives `[(0,1)]` for a count of 2, and `[]` once a tile stands there too.
- [ ] **Step 2: Run `bash scripts/test.sh parade`.** Expect unknown classes.
- [ ] **Step 3: Implement.** Candidates have no blight and no domain, and at least one blighted neighbour. Sort by blighted neighbours, descending, then hex order.
- [ ] **Step 4: Run `bash scripts/assign-uids.sh` and the tests.** Expect a pass.
- [ ] **Step 5: Commit.** `feat: the first parade ground and how its blight spreads`

---

## Phase 3: the rule cascade

### Task 3.1: Matching places and tiles

**Files:**
- Create: `parade/tile_match.gd`, `parade/root_guard.gd`, `parade/pageant_event.gd`
- Modify: `parade/placed_tile.gd` (add `var guards: Array[RootGuard] = []`)
- Test: `test/unit/parade/test_tile_match.gd`

**Interfaces:**
- Produces:
  - `TileMatch`, static:
    - `const EVERYWHERE := 1000`
    - `steps_of(where: TileWhere, boosted := false) -> int`: this tile 0, adjacent 1, within N is N, anywhere `EVERYWHERE`; plus 1 when boosted
    - `is_match(subject: PlacedTile, other: PlacedTile, where: TileWhere, whose: TileWhose, boosted := false) -> bool`
    - `matching(board: ParadeBoard, subject: PlacedTile, where: TileWhere, whose: TileWhose, boosted := false) -> Array[PlacedTile]`, in hex order
  - `RootGuard extends RefCounted`: `where`, `whose`, `boosted`, `charges: int`, `spent: Dictionary[PlacedTile, int]`; `func left_for(rooter: PlacedTile, target: PlacedTile) -> int`, which is 0 unless the target matches.
  - `PageantEvent extends RefCounted`:
    - `enum Kind { ROUND_STARTED, BLIGHTED, DRAWN, PLACED, FLIPPED, SHIELDED, CLEANSED, MANIFESTED, MELD_FORMED, MELD_OF_THREE_FORMED, BURGEON_FORMED, PAID, OBJECTIVE_MET, RETURNED, BLESSED, ENDED }`
    - fields `kind`, `hex: Vector2i`, `placed: PlacedTile`, `tile: Tile`, `front_up: bool`, `by_effect: bool`, `shape: ParadeShape`, `text: String`, `amount: int`
    - `static func of(kind: Kind, hex := Vector2i.ZERO) -> PageantEvent`

- [ ] **Step 1: Write the failing tests.**
  - `test_only_this_tile_means_itself`: a subject matches itself for `THIS_TILE`, and not for `ADJACENT`, `WITHIN` or `ANYWHERE`.
  - `test_a_boost_reaches_one_step_further`: boosted `THIS_TILE` matches itself and a neighbour, and not a tile 2 away. Boosted `ADJACENT` matches a tile 2 away and not itself.
  - `test_rival_matches_nothing_and_own_matches_every_tile`.
  - `test_kinship_reads_clay_domains`: a `[0]` subject shares with `[0, 4]` and differs from `[4]`. A `[4]` tile standing under a forest projection still differs.
- [ ] **Step 2: Run `bash scripts/test.sh parade`.** Expect unknown classes.
- [ ] **Step 3: Implement.** `THIS_TILE` ignores `whose` for the tile itself; the extra neighbours a boost adds are filtered by `whose`. *Shares* means at least one clay domain in common, and *differs* means none.
- [ ] **Step 4: Run the tests.** Expect a pass.
- [ ] **Step 5: Commit.** `feat: match tile rules against the parade board`

### Task 3.2: The cascade

**Files:**
- Create: `parade/rule_cascade.gd`
- Test: `test/unit/parade/test_rule_cascade.gd`

**Interfaces:**
- Consumes: `BlessAction`, `BlightTrigger`, `BlightSpread`, `TileMatch`, `RootGuard`, `PageantEvent`, `ParadeBoard`.
- Produces: `RuleCascade extends RefCounted`:
  - `signal recorded(event: PageantEvent)`, emitted as each event happens, while the board shows that moment
  - `_init(board: ParadeBoard)`
  - `place(tile: Tile, hex: Vector2i) -> Array[PageantEvent]`; the caller has checked the hex
  - `step_blight(count: int) -> Array[PageantEvent]`
  - `returned: Array[Tile]`, the tiles the last run sent back
  - `charges_on(placed: PlacedTile) -> int`, summed over every guard on the board

**The algorithm.** Follow it exactly; the order is the decision.

```text
place:        put the PlacedTile (boosted = board.use_blessing(hex)); record PLACED; refresh; run
step_blight:  blight every hex in BlightSpread.next; record BLIGHTED for each, in that order; run
run:          for each queued event, first in first out:
                PLACED or FLIPPED, and its tile is not leaving:
                  act(front: glaze effect, then lustre ability; back: clay effect); refresh
                for each tile in hex order that has not flipped this cascade:
                  if its showing face's trigger answers the event: turn(tile, by_effect = false)
              then for each leaving tile, in hex order:
                remove it; add its Tile to `returned`; record RETURNED
                if its lustre's ability is a BlessAction: leave_blessing(hex); record BLESSED
              then refresh once, recording nothing
turn:         flips += 1; toggle front_up; projection_steps = -1; guards = []; mark as flipped
              record FLIPPED (by_effect); refresh
refresh:      cleanse_held, recording CLEANSED per hex
              then per shape in board order, for each overlap it holds now and did not before:
                MELD_FORMED (is_meld), MELD_OF_THREE_FORMED (a triangle with 3 or more distinct
                domains), BURGEON_FORMED (any burgeon domain)
              then remember what every shape holds now, so a lost overlap can form again
```

- **Queued events** are `PLACED`, `FLIPPED`, `BLIGHTED`, `MELD_FORMED` and `BURGEON_FORMED`. The rest are only recorded.
- **Tallies are counted when the face acts, once.** `count` is the matching tiles for `for_each`; a blessing never widens the tally's own place.
- **Actions**, with `steps = TileMatch.steps_of(effect.where, placed.boosted)`:

| Action | Does |
|---|---|
| `FlipAction` | With a tally of 0, nothing. Otherwise, for each matching tile that has not flipped this cascade: if it has a charge, spend one and record `SHIELDED`; else `turn(tile, true)`. |
| `ProjectAction` | `projection_steps = steps + count` (count is 0 without a tally). |
| `RootAction` | Adds a `RootGuard` with `charges = 1 + count`. It guards tiles that arrive later too, since `left_for` is asked at the time. |
| `ManifestAction` | `board.add_zone(hex, 1 + (1 if boosted else 0), lustre.spirit.domain)`; records `MANIFESTED`. |
| `BlessAction` | Nothing until the tile returns. |

- **Triggers:**

| Trigger | Answers |
|---|---|
| `PlacedTrigger`, `FlipsTrigger` | a `PLACED` or `FLIPPED` event whose tile matches |
| `MeldTrigger`, `BurgeonTrigger` | the formed event, when any hex of its shape is within the trigger's steps |
| `BlightTrigger` | a `BLIGHTED` event whose hex is within its steps |
| `PresentTrigger` | any queued event, while `matching(...).size() >= threshold` |

- [ ] **Step 1: Write the failing tests.** Build tiles with `ParadeTestTiles`, on a radius-3 board with no blight unless said.
  - `test_events_resolve_first_in_first_out`: inert forest tiles at `(-2,0)` and `(1,0)`; at `(-1,0)`, a tile whose back is *Flip each adjacent tile*. Placing a tile at the origin whose front is *Flip each adjacent tile* flips, in order, `[(-1,0), (1,0), (-2,0), (0,0)]`.
  - `test_two_tiles_that_flip_each_other_stop`: two tiles, each with front and back trigger *flips when an adjacent tile flips*. A third placed next to exactly one of them, with *Flip each adjacent tile*, gives one `FLIPPED` for each of the two.
  - `test_a_second_flip_returns_the_tile`: a tile with both triggers *an adjacent tile is placed*. After one neighbour is placed, `flips == 1` and its back is up. After a second, `returned == [tile]`, `tile_at` is null, and the log ends with `RETURNED`.
  - `test_a_root_guards_a_later_arrival_once`: a rooter at the origin (*Root each adjacent tile*), then a target at `(1,0)`: `charges_on(target) == 1`. A flipper placed at `(2,0)` records `SHIELDED` and leaves `target.flips == 0`. A second flipper at `(2,-1)` flips it.
  - `test_a_guard_ends_when_its_rooter_turns`: as above, but a flipper placed at `(-1,0)` turns the rooter, and `charges_on(target) == 0`.
  - `test_a_tallied_projection_reaches_further_per_match`: inert flame tiles at `(1,0)` and `(-1,0)`, then a forest tile at the origin with *Project, this tile, for each own tile within 2*. `domains_on((0,2))` has 0, and `domains_on((0,3))` doesn't. A flame tile added at `(0,-1)` doesn't extend it.
  - `test_present_counts_other_tiles_only`: a tile with *3 or more tiles present anywhere* placed beside two others doesn't flip. Beside three, it does.
  - `test_a_meld_trigger_reads_the_meld_s_hexes`: a forest tile at the origin with *a meld forms adjacent*, and an inert forest tile at `(1,0)`. Placing flame at `(2,0)` flips the first tile.
  - `test_a_held_overlap_is_announced_once_and_again_after_it_is_lost`: two adjacent forest tiles give one `BURGEON_FORMED`. A tile placed out of reach adds none. Remove one through `board.remove`, place another inert tile out of reach (so a refresh sees the overlap is gone), then place a forest tile in the gap: one more.
  - `test_placing_on_blight_cleanses_it`: records `CLEANSED` for that hex.
  - `test_the_blight_starts_a_cascade`: on the first ground's board, a tile at `(-1,0)` with *the blight reaches an adjacent space* flips on `step_blight(2)`.
  - `test_a_blessed_tile_reaches_further_on_both_faces`: `leave_blessing` at the origin, then place a tile that projects adjacent on both faces and whose front trigger is *an adjacent tile is placed*. `domains_on((2,0))` has its domain, and still does after a neighbour at `(-1,0)` flips it. `has_blessing` is false.
  - `test_a_bless_lustre_leaves_a_counter`: the second-flip tile above, lustred with `BlessAction`, records `BLESSED` after `RETURNED`, and `has_blessing(hex)` is true.
  - `test_a_manifest_zone_outlives_its_tile`: after the tile returns, `domains_on` a neighbour still has the spirit's domain.
- [ ] **Step 2: Run `bash scripts/test.sh parade/test_rule_cascade.gd`.** Expect `RuleCascade` to be unknown.
- [ ] **Step 3: Implement the algorithm.** Dispatch on the action's and the trigger's own type with `is`, which `adr/0018` allows because their behaviour is what varies.
- [ ] **Step 4: Run the tests.** Expect a pass.
- [ ] **Step 5: Commit.** `feat: evaluate tile rules as one first-in, first-out cascade`

### Task 3.3: The placement preview

**Files:**
- Create: `parade/placement_preview.gd`
- Test: `test/unit/parade/test_placement_preview.gd`

**Interfaces:**
- Produces: `PlacementPreview extends RefCounted`: `shapes: Array[ParadeShape]`, `cleansed: Array[Vector2i]`; `static func of(board: ParadeBoard, tile: Tile, hex: Vector2i) -> PlacementPreview`. It leaves the board exactly as it was.

- [ ] **Step 1: Write the failing tests.**
  - `test_it_lights_only_new_overlaps`: a forest tile previewed beside another returns their square, and not a square that already burgeoned elsewhere.
  - `test_it_counts_the_front_projection_and_the_blessing`: a tile that projects adjacent, previewed at the origin over a blighted `(1,0)` and `(2,0)`, cleanses `[(1,0)]`; with a blessing at the origin, both.
  - `test_it_changes_nothing`: afterwards `tile_at(hex)` is null, `has_blessing(hex)` is still true and `is_blighted((1,0))` is still true.
- [ ] **Step 2: Run them.** Expect an unknown class.
- [ ] **Step 3: Implement.** Compute the projection exactly as Task 3.2 does (share the helper), compare overlaps before and after, and restore. Flips and lustre abilities are not previewed.
- [ ] **Step 4: Run the tests.** Expect a pass.
- [ ] **Step 5: Commit.** `feat: preview what a placement would fuse and cleanse`

---

## Phase 4: structures, demands and objectives

### Task 4.1: The structure checker

**Files:**
- Create: `scoring/structure.gd`
- Test: `test/unit/scoring/test_structure.gd`

**Interfaces:**
- Consumes: `PageantEvent`, `ParadeBoard`.
- Produces: `Structure extends GameData`:
  - `enum Kind { MELD, BURGEON, MELD_OF_THREE, BURGEON_STACK, CHAIN, CASCADE }`, `@export var kind`, `@export var size: int = 4` (read only for `CHAIN`)
  - `is_formed_by(event: PageantEvent, board: ParadeBoard) -> bool`
  - `standing(board: ParadeBoard) -> int`: how many stand now; for `CHAIN`, the number of connected groups of at least `size` tiles; for `CASCADE`, 0
  - `describe() -> String`: "Meld", "Burgeon", "Meld of three", "Burgeon stack of three", "Chain of 4", "Cascade"

| Kind | Newly formed by |
|---|---|
| `MELD` | `MELD_FORMED` on a square |
| `BURGEON` | `BURGEON_FORMED` on a square |
| `MELD_OF_THREE` | `MELD_OF_THREE_FORMED` |
| `BURGEON_STACK` | `BURGEON_FORMED` on a triangle |
| `CHAIN` | `PLACED`, when the placed tile's connected group has at least `size` tiles and, without that tile, none of the groups it touches did |
| `CASCADE` | `FLIPPED` with `by_effect` true |

- [ ] **Step 1: Write the failing tests**, one per row, each asserting the near miss too: a triangle's `MELD_FORMED` is not a `MELD`; `by_effect` false is not a `CASCADE`; the fifth tile in a chain of 4 doesn't form it again, but joining two groups of 2 with one tile does. Add `test_standing_counts_what_is_on_the_board` for `BURGEON_STACK` and `CHAIN`.
- [ ] **Step 2: Run `bash scripts/test.sh scoring`.** Expect an unknown class.
- [ ] **Step 3: Implement.**
- [ ] **Step 4: Run the tests.** Expect a pass.
- [ ] **Step 5: Commit.** `feat: one checker for the structures viewers ask for`

### Task 4.2: Demands, objectives and the scorer

**Files:**
- Create: `scoring/demand.gd`, `scoring/objective.gd`, `scoring/pageant_score.gd`
- Create: `data/scoring/demand/{meld,burgeon,meld_of_three,burgeon_stack,chain_of_four,cascade}.tres`
- Create: `data/scoring/objective/{chain_of_six,three_burgeon_stacks,two_melds_of_three,cascade_of_three}.tres`
- Test: `test/unit/scoring/test_pageant_score.gd`, `test/unit/scoring/test_scoring_data.gd`

**Interfaces:**
- Produces:
  - `Demand extends GameData`: `structure: Structure`, `points: int`.
  - `Objective extends GameData`: `structure: Structure`, `count: int = 1`, `objective_text: String`.
  - `PageantScore extends RefCounted`: `_init(demands: Array[Demand])`; `var objective: Objective`; `points: int`; `objective_met: bool`; `begin_cascade() -> void`; `hear(event: PageantEvent, board: ParadeBoard) -> Array[PageantEvent]` (one `PAID` per demand the event forms, with `text` the structure's description, `amount` its points and `hex`/`shape` copied from the cause; plus one `OBJECTIVE_MET` the first time); `times_paid(demand: Demand) -> int`.

**Placeholder content:**

| Demand | Points | | Objective | Structure, count | Text |
|---|---|---|---|---|---|
| Meld | 2 | | Chain of six | `CHAIN` size 6, 1 | "Build a chain of 6" |
| Burgeon | 2 | | Three stacks | `BURGEON_STACK`, 3 | "Have 3 burgeon stacks of three at once" |
| Meld of three | 5 | | Two melds of three | `MELD_OF_THREE`, 2 | "Have 2 melds of three at once" |
| Burgeon stack of three | 5 | | Cascade of three | `CASCADE`, 3 | "Flip 3 tiles with other tiles' effects in one cascade" |
| Chain, size 4 | 4 | | | | |
| Cascade | 3 | | | | |

- [ ] **Step 1: Write the failing tests.** A demand pays on each new instance and never on an unasked structure. `points` and `times_paid` agree. The cascade objective counts only within one cascade: two flips, `begin_cascade()`, then one more flip leaves it unmet, and three in one meets it. `OBJECTIVE_MET` appears once, and `objective_met` stays true after the structure is gone. The data test loads all ten files and asserts the table.
- [ ] **Step 2: Run `bash scripts/test.sh scoring`.** Expect unknown classes.
- [ ] **Step 3: Implement.** An objective is met when `standing(board) >= count`, or, for `CASCADE`, when the flips heard since `begin_cascade()` reach `count`.
- [ ] **Step 4: Run `bash scripts/assign-uids.sh` and the tests.** Expect a pass.
- [ ] **Step 5: Commit.** `feat: viewer demands and solo objectives`

---

## Phase 5: rewards

### Task 5.1: Tiers and the roll

**Files:**
- Create: `scoring/reward_face.gd`, `scoring/reward_tier.gd`, `scoring/reward_die.gd`, `scoring/reward_modifier.gd`, `scoring/domain_share_modifier.gd`, `scoring/reward_roll.gd`, `scoring/reward_text.gd`
- Create: `data/scoring/reward_tier/{bronze,silver,gold}.tres`
- Test: `test/unit/scoring/test_reward_roll.gd`, `test/unit/scoring/test_reward_text.gd`

**Interfaces:**
- Consumes: only existing tile types (`TileRoster`, `Clay`, `Glaze`, `Fuel`).
- Produces:
  - `RewardFace extends GameData`: `enum Kind { ADHERENTS, CLAY, GLAZE, FUEL }`, `kind`, `amount: int`, `weight: float = 1.0`.
  - `RewardTier extends GameData`: `tier_name`, `min_score: int`, `faces: Array[RewardFace]`; `static func reached(tiers: Array[RewardTier], score: int) -> RewardTier`, the highest whose `min_score <= score`.
  - `RewardDie extends RefCounted`: `face: RewardFace`, `item: GameData` (null for adherents).
  - `RewardModifier extends RefCounted`: `func item_factor(_item: GameData) -> float`, 1.0 in the base. This is the seam a later tile effect joins.
  - `DomainShareModifier extends RewardModifier`: `_init(shares: Dictionary[int, float])`. A `Clay` returns the sum of its domains' shares; anything else returns 1.0.
  - `RewardRoll`, static: `roll(dice: int, tier: RewardTier, roster: TileRoster, modifiers: Array[RewardModifier], rng: RandomNumberGenerator) -> Array[RewardDie]`; `adherents_in(dice: Array[RewardDie]) -> int`; `materials_in(dice: Array[RewardDie]) -> Dictionary[GameData, int]`.
  - `RewardText`, static: `item_name(item: GameData) -> String`; `line(adherents: int, materials: Dictionary[GameData, int]) -> String`.

**Tiers**, every face with weight 1:

| File | `min_score` | Adherents | Clay | Glaze | Fuel |
|---|---|---|---|---|---|
| bronze | 0 | 4, 6, 8 | 1 | 1 | 1 |
| silver | 15 | 8, 12, 16 | 2 | 1 | 2 |
| gold | 30 | 15, 20, 25 | 3 | 2 | 3 |

- [ ] **Step 1: Write the failing tests.**
  - `test_the_tier_reached`: scores 0, 14, 15, 29, 30 and 99 give Bronze, Bronze, Silver, Silver, Gold, Gold.
  - `test_the_same_seed_rolls_the_same_dice`: two rolls of 4 with RNGs of seed 7 have equal `face` and `item` at each index.
  - `test_clay_follows_the_ground`: a tier with only a clay face and shares `{0: 1.0}` never pays Cinder clay in 100 dice, and pays both Moss loam and Ashwood clay.
  - `test_no_domain_on_the_ground_picks_evenly`: with empty shares, all three clays appear in 100 dice.
  - `test_a_face_pays_one_item_in_its_amount`: one die on a "3 clay" face gives `materials_in` a single key with the value 3.
  - `test_the_line`: `line(26, {moss_loam: 3, cobalt: 1})` is `"+26 adherents, 3 Moss loam, 1 Cobalt"`. With 0 adherents that part is left out.
  - `test_the_tier_data` asserts the table.
- [ ] **Step 2: Run `bash scripts/test.sh scoring`.** Expect unknown classes.
- [ ] **Step 3: Implement.** Pick a face, then an item, each by cumulative weight against `rng.randf()`. An item's weight is the product of every modifier's factor. When the weights sum to 0, pick evenly.
- [ ] **Step 4: Run `bash scripts/assign-uids.sh` and the tests.** Expect a pass.
- [ ] **Step 5: Commit.** `feat: roll a pageant's rewards by tier and final domain share`

---

## Phase 6: the pageant

### Task 6.1: Rounds, from landing to the end

**Files:**
- Create: `parade/draw_pile.gd`, `parade/pageant.gd`, `parade/pageant_result.gd`
- Modify: `parade/parade_ground.gd`, `data/parade/ground/first_ground.tres`
- Test: `test/unit/parade/test_draw_pile.gd`, `test/unit/parade/test_pageant.gd`

**Interfaces:**
- Consumes: `RuleCascade`, `BlightSpread`, `PageantScore`, `RewardRoll`, `BagSnapshot`.
- Produces:
  - `ParadeGround` gains `demand_pool: Array[Demand]`, `objective_pool: Array[Objective]`, `reward_tiers: Array[RewardTier]`. The first ground lists all six, all four and all three.
  - `DrawPile extends RefCounted`: `_init(tiles: Array[Tile])`, which copies; `draw(count: int, rng: RandomNumberGenerator) -> Array[Tile]`; `put_back(tiles: Array[Tile]) -> void`; `size() -> int`.
  - `PageantResult extends RefCounted`: `enum Outcome { CLEANSED, ROUND_LIMIT, WITHDREW }`; `outcome`, `score`, `tier: RewardTier`, `clean_percent: float`, `rounds: int`, `objective_met: bool`, `dice: Array[RewardDie]`; `adherents() -> int`; `materials() -> Dictionary[GameData, int]`.
  - `Pageant extends RefCounted`:
    - `enum Phase { CHOOSE_BAG, CHOOSE_OBJECTIVE, TURN, ENDED }`
    - `_init(ground: ParadeGround, bags: Array[BagSnapshot], roster: TileRoster, rng: RandomNumberGenerator)`
    - `phase`, `ground`, `board`, `bags`, `demands: Array[Demand]` (3), `objective_offers: Array[Objective]` (3), `score: PageantScore`, `drawn: Array[Tile]`, `round_number: int`, `bag_total: int`, `result: PageantResult`
    - `choose_bag(index: int) -> bool`
    - `choose_objective(index: int)`, `place(drawn_index: int, hex: Vector2i)`, `pass_turn()`, `withdraw()`, each returning `Array[PageantEvent]`, empty when it isn't allowed now
    - `can_place(hex: Vector2i) -> bool`: on the ground, with no tile
    - `tiles_in_bag() -> int`: the pile plus the drawn tiles
    - `next_blight() -> Array[Vector2i]`
    - `charges_on(placed: PlacedTile) -> int`

**The round.** A returned log covers the player's turn *and* the opening of the next round, up to the next decision:

```text
open_round:  round_number += 1; record ROUND_STARTED (amount = round_number)
             score.begin_cascade(); cascade.step_blight(ground.spread); returned tiles to the pile
             drawn = pile.draw(3); record DRAWN (amount = drawn.size())
end_turn:    the unplaced drawn tiles go back to the pile
             clean_percent >= cleanse_target -> end(CLEANSED)
             else round_number >= round_limit -> end(ROUND_LIMIT)
             else open_round
end:         dice = 1, +2 when CLEANSED, +1 when objective_met; roll; phase = ENDED; record ENDED
```

- [ ] **Step 1: Write the failing tests.** Use the first ground, one bag of 12 inert forest tiles, and seed 1, unless said.
  - `test_landing_offers_three_of_each`: 3 distinct demands, 3 distinct offers, and `TURN` only after a bag and then an objective.
  - `test_the_blight_moves_before_the_first_draw`: after `choose_objective(0)`, 20 hexes are blighted, `drawn.size() == 3` and `round_number == 1`.
  - `test_placing_returns_the_rest`: after one `place`, `tiles_in_bag() == 11`, and the `BagSnapshot` still holds 12.
  - `test_a_taken_hex_refuses`: `place` on an occupied hex or one off the ground returns `[]`, and `round_number` and `drawn` don't change.
  - `test_passing_uses_a_round`: `tiles_in_bag()` stays 12.
  - `test_the_round_limit_withdraws`: ten passes end in `ROUND_LIMIT`, with `rounds == 10` and 1 die.
  - `test_reaching_the_target_ends_at_once`: a ground with `cleanse_target = 40` ends in `CLEANSED` after the first turn, with 3 dice.
  - `test_withdrawing_ends_with_the_base_die`, and with `score.objective_met = true` it is 2.
  - `test_an_empty_bag_still_opens_rounds`: with a 1-tile bag, after placing it, `drawn` is empty, `place(0, hex)` returns `[]`, `pass_turn()` advances the round, and the log has `BLIGHTED` events.
  - `test_a_returned_tile_is_drawn_again`: a bag of 3 tiles whose two triggers are *an adjacent tile is placed*. Place all three in a mutually adjacent trio: the first returns, and `tiles_in_bag() == 1`.
  - `test_nothing_acts_after_the_end`: every action returns `[]`.
  - `test_the_same_seed_plays_the_same`: two pageants with seed 5 have the same demands, offers and first draw.
- [ ] **Step 2: Run `bash scripts/test.sh parade`.** Expect unknown classes.
- [ ] **Step 3: Implement.** Connect `cascade.recorded` so each event is appended to the log and followed at once by whatever `score.hear` returns. Draw demands and offers from a copy of each pool, with `rng.randi_range`. The roll uses `DomainShareModifier.new(board.domain_shares())` and `RewardTier.reached`, for every outcome.
- [ ] **Step 4: Run the tests.** Expect a pass.
- [ ] **Step 5: Commit.** `feat: play a solo pageant from landing to its reward roll`

---

## Phase 7: the parade scene

### Task 7.1: The ground on screen

**Files:**
- Create: `parade/view/parade_space.gd` + `.tscn`, `parade/view/fusion_space.gd` + `.tscn`, `parade/view/parade_tile.gd` + `.tscn`, `parade/view/ground_view.gd` + `.tscn`, `parade/view/fusion_tint.gd`
- Test: `test/unit/parade/view/test_ground_view.gd`, `test/unit/parade/view/test_fusion_tint.gd`

**Interfaces:**
- Produces:
  - `ParadeSpace extends StaticBody3D`: `var hex`, a hex prism of circumradius 1 with its collider on bit 25 (`parade_space`, value `1 << 24`) and mask 0; `show_state(blighted: bool, next: bool, blessed: bool, previewed: bool, refused: bool)`.
  - `FusionSpace extends Node3D`: draws one `ParadeShape`; `show_state(tint: Color, lit: bool, blighted: bool, previewed: bool)`. No collider.
  - `ParadeTile extends Node3D`: a `TileView` scaled by 1.6 with `show_placed(placed: PlacedTile)`, and `turn(front_up: bool, seconds: float) -> Tween`.
  - `GroundView extends Node3D`: `build(board: ParadeBoard)`, `sync(next_blight: Array[Vector2i])`, `show_preview(preview: PlacementPreview)` (null clears it), `mark_refused(hexes: Array[Vector2i])`, `space_at(hex) -> ParadeSpace`, `tile_node(hex) -> ParadeTile`, `fusion_node(shape) -> FusionSpace`, `play_event(event: PageantEvent, seconds: float) -> void`.
  - `FusionTint.of(domains: Array[int], table: InfluenceEffectTable) -> Color`, static: the colour of the entry with the most domains among those that `claims_within` the set, ties to the earlier. Never blended (`adr/0004`).

**Placeholder look, from the #357 prototype:** clean hex `8a8478`; clean small shape `a49c8c`; blight `1c1a12` with emission `3a4a10`; next-blight tint `b04020` at 0.55; preview lerped to white at 0.45. A blessing is a small gold star mesh on the hex. All tops are flush at 0.2, and the slabs are inset to 0.93. A small shape shows blighted only when all its hexes are.

- [ ] **Step 1: Write the failing tests.** `build` makes 37 `ParadeSpace` and 144 `FusionSpace`; every space's `collision_layer == 1 << 24` and its position is `ParadeLattice.center_of(hex)`; after a tile is put and synced, `tile_node(hex)` exists, and it is gone after a remove and sync; a burgeoning square is lit and an empty one isn't. `FusionTint.of([0, 4])` is `fused_placeholder.tres`'s colour, and `of([0])` is forest's.
- [ ] **Step 2: Run `bash scripts/test.sh parade/view`.** Expect unknown classes.
- [ ] **Step 3: Implement.** Wind faces as `TileView._cap_mesh` does: Godot culls the back of a face, and a wrong winding renders black. `play_event` shows `PLACED` (tile appears), `FLIPPED` (turns), `BLIGHTED`, `CLEANSED`, a formed overlap (the shape lights), `PAID` (a "+N Name" `Label3D` rises and fades from the shape's centre, or from the hex when there is no shape), `RETURNED` (tile shrinks away) and `BLESSED`. It ignores the rest.
- [ ] **Step 4: Run the tests.** Expect a pass.
- [ ] **Step 5: Commit.** `feat: draw the parade ground, its tiles and its blight`

### Task 7.2: Camera, cursor and placing

**Files:**
- Create: `parade/parade.gd` + `parade/parade.tscn` (children: `GroundView`, `HexCursor` with `pick_mask = 16777216`, `Carry`, `Camera3D`, lights and environment as the realm's), `parade/ground_rule.gd`, `parade/view/drawn_tile.gd` + `.tscn`
- Test: `test/unit/parade/test_parade_scene.gd`

**Interfaces:**
- Produces:
  - `GroundRule extends CarryRule`: refuses, with the hex failing, any hex where `Pageant.can_place` is false.
  - `DrawnTile extends Node3D`: the tile in hand, with a `Carriable` of offsets `[(0,0)]` and 1 orientation.
  - `Parade extends Node3D`:
    - `signal finished(result: PageantResult)`
    - `const SIDEBAR_WIDTH := 460`
    - `configure(ground: ParadeGround, bags: Array[BagSnapshot], roster: TileRoster, rng: RandomNumberGenerator) -> void`, called before `add_child`
    - `var pageant: Pageant`, `func lift(drawn_index: int) -> bool`, `func act(log: Array[PageantEvent]) -> void`
- Input uses the existing `realm_lift_or_place`, `realm_cancel` and `realm_target_*` actions. `realm_rotate` does nothing.

- [ ] **Step 1: Write the failing tests.**
  - `test_the_whole_ground_is_left_of_the_sidebar`: in a 1920×1080 viewport, every hex centre unprojects to `x` in `[0, 1920 - SIDEBAR_WIDTH]` and `y` in `[0, 1080]`.
  - `test_lift_aim_and_place`: `lift(0)`, `cursor.aim_at((1,0))` and a `realm_lift_or_place` press leave a tile at `(1,0)`.
  - `test_an_occupied_hex_is_inert`: the press leaves the tile in hand.
  - `test_cancel_returns_the_tile_to_the_draw`: `drawn.size()` is still 3 and nothing is in hand.
  - `test_aiming_previews`: the preview's shapes show as previewed, and clear on cancel.
  - `test_running_alone_builds_a_bag`: instanced without `configure`, it plays with a 12-tile bag built from the placeholder roster, so F6 works.
- [ ] **Step 2: Run them.** Expect the scene to be missing.
- [ ] **Step 3: Implement.** Use a 50° field of view, 55° pitch and no controls, with `h_offset` moving the ground left of the sidebar; tune distance and offset until the first test passes. Place the tile in hand with `ParadeLattice.center_of`, never with the cursor's own position, which is on the realm's tighter lattice. For the same reason, aim the mouse only with `hex_under_pointer`, never with `hex_on_ground`.
- [ ] **Step 4: Run the tests.** Expect a pass.
- [ ] **Step 5: Commit.** `feat: place tiles on the parade ground with the carry verb`

### Task 7.3: Playing the log

**Files:**
- Create: `parade/view/log_player.gd`
- Modify: `parade/parade.gd`
- Test: `test/unit/parade/view/test_log_player.gd`, `test/unit/parade/test_parade_scene.gd`

**Interfaces:**
- Produces: `LogPlayer extends Node`: `@export var beat := 0.25`; `signal event_played(event: PageantEvent)`; `signal done`; `play(log: Array[PageantEvent]) -> void`; `finish() -> void` (emits every remaining event at once, in order, then `done`); `is_playing() -> bool`.
- `Parade.act` plays the log through it, and calls `GroundView.sync` on `done`.

- [ ] **Step 1: Write the failing tests.** Events arrive in order, one per beat. `finish()` emits all the rest once, and `done` once. An empty log emits `done`. In the scene: while a log plays, a `realm_lift_or_place` press finishes it and leaves `pageant.round_number` and the hand as they were, and `lift(0)` returns false.
- [ ] **Step 2: Run them.** Expect an unknown class.
- [ ] **Step 3: Implement.** Consume the skipping press with `set_input_as_handled()`. `ROUND_STARTED`, `DRAWN` and `ENDED` take no beat.
- [ ] **Step 4: Run the tests.** Expect a pass.
- [ ] **Step 5: Commit.** `feat: replay each cascade a beat at a time, with a click to skip`

---

## Phase 8: the sidebar

### Task 8.1: Tile rows and readouts

**Files:**
- Create: `ui/parade_sidebar/tile_row.gd`, `ui/parade_sidebar/cleanse_meter.gd`, `ui/parade_sidebar/parade_sidebar.gd`, `ui/parade_sidebar/parade_sidebar.tscn`
- Modify: `parade/parade.gd`, `parade/parade.tscn` (a `HUD` `CanvasLayer` holding the sidebar)
- Test: `test/unit/ui/parade_sidebar/test_tile_row.gd`, `test/unit/ui/parade_sidebar/test_parade_sidebar.gd`

**Interfaces:**
- Produces:
  - `TileRow extends Button`: `show_tile(tile: Tile)`: a `TileThumbnail`, the domain names, the front's effect and trigger text, the lustre's when it has one, and the back's in grey. `show_placed(placed: PlacedTile, charges: int)`: the showing face first, then the other in grey, then "Flipped N of 2", "Shield N" when above 0 and "Blessed" when boosted.
  - `CleanseMeter extends Control`: `value` and `target`, 0 to 100, with a notch at the target.
  - `ParadeSidebar extends PanelContainer`, `Parade.SIDEBAR_WIDTH` wide, on the right:
    - `signal bag_chosen(index: int)`, `objective_chosen(index: int)`, `tile_chosen(index: int)`, `pass_pressed`, `withdraw_pressed`
    - `bind(pageant: Pageant)`, `refresh()`, `hear(event: PageantEvent)`, `inspect(placed: PlacedTile)` (null clears it), `set_enabled(enabled: bool)`

**Sections in a turn, top to bottom, with exact copy:**

1. `"Round %d of %d"`; the meter; `"Cleansed %d%% (target %d%%)"`
2. `"Score %d · %s (%s at %d)"`, or `"Score %d · %s"` at the top tier
3. Demands: `"%s  +%d  ×%d"` (name, points, times paid)
4. The objective's text, with "✓" once met, and "+1 die"
5. `"The blight spreads to %d spaces next"`
6. `"Drawn (bag %d / %d)"` and up to three `TileRow`s, or `"Your bag is empty"`
7. Inspecting: a `TileRow`, or `"Hover a tile to read it"`
8. **Pass** and **Withdraw**

- [ ] **Step 1: Write the failing tests** for each section's copy from a seeded pageant; for each signal from its button; and for `hear`: a `PAID` event raises the shown score and count by one step while `pageant.score` is already final, and `refresh()` lands on the final values. Both faces' `describe()` text appears in a `TileRow`. In the scene, hovering a placed tile fills section 7.
- [ ] **Step 2: Run `bash scripts/test.sh ui/parade_sidebar`.** Expect unknown classes.
- [ ] **Step 3: Implement**, built in code as `FruitPicker` is. The panel uses `MOUSE_FILTER_STOP`, so a click on it never reaches the ground. Buttons use `FOCUS_NONE` while a tile is in hand, so the pad's A places instead of pressing one.
- [ ] **Step 4: Run the tests.** Expect a pass.
- [ ] **Step 5: Commit.** `feat: the pageant's sidebar`

### Task 8.2: Landing

**Files:**
- Modify: `ui/parade_sidebar/parade_sidebar.gd`, `parade/parade.gd`
- Test: `test/unit/ui/parade_sidebar/test_parade_sidebar.gd`, `test/unit/parade/test_parade_scene.gd`

**Interfaces:**
- Consumes: `Pageant.phase`, `choose_bag`, `choose_objective`.
- Produces: the sidebar shows the step for `pageant.phase`:
  - `CHOOSE_BAG`: the three demands; `"The blight spreads %d spaces a round · %d rounds · cleanse %d%%"`; `"Pick a bag"` with one button per bag, `"%s · %d tiles"`.
  - `CHOOSE_OBJECTIVE`: the demands; `"Pick an objective (+1 die)"` with one button per offer.

- [ ] **Step 1: Write the failing tests.** Each phase shows its own copy and no Pass or Withdraw. In the scene, pressing a bag and then an objective reaches `TURN` with three rows. The ground is already built, with its blight shown, during `CHOOSE_BAG`.
- [ ] **Step 2: Run them.** Expect failures on the missing copy.
- [ ] **Step 3: Implement.**
- [ ] **Step 4: Run the tests.** Expect a pass.
- [ ] **Step 5: Commit.** `feat: pick a bag and an objective on landing`

---

## Phase 9: the results panel

### Task 9.1: The roll and Sail home

**Files:**
- Create: `ui/pageant_results/pageant_results.gd` + `.tscn`, `ui/pageant_results/reward_die_view.gd`
- Modify: `parade/parade.gd`, `parade/parade.tscn`
- Test: `test/unit/ui/pageant_results/test_pageant_results.gd`, `test/unit/parade/test_parade_scene.gd`

**Interfaces:**
- Produces: `PageantResults extends Control`: `signal sail_home`; `@export var die_seconds := 0.6`; `open(result: PageantResult)`; `finish()`; `is_open() -> bool`.

**Copy:**
- Title: `"The ground is cleansed!"`, `"The rounds ran out"` or `"You withdrew"`.
- `"Cleansed %d%% in %d rounds"`; `"Score %d · %s tier"`.
- `"%d dice: 1 base"`, then `" + 2 cleanse"` and `" + 1 objective"` when earned. One die reads `"1 die: 1 base"`.
- Each die lands on `"%d adherents"` or `"%d %s"` with the item's name. The summary is `RewardText.line`. The button is **Sail home**.

- [ ] **Step 1: Write the failing tests.** The copy for each outcome. Dice reveal in order, one per `die_seconds`. The summary and Sail home appear only after the last. A click before that finishes the roll and presses nothing. In the scene, the panel opens only after the last log has played, and Sail home emits `finished` with `pageant.result` once, even when pressed twice.
- [ ] **Step 2: Run them.** Expect an unknown class.
- [ ] **Step 3: Implement.** The dice show what `result.dice` already holds. The panel rolls nothing.
- [ ] **Step 4: Run the tests.** Expect a pass.
- [ ] **Step 5: Commit.** `feat: roll the dice and sail home`

---

## Phase 10: what the parade changed

### Task 10.1: The parade report

**Files:**
- Create: `realm/parade_report.gd`
- Modify: `realm/realm.gd` (`pass_parade`)
- Test: `test/unit/realm/test_parade_report.gd`, `test/unit/realm/test_realm_parade.gd`

**Interfaces:**
- Produces:
  - `ParadeReport extends RefCounted`: `met`, `returned`, `departed`, `summons_ended`, each `Array[SpiritRecord]` in roster order; `lapsed: Array[BoardPiece]`; `static func begin(circle: SpiritCircle) -> ParadeReport` (remembers every state); `func finish(circle: SpiritCircle, lapsed_pieces: Array[BoardPiece]) -> void`.
  - `Realm.pass_parade() -> ParadeReport`. Its order and its signal don't change (`adr/0030`).

| List | Before | After |
|---|---|---|
| `met` | `UNMET` | present |
| `returned` | `AWAY` | present |
| `departed` | `VISITING` | `AWAY` |
| `summons_ended` | `SUMMONED` | not `SUMMONED` |

- [ ] **Step 1: Write the failing tests** in the realm, with the helpers in `test_realm_parade.gd`: feeding a shrine and passing once puts the Moss Warden in `met` and nowhere else; its fruit lapsing puts the shrine in `lapsed`, and the pass after puts the Warden in `departed`; an ended summon is in `summons_ended` whether it then visits or leaves, and never in `departed`; a quiet pass is empty throughout.
- [ ] **Step 2: Run `bash scripts/test.sh realm/test_parade_report.gd`.** Expect an unknown class.
- [ ] **Step 3: Implement.** Call `begin` before `circle.begin_parade()`, and pass `finish` what `state.count_down_offerings()` returns.
- [ ] **Step 4: Run the tests.** Expect a pass.
- [ ] **Step 5: Commit.** `feat: a passing parade reports what it changed`

### Task 10.2: The "While you were away" card

**Files:**
- Create: `ui/away_card/away_card.gd` + `.tscn`
- Modify: `realm/realm.gd`, `realm/realm.tscn`
- Test: `test/unit/ui/away_card/test_away_card.gd`, `test/unit/realm/test_realm_parade.gd`

**Interfaces:**
- Consumes: `ParadeReport`, `RewardText.line`.
- Produces:
  - `AwayCard extends PanelContainer`: `signal spirit_chosen(record: SpiritRecord)`; `open(rewards: String, report: ParadeReport)`; `close()`; `is_open() -> bool`; `lines() -> Array[String]`.
  - `Realm.come_home(adherents: int, materials: Dictionary[GameData, int]) -> void`: `pass_parade()`, **then** `balance.grant` and `stock.add`, then `refresh_readout()`, then the card opens.

**Lines, in order:** the rewards; `"%s came to visit for the first time"`; `"%s came back"`; `"%s left, and left a %s seed"` (the spirit's `parting_seed.fruit_name`); `"%s's summon ended, and it stayed to visit"` or `"… ended, and it went away"`; `"An offering ran out at a shrine"`, one per lapsed piece.

- [ ] **Step 1: Write the failing tests.** The lines and their order for a report holding one of each. A line whose spirit is present is a button that emits `spirit_chosen`; an absent spirit's is plain text. With an empty report, only the rewards line shows. `come_home(26, {moss_loam: 3})` raises the balance by 26 and the stock by 3, runs one parade and opens the card. The card isn't in `is_modal_open()`. Choosing a spirit selects it.
- [ ] **Step 2: Run them.** Expect an unknown class.
- [ ] **Step 3: Implement.** Dock it at the left edge below the requirement list, with a Close button. `spirit_chosen` calls `select_spirit(spirit_layer.spirit_for(record))` when that node exists.
- [ ] **Step 4: Run the tests.** Expect a pass.
- [ ] **Step 5: Commit.** `feat: a card for what changed while you were away`

---

## Phase 11: setting sail

### Task 11.1: The ship can be clicked, and glides

**Files:**
- Modify: `realm/board/ship.tscn`, `realm/board/ship.gd`, `realm/board/mooring.gd`, `project.godot`, `documentation/physics_layers.md`
- Test: `test/unit/realm/board/` (the existing ship and mooring tests), `test/unit/test_project_settings.gd`

**Interfaces:**
- Produces:
  - Physics layer 4, `ship`, set on a `StaticBody3D` in `ship.tscn` that covers the hull, with mask 0. Add its row to the table in `documentation/physics_layers.md`: `4 | ship | realm | The moored ship, so a pointer can pick it | — (passive target)`.
  - `Ship.is_under_pointer(camera: Camera3D, screen_point: Vector2) -> bool`.
  - `Mooring`: `var sail_seconds := 2.5`; `sail_out() -> void` and `sail_in() -> void`, both awaitable. Out: `depart()`, wait for the sails, then glide 12 units along the ship's own forward (+Z) while it fades. In: the reverse, ending exactly at the berth pose with the sails folding.

- [ ] **Step 1: Write the failing tests.** `EXPECTED_LAYER_NAMES` gains `4: "ship"`. With `sail_seconds = 0`: after `sail_out`, the ship is further from the board's origin than at its berth and `shown()` is 0; after `sail_in`, its position equals the berth's and `shown()` is 1.
- [ ] **Step 2: Run `bash scripts/test.sh realm/board`.** Expect failures.
- [ ] **Step 3: Implement.** The Mooring moves the ship, since the ship's own transform is the Mooring's. The ship opens and folds its own sails. A `sail_seconds` of 0 also skips the wait for the sails.
- [ ] **Step 4: Run the tests.** Expect a pass.
- [ ] **Step 5: Commit.** `feat: the moored ship can be picked, and can sail out and back`

### Task 11.2: The sail panel and its three ways in

**Files:**
- Create: `ui/sail_panel/sail_panel.gd` + `.tscn`
- Modify: `realm/realm.gd`, `realm/realm.tscn`
- Test: `test/unit/ui/sail_panel/test_sail_panel.gd`, `test/unit/realm/test_realm_mooring.gd`, `test/unit/realm/test_realm_action_ring.gd`

**Interfaces:**
- Produces:
  - `SailPanel extends Control`, modal, as `FruitPicker` is: `signal set_sail`; `open(bags: Array[BagSnapshot])`; `close()`; `is_open()`; `refusal() -> String`.
  - `Realm`: `signal sail_requested`; `open_sail_panel() -> void`, inert while carrying; `var sailing := false`, which counts as modal in `is_modal_open()`.
  - `Realm.NO_PARADE_YET` and `_no_parade_yet` are gone.

**Copy:** title `"Set sail"`; one line per bag, `"%s · %d tiles"`; `"You'll pick one when you land."`; the button **Set sail**. With no bags, the button is disabled and the panel reads `"No bag is ready to travel. Mark a valid bag in your bags."`.

- [ ] **Step 1: Write the failing tests.** The panel opens from a press with the pointer on the ship, from the HUD's Parade button, and from the Mooring ring's Parade entry, which no longer refuses. With no valid travelling bag, Set sail is disabled with the refusal. With one, pressing it closes the panel and emits `sail_requested` once. Nothing opens mid-carry.
- [ ] **Step 2: Run them.** Expect failures.
- [ ] **Step 3: Implement.** Read `cabinet.snapshot()` on every open. In `_unhandled_input`, check the ship before spirits and rings, and only for the mouse. The button sits under Inventory's (`offset_top = 140`, `offset_bottom = 172`, otherwise as `SpiritsButton`), with `focus_mode = 0`.
- [ ] **Step 4: Run `bash scripts/test.sh realm`.** Expect a pass.
- [ ] **Step 5: Commit.** `feat: set sail from the ship, its ring or the HUD`

---

## Phase 12: the round trip

### Task 12.1: The Game root

**Files:**
- Create: `ui/game/game.gd` + `ui/game/game.tscn` (a `Node` with a `Realm` instance and a `Fade` `CanvasLayer`)
- Modify: `ui/title/title.gd`, `ui/title/title.tscn` (a **Play** button under the name)
- Test: `test/unit/ui/game/test_game.gd`, `test/unit/ui/title/`

**Interfaces:**
- Produces: `Game extends Node`: `var realm: Realm`, `var parade: Parade` (null in the realm), `@export var fade_seconds := 0.6`; `sail_out()` and `sail_home(result: PageantResult)`, both awaitable. `Title.GAME_SCENE := "res://ui/game/game.tscn"`; Play changes to it.
- The title stays the main scene, and `realm.tscn` still runs alone with F6.

- [ ] **Step 1: Write the failing tests**, with `fade_seconds = 0` and `sail_seconds = 0`.
  - `test_sailing_out_swaps_the_scenes`: after `sail_out()`, the parade is in the tree and configured with `cabinet.snapshot()`, and the realm is valid but `is_inside_tree()` is false.
  - `test_the_realm_comes_back_whole`: place a piece, take a material, sail out and home. The same realm instance is in the tree, the piece stands, the stock count is as it was apart from the rewards, `get_viewport().get_camera_3d()` is `realm.camera`, and a `realm_inventory` press opens the Inventory.
  - `test_quitting_mid_pageant_frees_the_realm`: free the game while the parade runs. The realm is freed too.
- [ ] **Step 2: Run `bash scripts/test.sh ui/game`.** Expect the scene to be missing.
- [ ] **Step 3: Implement.** Keep the realm with `remove_child`, and free it in `_exit_tree` when it has no parent. Free the parade before the realm returns, and make the realm's camera current. Give the pageant a `RandomNumberGenerator` that has been `randomize()`d here, the one place it is seeded.
- [ ] **Step 4: Run the tests.** Expect a pass.
- [ ] **Step 5: Commit.** `feat: a Game root that keeps the realm while a parade runs`

### Task 12.2: Out, home, and the end of the debug parade

**Files:**
- Modify: `ui/game/game.gd`, `realm/realm.gd`, `realm/realm_debug_actions.gd`, `project.godot`
- Test: `test/unit/ui/game/test_game.gd`, `test/unit/test_project_settings.gd`, `test/unit/realm/{test_binding_text,test_debug_menu,test_realm_debug_actions,test_realm_parade}.gd`

**Interfaces:**
- Consumes: `Realm.sail_requested`, `Realm.sailing`, `Mooring.sail_out`/`sail_in`, `Parade.finished`, `Realm.come_home`.
- Produces: the whole trip, and no `debug_pass_parade` action anywhere.

```text
out:   ignore if sailing; realm.sailing = true; await mooring.sail_out(); fade out; swap; fade in
home:  ignore if already heading home; fade out; swap; fade in with await mooring.sail_in()
       then realm.come_home(result.adherents(), result.materials()); realm.sailing = false
```

- [ ] **Step 1: Write the failing tests.** `sail_requested` twice in one frame makes one parade. `finished` twice pays once and passes one parade (`parade_passed` emitted once). When the rewards land, the ship is back at its berth. `sailing` is true from the request until the card opens. Then retire the key: drop `debug_pass_parade` from `EXPECTED_DEBUG_ACTIONS`, and delete `test_the_debug_key_passes_a_parade`. The binding, debug menu and debug action tests use it only as a sample, so switch them to `debug_grant_adherents` (`"Grant adherents"`, `"[7]"`), and assert its effect as `realm.balance.adherents` rising by `Swell.DEBUG_GRANT`.
- [ ] **Step 2: Run `bash scripts/test.sh ui/game` and `bash scripts/test.sh realm`.** Expect failures.
- [ ] **Step 3: Implement.** Remove the action from `project.godot`, `RealmDebugActions.ALL`, its `match` and its docs, and correct the `pass_parade` doc comment, which still names the key.
- [ ] **Step 4: Run everything.** Expect a pass. `grep -rn debug_pass_parade --include=*.gd --include=project.godot .` prints nothing.
- [ ] **Step 5: Play it once by hand** where a display is available: title, Play, fire at least 12 tiles, mark a bag to travel, sail, finish a pageant, come home. Say in the PR whether you did.
- [ ] **Step 6: Commit.** `feat: sail out to a pageant and home with its rewards`

---

## Phase 13: ADRs and README

### Task 13.1: Record the decisions

**Files:**
- Create: `documentation/adr/0032-the-parade-ground-is-hexes-with-squares-and-triangles-between.md`, `documentation/adr/0033-tile-rules-resolve-as-one-queue.md`, `documentation/adr/0034-a-solo-pageant-is-cleansed-or-withdrawn-from.md`
- Modify: `documentation/adr/0023-*.md`, `0024-*.md`, `0030-*.md`, `README.md`

Follow the shape of `adr/0030`: what was decided, considered options, consequences, each linking its issue. Take the options and the reasons from the resolutions, and invent none.

- [ ] **Step 1: Write the three ADRs.**
  - **0032**, from #346, #352 and #360: 3.4.6.4 at radius 3; the hexes are the realm's lattice spread apart; places are hexes only; tiles stand on hexes only.
  - **0033**, from #349 and #360: the queue, the once-per-cascade cap, action timings (instant, standing, persistent), standing roots, tallied projections, solo's *whose*, and the blessing.
  - **0034**, from #347, #348, #351, #353, #354 and #358: the round, both endings, the blight's rule, demands against objectives, dice count against dice quality, and no difficulty choice.
- [ ] **Step 2: Amend, with a dated note linking #360 or #350, and leave the original text standing.**
  - `0023`: every tile returns after two flips, and no lustre makes a tile stay.
  - `0024`: *stay* becomes *blessing*, the event table gains *the blight reaches*, and the pageant now evaluates the rules.
  - `0030`: the parade is called on the return trip, and the debug key is gone.
- [ ] **Step 3: Update `README.md`.**
  - *Pageant Rules*: drop "unless the tile says otherwise".
  - *Single player*: the round, the two endings, and objectives.
  - *Open Design Questions*: remove *Parade ground geometry*, *Viewer demand tuning* and *What ends a solo pageant?*; mark the parade-tile half of *Communicating domain influence* answered. Add **Should a tile's effect be able to weight the reward roll?** ([#354](https://github.com/snackpackgames/cosmicparade/issues/354)).
  - *Settled Decisions*: one entry for each question removed, citing its new ADR. Update the bullets that mention the original debug key or a staying tile, if any.
- [ ] **Step 4: Check.** `grep -nE "unless the tile says|^\*\*(Parade ground geometry|Viewer demand tuning|What ends a solo pageant)" README.md` prints nothing, and every ADR link resolves to a file.
- [ ] **Step 5: Commit.** `docs: record how the solo pageant works`
