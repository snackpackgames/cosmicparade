# Wing Scenes Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Give each wing its own node holding its own hex spaces, positioned at the wing's anchor, so wing behaviour has somewhere to live and the board's tree is readable.

**Architecture:** `RealmBoard` stops being a flat pile of spaces and becomes `Core` plus one `Wing` per placed wing. A hex space's position is measured from a frame its parent supplies — `Vector2i.ZERO` for the core, the anchor for a wing — while its `hex` stays the board coordinate. The geometry gains a carried slot so a relocated wing is the same object, and therefore the same node, afterwards.

**Tech Stack:** Godot 4.7.2-stable Forward+, GDScript, GUT 9.7.1, gdlint (`max-line-length: 100`).

**Spec:** `documentation/plans/2026-11-30-wing-scenes-design.md`

## Global Constraints

- Godot **4.7.2-stable**, GDScript with static types. `gdlint` clean; `max-line-length: 100`.
- Every script declares a `class_name`; no autoloads.
- `.uid` and `.import` sidecars are committed. `.tscn` pairs with its `.gd` in the same directory.
- `HexCoordinates.CIRCUMRADIUS` is the single source of truth for hex size.
- `adr/0014`: a hex's height is derived from influence; nothing authored encodes one.
- `adr/0015`: **no rule may branch on wing membership.** `hex_space(hex)` stays a lookup by board coordinate; `_spaces` stays keyed by board coordinate.
- Branch from `main` as `feature/178-wings-are-scenes`. Never merge the PR; apply full PR metadata on open.
- `bash scripts/test.sh [path]`, `bash scripts/lint.sh`, `bash scripts/import.sh` after a new `class_name`.

## Review Focus

Five conditions the spec implies that no task's own tests exercise. Each gets its test in the task that owns the code.

1. **A hex under a wing, hit by the pointer.** `HexCursor` reads `collider.hex`; a wing-local offset there is the second coordinate space `adr/0015` forbids. → Task 2.
2. **A mid-list wing lift.** `lift_wing` parks by index; wings after it must keep their own nodes and spaces untouched. → Task 4.
3. **A cancelled carry.** `restore` must put the same wing back at its original anchor and steps, not a copy. → Task 3.
4. **The preview switched off.** `set_layout([], [], null)` must empty the board; no `RealmGeometry` can express zero hexes. → Task 4.
5. **A wing whose anchor is the origin.** The frame and the identity coincide there, hiding a frame applied twice. → Task 2.

---

## File Structure

| File | Responsibility |
|---|---|
| `realm/wing.gd`, `realm/wing.tscn` | **New.** A wing node: sits at its anchor, names itself, holds its spaces. |
| `realm/hex_space.gd` | `configure` takes a frame; x/z measured from it, y still absolute. |
| `realm/realm_geometry.gd` | `carried` slot, `reattach`; `lift_wing` parks rather than drops. |
| `realm/carried_wing.gd` | `commit` and `restore` reattach the same wing. |
| `realm/realm_board.gd` | `set_layout`; builds `Core`; a `Wing` per placed wing; `space_count()`. |
| `realm/realm.gd` | Five call sites pass a core list, a wing list and the carried wing. |

Task order is bottom-up so each task's tests can run without the next: the frame (2) before the groups that use it (4), and the carried slot (3) before the board that is told about it (4).

---

### Task 1: The wing node

**Files:**
- Create: `realm/wing.gd`, `realm/wing.tscn`
- Test: `test/unit/realm/test_wing.gd`

**Interfaces:**
- Produces: `class_name Wing extends Node3D` with
  - `func configure(placed: PlacedWing) -> void` — sets `position` to `HexCoordinates.center_of(placed.anchor)`, sets `name` to `placed.shape.shape_name.capitalize()`, stores `placed` in a public `wing: PlacedWing`.
  - `func anchor() -> Vector2i` — `wing.anchor`.
- Produces: `realm/wing.tscn`, root `Wing` of type `Node3D` with `wing.gd`, no authored children.

- [ ] **Step 1: Write the failing test**

```gdscript
const SCENE := preload("res://realm/wing.tscn")
const TRIANGLE := preload("res://data/realm/wing_shape/triangle.tres")

func _wing(anchor: Vector2i, steps: int) -> Wing:
	var node: Wing = add_child_autofree(SCENE.instantiate())
	node.configure(PlacedWing.new(TRIANGLE, steps, anchor))
	return node

func test_a_wing_sits_at_its_anchor() -> void:
	var node := _wing(Vector2i(5, -1), 0)
	var centre := HexCoordinates.center_of(Vector2i(5, -1))
	assert_almost_eq(node.position.x, centre.x, 0.0001)
	assert_almost_eq(node.position.z, centre.z, 0.0001)
	assert_almost_eq(node.position.y, 0.0, 0.0001, "height belongs to a hex, not a wing")

func test_a_wing_names_itself_after_its_figure() -> void:
	assert_eq(_wing(Vector2i.ZERO, 0).name, "Triangle", "the tree should read, not enumerate")

func test_a_wing_remembers_which_placed_wing_it_is() -> void:
	var placed := PlacedWing.new(TRIANGLE, 2, Vector2i(3, 1))
	var node: Wing = add_child_autofree(SCENE.instantiate())
	node.configure(placed)
	assert_eq(node.wing, placed, "identity is how the board matches a wing to its node")
	assert_eq(node.anchor(), Vector2i(3, 1))
```

- [ ] **Step 2: Run the tests to verify they fail**

Run: `bash scripts/test.sh realm/test_wing.gd`
Expected: FAIL — `wing.tscn` does not exist, so `preload` fails and `pre_run_hook.gd` reports `test_all_test_scripts_load`.

- [ ] **Step 3: Write `realm/wing.gd` and `realm/wing.tscn`**

`wing.tscn` is a root node and a script, nothing else. The four figures are already data in `data/realm/wing_shape/*.tres`; authoring them as scenes would be a second source of truth for the same offsets.

- [ ] **Step 4: Run the tests and lint**

Run: `bash scripts/import.sh && bash scripts/test.sh realm/test_wing.gd && bash scripts/lint.sh`
Expected: PASS, 3 tests; lint clean.

- [ ] **Step 5: Commit**

```bash
git add realm/wing.gd* realm/wing.tscn test/unit/realm/test_wing.gd*
git commit -m "feat: give a wing its own node"
```

---

### Task 2: A hex space is positioned from a frame

**Files:**
- Modify: `realm/hex_space.gd`
- Test: `test/unit/realm/test_hex_space.gd`

**Interfaces:**
- Produces: `func configure(space_hex: Vector2i, lid: Material, riser: Material, frame: Vector2i) -> void`. `hex` is `space_hex`, always the board coordinate. `position.x` and `position.z` are `HexCoordinates.center_of(space_hex) - HexCoordinates.center_of(frame)`. `position.y` is still set by `set_depth` and is absolute.

- [ ] **Step 1: Write the failing tests**

Review Focus 1 and 5 are the last two.

```gdscript
## Vector2i.ZERO is the frame's identity: a space framed at the origin sits where it always has.
func test_the_origin_frame_leaves_a_space_where_it_was() -> void:
	var space: HexSpace = add_child_autofree(SCENE.instantiate())
	space.configure(Vector2i(2, -1), BoardMaterial.create_lid(), BoardMaterial.create_riser(),
			Vector2i.ZERO)
	var centre := HexCoordinates.center_of(Vector2i(2, -1))
	assert_almost_eq(space.position.x, centre.x, 0.0001)
	assert_almost_eq(space.position.z, centre.z, 0.0001)

## Under a wing, a space sits at its offset from the anchor -- so that once the wing itself sits
## at the anchor, the space lands where the board says it goes.
func test_a_framed_space_sits_at_its_offset_from_the_frame() -> void:
	var space: HexSpace = add_child_autofree(SCENE.instantiate())
	space.configure(Vector2i(6, -1), BoardMaterial.create_lid(), BoardMaterial.create_riser(),
			Vector2i(5, -1))
	var expected := (
		HexCoordinates.center_of(Vector2i(6, -1)) - HexCoordinates.center_of(Vector2i(5, -1))
	)
	assert_almost_eq(space.position.x, expected.x, 0.0001)
	assert_almost_eq(space.position.z, expected.z, 0.0001)

## The anti-goal. `HexCursor.hex_under_pointer` reads this off the collider; a wing-local offset
## here is the second coordinate space `adr/0015` forbids.
func test_a_framed_space_still_calls_itself_by_its_board_coordinate() -> void:
	var space: HexSpace = add_child_autofree(SCENE.instantiate())
	space.configure(Vector2i(6, -1), BoardMaterial.create_lid(), BoardMaterial.create_riser(),
			Vector2i(5, -1))
	assert_eq(space.hex, Vector2i(6, -1), "a space is its board hex wherever it is parented")

## A frame at the origin makes the offset and the absolute position identical, which would hide
## a frame applied twice. This is the case that does not.
func test_a_frame_away_from_the_origin_is_not_applied_twice() -> void:
	var space: HexSpace = add_child_autofree(SCENE.instantiate())
	space.configure(Vector2i(5, -1), BoardMaterial.create_lid(), BoardMaterial.create_riser(),
			Vector2i(5, -1))
	assert_almost_eq(space.position.x, 0.0, 0.0001, "a space at its own frame sits at zero")
	assert_almost_eq(space.position.z, 0.0, 0.0001)

## Height follows the influence on a hex, not its wing, so y is absolute whatever the frame.
func test_the_frame_does_not_move_a_space_vertically() -> void:
	var space: HexSpace = add_child_autofree(SCENE.instantiate())
	space.configure(Vector2i(6, -1), BoardMaterial.create_lid(), BoardMaterial.create_riser(),
			Vector2i(5, -1))
	space.set_depth(3)
	assert_almost_eq(space.position.y, Elevation.height_for_depth(3), 0.0001)
```

- [ ] **Step 2: Run the tests to verify they fail**

Run: `bash scripts/test.sh realm/test_hex_space.gd`
Expected: FAIL — `configure` takes three arguments, so these calls are a parse error reported as `test_all_test_scripts_load`.

- [ ] **Step 3: Change `configure` in `realm/hex_space.gd`**

Add the fourth parameter and subtract the frame's centre. Update the method's doc comment to say that x and z are measured from the frame while y is not, and why: a hex's height follows the influence on it and not its wing.

- [ ] **Step 4: Update the existing three-argument call sites**

`realm_board.gd:115` and the `_space` helpers in `test_hex_space.gd`, `test_realm_board.gd`, `test_board_material.gd` and `test_hex_cursor.gd` pass `Vector2i.ZERO` for now. Task 4 gives the board the real frames.

- [ ] **Step 5: Run the whole suite and lint**

Run: `bash scripts/test.sh && bash scripts/lint.sh`
Expected: PASS; lint clean. Nothing moves — every frame is still the origin.

- [ ] **Step 6: Commit**

```bash
git add realm/hex_space.gd test/unit/realm/
git commit -m "feat: measure a hex space's position from a frame"
```

---

### Task 3: A wing survives its own relocation

**Files:**
- Modify: `realm/realm_geometry.gd`, `realm/carried_wing.gd`
- Test: `test/unit/realm/test_realm_geometry.gd`, `test/unit/realm/test_carried_wing.gd`

**Interfaces:**
- Produces: `RealmGeometry.carried: PlacedWing` — `null` unless a wing is in hand.
- Produces: `RealmGeometry.reattach(steps: int, anchor: Vector2i) -> Array[Vector2i]` — re-anchors `carried` and appends that same object, returning the hexes it added, or `[]` if the siting is illegal or nothing is carried. Clears `carried` on success only.
- Changes: `lift_wing(index)` moves the wing into `carried` instead of dropping it. Return value and refusal behaviour are unchanged.

- [ ] **Step 1: Write the failing tests**

Review Focus 3 is the fourth.

```gdscript
func test_a_lifted_wing_is_parked_rather_than_destroyed() -> void:
	var geometry := _geometry_with_a_wing()
	var wing := geometry.wings[0]
	geometry.lift_wing(0)
	assert_eq(geometry.carried, wing, "the same object, so a node can be keyed to it")
	assert_false(geometry.wings.has(wing), "but it is off the board")
	assert_false(geometry.has_hex(wing.hexes()[0]), "and its hexes are gone")

func test_reattaching_puts_the_same_wing_back() -> void:
	var geometry := _geometry_with_a_wing()
	var wing := geometry.wings[0]
	geometry.lift_wing(0)
	assert_false(geometry.reattach(wing.steps, NEW_ANCHOR).is_empty(), "the siting is legal")
	assert_eq(geometry.wings[-1], wing, "the identical object came back")
	assert_eq(wing.anchor, NEW_ANCHOR, "re-anchored rather than rebuilt")
	assert_null(geometry.carried, "and the slot is empty again")

func test_an_illegal_reattach_keeps_the_wing_in_hand() -> void:
	var geometry := _geometry_with_a_wing()
	var wing := geometry.wings[0]
	geometry.lift_wing(0)
	assert_true(geometry.reattach(wing.steps, FAR_AWAY).is_empty(), "shares no edge")
	assert_eq(geometry.carried, wing, "a refused siting drops nothing on the floor")

func test_reattaching_with_nothing_in_hand_does_nothing() -> void:
	var geometry := _geometry_with_a_wing()
	assert_true(geometry.reattach(0, NEW_ANCHOR).is_empty())
```

And in `test_carried_wing.gd`:

```gdscript
## A cancelled carry must put the same wing back where it was, not a copy of it -- otherwise the
## node keyed to it is orphaned by a move the player did not make.
func test_cancelling_a_carry_restores_the_same_wing() -> void:
	var state := _state_with_a_wing()
	var wing := state.geometry.wings[0]
	var anchor := wing.anchor
	var carried := CarriedWing.new(wing.shape, wing.anchor, 0)
	carried.detach(state)
	carried.restore(state)
	assert_eq(state.geometry.wings[-1], wing, "the identical object")
	assert_eq(wing.anchor, anchor, "back where it started")

func test_committing_a_move_keeps_the_same_wing() -> void:
	var state := _state_with_a_wing()
	var wing := state.geometry.wings[0]
	var carried := CarriedWing.new(wing.shape, wing.anchor, 0)
	carried.detach(state)
	carried.commit(NEW_TARGET, 0, state)
	assert_eq(state.geometry.wings[-1], wing, "a relocation moves a wing, it does not replace it")
```

- [ ] **Step 2: Run the tests to verify they fail**

Run: `bash scripts/test.sh realm/test_realm_geometry.gd && bash scripts/test.sh realm/test_carried_wing.gd`
Expected: FAIL — `carried` and `reattach` do not exist; the identity assertions fail because `attach` builds a new `PlacedWing`.

- [ ] **Step 3: Add `carried` and `reattach` to `realm/realm_geometry.gd`**

`lift_wing` parks into `carried` before `remove_at`. `reattach` validates with the existing `_is_attachable` against the hexes the carried wing would cover at the new steps and anchor, and only mutates the wing when that passes — a refused siting must leave `carried` untouched.

A slot rather than a flag on `PlacedWing`: only one wing is ever in hand, and a flag would have to be respected by `hexes()`, `_recache()`, `has_hex` and `wing_index_at`. With a slot none of them change.

- [ ] **Step 4: Point `carried_wing.gd` at `reattach`**

`commit` and `restore` call `reattach` instead of `attach`. Both already hold the anchor and steps they need (`_origin_anchor`, `_origin_steps`, `_anchor_at`).

- [ ] **Step 5: Run the whole suite and lint**

Run: `bash scripts/test.sh && bash scripts/lint.sh`
Expected: PASS; lint clean. `test_realm.gd`'s wing relocation tests are the ones most likely to notice a mistake here — read their names in the output.

- [ ] **Step 6: Commit**

```bash
git add realm/realm_geometry.gd realm/carried_wing.gd test/unit/realm/
git commit -m "feat: park a carried wing instead of destroying it"
```

---

### Task 4: The board becomes a tree

**Files:**
- Modify: `realm/realm_board.gd`, `realm/realm.gd`
- Test: `test/unit/realm/test_realm_board.gd`, `test/unit/realm/test_realm.gd`, `test/unit/realm/test_hex_cursor.gd`

**Interfaces:**
- Consumes: Task 1's `Wing.configure(placed)` and `Wing.anchor()`; Task 2's four-argument `HexSpace.configure`; Task 3's `RealmGeometry.carried`.
- Produces: `RealmBoard.set_layout(core: Array[Vector2i], wings: Array[PlacedWing], carried: PlacedWing) -> void`, replacing both `set_hexes` and `build`.
- Produces: `RealmBoard.space_count() -> int` — `_spaces.size()`.

- [ ] **Step 1: Write the failing tests**

Review Focus 2 and 4 are the third and fourth.

```gdscript
## Goal 4, and the test that catches a frame applied twice or not at all.
func test_every_space_ends_where_the_board_says_it_goes() -> void:
	var board := _board_with_a_wing()
	# `RealmBoard` has no `hexes()` and does not need one: the test knows what it laid out.
	for hex: Vector2i in CORE_HEXES + WING_HEXES:
		var centre := HexCoordinates.center_of(hex)
		var space := board.hex_space(hex)
		assert_almost_eq(space.global_position.x, centre.x, 0.0001, "hex %s x" % hex)
		assert_almost_eq(space.global_position.z, centre.z, 0.0001, "hex %s z" % hex)

func test_a_wings_spaces_are_parented_to_its_node() -> void:
	var board := _board_with_a_wing()
	for hex: Vector2i in WING_HEXES:
		assert_true(board.hex_space(hex).get_parent() is Wing, "hex %s is loose" % hex)
	for hex: Vector2i in CORE_HEXES:
		assert_false(board.hex_space(hex).get_parent() is Wing, "core hex %s is on a wing" % hex)

## `adr/0015`: the lookup knows nothing about groups.
func test_the_lookup_answers_the_same_way_for_a_core_hex_and_a_wing_hex() -> void:
	var board := _board_with_a_wing()
	assert_not_null(board.hex_space(CORE_HEXES[0]))
	assert_not_null(board.hex_space(WING_HEXES[0]))
	assert_null(board.hex_space(Vector2i(99, -99)))

## Review Focus 2: parking a mid-list wing must not disturb the ones after it.
func test_lifting_a_wing_leaves_the_others_alone() -> void:
	var board := _board_with_two_wings()
	var second: Wing = board.hex_space(SECOND_WING_HEXES[0]).get_parent()
	var spaces: Array[HexSpace] = []
	for hex: Vector2i in SECOND_WING_HEXES:
		spaces.append(board.hex_space(hex))
	board.set_layout(CORE_HEXES, [_second_wing()] as Array[PlacedWing], _first_wing())
	assert_eq(board.hex_space(SECOND_WING_HEXES[0]).get_parent(), second, "same node")
	for index in SECOND_WING_HEXES.size():
		assert_eq(board.hex_space(SECOND_WING_HEXES[index]), spaces[index], "same space")

## Review Focus 4: the preview switches off by asking for nothing, which no geometry can say.
func test_an_empty_layout_empties_the_board() -> void:
	var board := _board_with_a_wing()
	board.set_layout([] as Array[Vector2i], [] as Array[PlacedWing], null)
	assert_eq(board.space_count(), 0, "nothing is drawn")
	assert_null(board.hex_space(CORE_HEXES[0]))

func test_a_carried_wings_node_is_kept_but_holds_nothing() -> void:
	var board := _board_with_a_wing()
	var node: Wing = board.hex_space(WING_HEXES[0]).get_parent()
	board.set_layout(CORE_HEXES, [] as Array[PlacedWing], _first_wing())
	assert_eq(board.wing_node(_first_wing()), node, "the node waits for the wing to come back")
	assert_null(board.hex_space(WING_HEXES[0]), "but its hexes are off the board")
```

- [ ] **Step 2: Run the tests to verify they fail**

Run: `bash scripts/test.sh realm/test_realm_board.gd`
Expected: FAIL — `set_layout`, `space_count` and `wing_node` do not exist.

- [ ] **Step 3: Implement `set_layout`, `space_count` and `wing_node` in `realm/realm_board.gd`**

`set_layout` replaces `set_hexes` and `build`; delete both. It reconciles three things in one pass: which wings have nodes, which hexes have spaces, and which group each space belongs to.

Keep `Dictionary[PlacedWing, Wing]` for the wing nodes, keyed by object identity — never by index, because `lift_wing` parks by index and every later wing would shift. A carried wing keeps its node and loses its spaces.

`Core` is authored in `realm_board.tscn` rather than created here: it is structure, not generated state, and the scene exists to hold it.

Reconciliation keeps what #59 bought — a space whose hex is still present stays the same node.

- [ ] **Step 4: Update `realm/realm.gd`**

Five call sites (`79, 178, 190, 211, 335`) pass `HexCoordinates.disc(Vector2i.ZERO, state.geometry.core_radius)`, `state.geometry.wings` and `state.geometry.carried`. A helper on `Realm` that returns the three is reasonable; the plan does not mandate one.

- [ ] **Step 5: Replace the child-count assertions**

`test_realm_board.gd:87, 94, 102, 128` and `test_realm.gd:171, 252, 274` assert `get_child_count()` to prove a Swell or a lift moved hexes on the board. Grouping turns all seven into 1-plus-N. Use `space_count()`, which asserts what they were written to assert.

- [ ] **Step 6: Run the whole suite and lint**

Run: `bash scripts/import.sh && bash scripts/test.sh && bash scripts/lint.sh`
Expected: PASS; lint clean.

- [ ] **Step 7: Look at the board**

Open `realm/realm.tscn`, place a wing, and confirm its hexes are where they were and the tree reads `Core, Triangle`. Goal 4 says nothing a player sees changes; `global_position` proves the arithmetic, a render proves the result.

- [ ] **Step 8: Commit**

```bash
git add realm/realm_board.gd realm/realm_board.tscn realm/realm.gd test/unit/realm/
git commit -m "feat: build the board as a core and its wings"
```

---

### Task 5: Document the structure

**Files:**
- Modify: `CLAUDE.md`, `documentation/adr/0015-the-realm-grows-by-rings-then-wings.md`

- [ ] **Step 1: Add a note to `adr/0015`**

The ADR says there is no sub-board. That still holds and must keep holding, but a reader who meets `Wing` nodes deserves to be told why they are not one. Add a short paragraph: the scene tree groups wings for presentation; no rule branches on wing membership; `hex_space(hex)` is still a lookup by board coordinate. Do not reword the original decision.

- [ ] **Step 2: Add the board's shape to `CLAUDE.md`**

The Architecture section describes the realm's directories but not the board's tree. One line: the board is `Core` plus a `Wing` per placed wing, and a hex space's position is measured from a frame its parent supplies.

- [ ] **Step 3: Verify and commit**

Run: `bash scripts/lint.sh && bash scripts/test.sh`
Expected: lint clean; all tests pass.

```bash
git add CLAUDE.md documentation/adr/
git commit -m "docs: record that wings are nodes and not a sub-board"
```

---

## Self-Review

**1. Spec coverage.** Goals 1–5 map to Tasks 1, 4, 1+2, 4 (the `global_position` test), and 4 (the lookup test). The carried slot is Task 3. The frame is Task 2. `space_count` is Task 4 Step 5. The one spec line with no task is the suggestion that `wing.gd` might expose `hexes()` — dropped deliberately: nothing calls it, and the design flagged it as YAGNI.

**2. Step scan.** Task 3 Step 3 gives the rule a refused siting must obey rather than the body. Task 4 Step 3 names the three things reconciled and the key type, not the loop. Task 4 Step 4 explicitly leaves the helper open, since the signature determines the rest.

**3. Type consistency.** `Wing.configure(placed: PlacedWing)`, `Wing.anchor() -> Vector2i` and the public `wing` field are used identically in Tasks 1 and 4. `set_layout(core, wings, carried)` matches `RealmGeometry.carried`'s type in Task 3. `HexSpace.configure`'s fourth parameter is `frame: Vector2i` in Tasks 2 and 4.

**4. Review Focus.** All five have owning tests: 1 → Task 2 test 3; 2 → Task 4 test 4; 3 → Task 3's `test_cancelling_a_carry_restores_the_same_wing`; 4 → Task 4 test 5; 5 → Task 2 test 4.

**5. Proportion.** Close to the spec's length. Code blocks are tests and their assertions; no production body appears.

## The one thing most likely to be wrong

Task 4 reconciles three things at once — wing nodes, spaces, and parentage — and it is the only place all three meet. If something in this plan is going to be wrong, it is the interaction between a wing being parked and a space whose hex is still present, which is Review Focus 2 and the reason that test names the node and the space instances rather than counting them.
