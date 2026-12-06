# Shipyard Mooring Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Every realm has the Shipyard Mooring from the start: a 5-hex T-head pier wing, kept clear by a fixture, that can be moved but never removed. Its action ring offers **Parade** (disabled in M3), **Bags** and **Move**, and **Bags** opens the cabinet and bag screens.

**Architecture:**
- **The pier is board.** `RealmGeometry` holds it in its own slot, `mooring`, beside `wings`, so it never counts as one of Swell's four wings.
- **The geometry is the one place a rule knows about the pier** (`adr/0015`'s exception, recorded as `adr/0027` by the docs phase of the tile-data plan):
  - only its root hex may touch the board;
  - no wing may touch it;
  - a ring Swell pushes it out.
- **A `Mooring` node draws and carries the pier**, as a `Wing` node does.
- **The fixture** is a `BoardPiece` from an authored `PieceDefinition`, with an `ActionRingSpec` and no carriable. It covers all five hexes, so occupancy keeps everything else off (`adr/0018`).
- **The cabinet and bag screens** (`ui/cabinet/`) are variant D of the prototype `test/prototypes/230-cabinet-bags/`.

**Tech Stack:** Godot 4.7.2, GDScript, GUT 9.7.1.

**Spec:** this plan has no design document. It implements decisions on map
[#214](https://github.com/snackpackgames/cosmicparade/issues/214):
[#225](https://github.com/snackpackgames/cosmicparade/issues/225) the Mooring,
[#230](https://github.com/snackpackgames/cosmicparade/issues/230) the cabinet and bag screens,
[#224](https://github.com/snackpackgames/cosmicparade/issues/224) bag limits, and
[#232](https://github.com/snackpackgames/cosmicparade/issues/232) the start site, bag deletion and invalid travelling bags.
It depends on two other plans:
- `documentation/plans/2026-12-06-altar-workbench-plan.md`, for `ActionRingSpec`, `Realm.register_ring_action` and the ring;
- `documentation/plans/2026-12-06-tile-data-and-firing-rules-plan.md`, for `Cabinet`, `Bag` and `BagStatus`;

and on `documentation/plans/2026-12-06-tile-volume-plan.md` (`TileThumbnail`).

## Global Constraints

- **Shape:**
  - `data/realm/wing_shape/mooring_pier.tres` has the offsets `[(0,0), (0,1), (0,2), (1,2), (-1,3)]`: the root, a 3-hex stem along `(0,1)`, and a crosspiece either side of the stem's tip;
  - `distinct_orientations = 6`;
  - the canonical stem direction is `Vector2i(0, 1)`, and a pier at `steps` points along `HexCoordinates.rotate(Vector2i(0, 1), steps)`;
  - the **berths** are the canonical hexes `(1,1)` and `(-1,2)`, which are open water and never board.
- **Start site** (#232): `RealmGeometry.MOORING_START_ANCHOR := Vector2i(2, 2)` and `MOORING_START_STEPS := 1`. The root stands just outside the middle of the radius-3 rim edge nearest the default camera (`realm.tscn`'s `Camera3D`, azimuth about 60°), and the stem points along `(1, 0)`, the hex direction nearest the camera. A fresh realm's pier hexes are `(2,2), (3,2), (4,2), (5,1), (4,3)`.
- **Siting rule** (`can_moor`). A pier siting is legal when all three hold, with "board" meaning every board hex except the pier's own:
  1. no pier hex is board;
  2. the root has at least one board neighbour;
  3. no other pier hex has a board neighbour.
- **Wings:** `_is_attachable` also refuses a wing with any hex on, or adjacent to, a pier hex.
- **Lifting:**
  - the pier can always be lifted, because it is a leaf;
  - a wing that the pier is rooted on can't be lifted, because the existing one-patch check refuses it;
  - nothing can remove the pier.
- **Ring Swells:** when `swell()` adds a ring that contains the pier's root, the whole pier translates one step along its stem direction. Only the root can collide: a non-root hex has no board neighbour, so it can't lie in the next ring. The ladder grants rings before any wing, so a pushed pier never meets a wing.
- **Ring copy:**

  | Action | Label | Refusal |
  |---|---|---|
  | `&"parade"` | "Parade" | "No parade grounds charted yet" (M5 enables it) |
  | `&"bags"` | "Bags" | — |
  | `&"move"` | "Move" | — |

- **Screens (variant D)**, with every string here exact:
  - **Bags tab:** one box per bag, plus a "+ New bag" box. Each box shows:
    - the name and a fan of up to 6 `TileThumbnail`s (`SHELF` size);
    - `"%d tiles (%d–%d)"`, using owned, min and max;
    - the status: "Ready", or "Short" with `"%d missing, plays with the rest"`, or "Invalid" with `"%d more to travel"`;
    - a **Mark to travel** / **✈ Travelling** toggle, disabled with `Cabinet.travel_refusal` for an unmarked bag;
    - an **Open** button.

    A travelling bag has a gold border, and the header reads `"Choose up to %d bags to travel. You pick one on arrival.   Travelling %d/%d"`.
  - **Cabinet tab:** shelves, one row per roster clay and one column per glaze × atmosphere. A cell lists the cabinet's stacks of that base, unlustred first then each lustred one, as `TileThumbnail` + `"×%d"`, or `"none fired"`. Filter chips (All, Forest, Flame, Lustred) **fade** non-matching stacks to `modulate.a = 0.2` and never hide them. There is no sort.
  - **Open bag:** a split view.
    - **Left rail:** "← All bags", `"Travelling %d/%d"`, and each bag's name, owned count, status and a Travels `CheckBox`.
    - **Middle:** the shelves, where each stack is a `Button` reading `"%d/%d"` (in this bag / owned). It is amber when listed exceeds owned. A click adds, and when `Cabinet.add_refusal` is non-empty the button is disabled with that refusal as its tooltip.
    - **Right:** the contents panel. It has:
      - a `LineEdit` name, renamed on submit or focus exit;
      - a `ProgressBar` meter from 0 to `max_size`;
      - `"%d of %d–%d"` and the status;
      - `"Needs %d more to travel."` when invalid;
      - one `"Missing %d × <display_name>"` line per short entry;
      - one row per entry with `"×%d"` and a **−** button;
      - a **Delete bag** button behind a `ConfirmationDialog` reading `"Delete \"<name>\"? The cabinet keeps its tiles."`
- **Controller (focus navigation):** these are declared InputMap actions, pinned in `test_project_settings.gd`:
  - `bag_prev`: `KEY_Q` and `JOY_BUTTON_LEFT_SHOULDER`;
  - `bag_next`: `KEY_E` and `JOY_BUTTON_RIGHT_SHOULDER`;
  - `bag_travel`: `KEY_T` and `JOY_BUTTON_Y`;
  - `bag_remove`: `KEY_BACKSPACE` and `JOY_BUTTON_X`, which removes one copy of the focused stack in the editor.

  `ui_accept` presses the focused control, which adds a copy on a shelf stack.
- **While a screen or ring is open, the realm ignores its own input**, the same rule the workbench plan sets.
- **New `class_name` scripts:** run `bash scripts/import.sh`. **Hand-written scenes and `.tres`:** run `bash scripts/assign-uids.sh` before committing.

## Review Focus

1. **Existing tests that site wings near the pier.** A fresh realm now has 5 more hexes and a pier east-south-east of the core. Realm-scene tests that count spaces, or that site a wing where it touches the pier, must be updated to new anchors. `RealmGeometry.new()` alone stays pier-free, so pure geometry tests are unaffected. Covered by running the whole suite in Task 3, Step 4.
2. **A ring Swell under the pier carries the fixture along.** The fixture's hexes must follow the geometry, or occupancy will block hexes the pier has left. Tested in Task 2 (`test_a_ring_swell_carries_the_fixture_with_the_pier`).
3. **Lifting the wing the pier is rooted on.** It is refused, and nothing moves. Tested in Task 1 (`test_the_wing_under_the_pier_cannot_be_lifted`).
4. **Deleting the bag that is open in the editor.** The screen returns to the Bags tab, and nothing reads the deleted bag. Tested in Task 5 (`test_deleting_the_open_bag_returns_to_the_boxes`).
5. **A travelling bag that turned invalid.** Its box shows ✈ Travelling and Invalid together, and its toggle still lets the player unmark it. Tested in Task 4 (`test_an_invalid_travelling_bag_can_still_be_unmarked`).

---

## Phase 1 — The pier in the geometry

### Task 1: Mooring geometry

**Files:**
- Create: `data/realm/wing_shape/mooring_pier.tres`
- Modify: `realm/board/realm_geometry.gd`
- Test: `test/unit/realm/board/test_realm_geometry_mooring.gd`

**Interfaces:**
- Produces, on `RealmGeometry`:
  - `const MOORING_START_ANCHOR := Vector2i(2, 2)` and `const MOORING_START_STEPS := 1`
  - `var mooring: PlacedWing = null` (null for a fresh `RealmGeometry.new()`) and `var mooring_in_hand := false`
  - `func can_moor(steps: int, anchor: Vector2i) -> bool`, which applies the siting rule against `mooring.shape` (or against a shape passed to `moor`)
  - `func moor(shape: WingShape, steps: int, anchor: Vector2i) -> Array[Vector2i]`, the first siting. It returns the added hexes, or `[]` when illegal.
  - `func lift_mooring() -> Array[Vector2i]`. It returns the removed hexes, keeps `mooring` set and sets `mooring_in_hand`.
  - `func remoor(steps: int, anchor: Vector2i) -> Array[Vector2i]`. It returns `[]` and stays in hand when illegal, with the check made before any mutation.
  - `func stem_direction() -> Vector2i`
  - `func mooring_hexes() -> Array[Vector2i]`, which is `[]` while in hand
  - `hexes()`, `has_hex()`, `_recache()` and `can_lift_wing()` include the pier while it isn't in hand.
  - `_is_attachable` refuses a wing touching the pier.
  - `swell()` pushes the pier out.

- [ ] **Step 1: Write the failing tests.** Use a helper `_moored()`, which builds `RealmGeometry.new()` and calls `moor(load(PIER), MOORING_START_STEPS, MOORING_START_ANCHOR)`.
```gdscript
func test_the_start_site_is_legal_and_adds_five_hexes() -> void:
	var geometry := RealmGeometry.new()
	var added := geometry.moor(load(PIER), RealmGeometry.MOORING_START_STEPS, RealmGeometry.MOORING_START_ANCHOR)
	assert_eq_deep(added, [Vector2i(2, 2), Vector2i(3, 2), Vector2i(4, 2), Vector2i(5, 1), Vector2i(4, 3)] as Array[Vector2i])
	assert_eq(geometry.hexes().size(), 42)
```
  - `test_a_pier_whose_stem_touches_the_board_is_refused`: try `steps` 3, pointing back inward, at the start anchor.
  - `test_a_pier_off_the_board_is_refused`: anchor `(9, 0)`.
  - `test_no_wing_may_touch_the_pier`: `can_attach(disc, 0, Vector2i(1, 4))` is false. That disc's hex `(2, 3)` touches the pier hexes `(2, 2)` and `(3, 2)`. With no pier it is a legal siting, through `(1, 3)` against `(1, 2)`, so assert that with an unmoored geometry first.
  - `test_the_wing_under_the_pier_cannot_be_lifted`. Swell twice to radius 5, attach a disc wing where the pier can root on it, then move the pier onto it with `lift_mooring` and `remoor`. Assert the chosen coordinates with `can_attach` and `can_moor` inside the test, so a wrong pick fails loudly. Then `can_lift_wing(0)` is false.
  - `test_a_ring_swell_pushes_the_pier_out_along_its_stem`: the anchor goes from `(2,2)` to `(3,2)` after the first `swell()`, and to `(4,2)` after the second. `can_moor` holds for the pushed site each time.
  - `test_lifting_and_remooring_moves_the_pier`.
  - `test_an_illegal_remoor_leaves_it_in_hand`.
- [ ] **Step 2: Run them and confirm they fail.** Run `bash scripts/test.sh realm/board/test_realm_geometry_mooring.gd`.
- [ ] **Step 3: Author the shape, implement it, and run `bash scripts/assign-uids.sh`.**
- [ ] **Step 4: Run the tests and confirm they pass.** Also run `bash scripts/test.sh realm/board/test_realm_geometry.gd`, which must pass unchanged.
- [ ] **Step 5: Commit.** `git commit -m "feat: add the Mooring pier to the realm geometry"`

---

## Phase 2 — The Mooring on the board

### Task 2: The fixture and its place in the state

**Files:**
- Create: `data/realm/mooring/mooring_fixture.tres`
- Modify: `realm/board/realm_state.gd`, `realm/swell.gd`
- Test: `test/unit/realm/board/test_realm_state_mooring.gd`, `test/unit/realm/test_swell.gd`

**Interfaces:**
- Consumes: Task 1, and `ActionRingSpec` (workbench plan, Task 1).
- Produces:
  - `mooring_fixture.tres`: a `PieceDefinition` with `piece_name = "Shipyard Mooring"` and an `ActionRingSpec` of `[&"parade", &"bags", &"move"]`. It has no carriable, projection, vessel or reading.
  - On `RealmState`:
    - `var mooring_fixture: BoardPiece = null`
    - `func place_mooring(shape: WingShape, fixture: PieceDefinition) -> BoardPiece`: moors at the start site and places a fixture posed on `geometry.mooring_hexes()` with orientation `MOORING_START_STEPS`
    - `func follow_mooring() -> void`: removes the fixture, re-poses it on `geometry.mooring_hexes()` with orientation `geometry.mooring.steps`, and places it again
  - `Swell.take_ring()` calls `_state.follow_mooring()` after a successful `geometry.swell()` whenever `_state.mooring_fixture != null`.

- [ ] **Step 1: Write the failing tests.**
  - `test_the_fixture_occupies_every_pier_hex`: `occupant_at(hex)` is the fixture for all five.
  - `test_the_fixture_is_not_the_altar`: `altar_hexes()` is unchanged by placing the fixture.
  - `test_the_fixture_offers_parade_bags_and_move`.
  - `test_a_ring_swell_carries_the_fixture_with_the_pier`, in `test_swell.gd` with a granted balance: after `take_ring()`, `occupant_at(Vector2i(3, 2))` is the fixture, and `occupant_at(Vector2i(2, 2))` is null.
- [ ] **Step 2: Confirm they fail.** **Step 3: Implement it.** **Step 4: Confirm they pass.** **Step 5: Run `bash scripts/assign-uids.sh` and commit.** `git commit -m "feat: keep the Mooring's pier clear with a fixture"`

### Task 3: The `Mooring` node, the board layout, and the ring actions

**Files:**
- Create: `realm/board/mooring.gd`, `realm/board/mooring.tscn`, `realm/board/mooring_attach_rule.gd`
- Modify: `realm/board/realm_board.gd` (`set_layout` takes the pier), `realm/realm.gd`
- Test: `test/unit/realm/board/test_mooring.gd`, `test/unit/realm/test_realm_mooring.gd`

**Interfaces:**
- Consumes: Tasks 1 and 2, `Realm.register_ring_action`, and `Carriable` and `CarryRule` (as `Wing` uses them).
- Produces:
  - `class_name MooringAttachRule extends CarryRule`: `judge` passes when `geometry.can_moor(orientation, origin)`, and otherwise refuses with every held hex marked.
  - `class_name Mooring extends Node3D`, with:
    - `func configure(placed: PlacedWing) -> void`, `func carriable() -> Carriable` and `func begin_carry(state: RealmState, grabbed: Vector2i) -> Carriable`, mirroring `Wing.begin_carry`. The grab offset is read in the shape's unrotated frame.
    - On **detached**: `geometry.lift_mooring()` and `state.remove(fixture)`.
    - On **committed**: `remoor(...)`, then re-pose and re-place the fixture. This is a pose change on the same node, as `Wing._carry_along` does.
    - On **restored**: `remoor` at the origin pose, then re-place.
    - A `Ship` `MeshInstance3D` child, a `BoxMesh` of `(0.8, 0.4, 1.6)`, stands on berth `(1,1)` in pier-local space, turned with the pier. It has no body.
  - `RealmBoard.set_layout(core, wings, carried, mooring: PlacedWing = null)`. Pier hex spaces are grouped under the `Mooring` node, framed at its anchor as a wing's are. Also `func adopt_mooring(node: Mooring) -> void` and `func mooring_node() -> Mooring`.
  - On `Realm`:
    - `_ready` calls `state.place_mooring(PIER, MOORING_FIXTURE)`, builds and adopts the `Mooring` node, and lays out the board.
    - It registers the ring actions:
      - `&"parade"`: a no-op handler, with a refusal that always returns `"No parade grounds charted yet"`;
      - `&"move"`: `lift_mooring_under_cursor()`, which begins the `Mooring` carry with the cursor's hex as the grab hex;
      - `&"bags"`: left unregistered until Task 4, so it shows "Not available yet".

- [ ] **Step 1: Write the failing tests.**
  - `test_a_new_realm_has_the_pier_and_its_fixture`: `realm.board.hexes()` includes all five start hexes.
  - `test_selecting_a_pier_hex_opens_parade_bags_and_move`: aim at `(4, 2)` and call `open_ring_under_cursor()`.
  - `test_parade_shows_disabled_with_its_reason`.
  - `test_move_lifts_the_pier_and_a_legal_place_moves_it_with_its_fixture`: aim at a legal anchor, for example rooted outside the west rim at `(-4, 2)` with `steps` 4, so the stem runs along `(-1, 0)`. Check the legality in the test with `can_moor` first. After the commit, `occupant_at` on the new root is the fixture.
  - `test_cancelling_a_move_puts_the_pier_back`.
  - `test_no_furniture_can_stand_on_the_pier`: the stool's siting verdict over `(3, 2)` is refused.
- [ ] **Step 2: Confirm they fail.** **Step 3: Implement it.**
- [ ] **Step 4: Run `bash scripts/test.sh`, the whole suite**, and fix the realm-level tests that Review Focus 1 names.
- [ ] **Step 5: Run `bash scripts/assign-uids.sh` and commit.** `git commit -m "feat: put the Shipyard Mooring on every realm's board"`

---

## Phase 3 — Cabinet and bag screens

### Task 4: The screen, its Bags tab and its Cabinet tab

**Files:**
- Create: `ui/cabinet/cabinet_screen.gd`, `ui/cabinet/cabinet_screen.tscn`, `ui/cabinet/bag_boxes.gd`, `ui/cabinet/cabinet_shelves.gd`
- Modify: `realm/realm.gd` (register `&"bags"`), `realm/realm.tscn` (`%CabinetScreen` under `HUD`, hidden)
- Test: `test/unit/ui/cabinet/test_bag_boxes.gd`, `test/unit/ui/cabinet/test_cabinet_shelves.gd`

**Interfaces:**
- Consumes: `Cabinet`, `Bag`, `BagStatus`, `TileRoster`, `TileThumbnail`.
- Produces:
  - `class_name CabinetScreen extends Control`, with:
    - `signal closed`;
    - `func open(cabinet: Cabinet, roster: TileRoster) -> void`, `func close() -> void` and `func is_open() -> bool`;
    - `var page: StringName`, one of `&"bags"`, `&"cabinet"` or `&"bag"`;
    - `func open_bag(bag: Bag) -> void`.
    - It rebuilds on `cabinet.changed`, and `ui_cancel` closes it.
  - `class_name BagBoxes extends VBoxContainer`, with `func box_count() -> int` (bags + 1), `func box_for(bag: Bag) -> Control` and `func travel_button(bag: Bag) -> Button`.
  - `class_name CabinetShelves extends GridContainer`, with:
    - `func configure(cabinet: Cabinet, roster: TileRoster, editing: Bag = null) -> void`. With `editing` null it shows counts. With a bag it shows add buttons, as Task 5 uses.
    - `var filter: StringName = &"all"`, one of `&"all"`, `&"forest"`, `&"flame"` or `&"lustred"`;
    - `func stack_control(tile: Tile) -> Control` and `func cell_count() -> int`.
  - The domain filters are derived from the roster's clay domains, which gives Forest and Flame for the placeholder roster, plus All and Lustred.

- [ ] **Step 1: Write the failing tests.** Build a `Cabinet` from `BagRules.DEFAULT_PATH`, and fill it with `Tile.create` from the placeholder roster.
  - `test_one_box_per_bag_plus_new`.
  - `test_an_invalid_bag_cannot_be_marked_and_says_why`: the travel button is disabled, with tooltip `"Needs 7 more tiles to travel"`.
  - `test_an_invalid_travelling_bag_can_still_be_unmarked`: mark a bag at 12, take a copy out of the cabinet, and the box shows "Invalid" while its button "✈ Travelling" is enabled. Pressing it unmarks the bag.
  - `test_the_shelves_have_a_cell_per_clay_glaze_and_atmosphere`: `cell_count() == 18`.
  - `test_a_lustred_stack_sits_in_its_base_cell`.
  - `test_a_filter_fades_and_never_hides`: with `filter = &"flame"`, a Moss loam stack is visible with `modulate.a ≈ 0.2`, and a Cinder stack has `modulate.a ≈ 1.0`.
  - `test_choosing_bags_on_the_ring_opens_the_screen`, at realm level.
- [ ] **Step 2: Confirm they fail.** **Step 3: Implement it.** **Step 4: Confirm they pass.** **Step 5: Run `bash scripts/assign-uids.sh` and commit.** `git commit -m "feat: show bags as boxes and the cabinet as shelves"`

### Task 5: The open-bag split view, deletion and controller actions

**Files:**
- Create: `ui/cabinet/bag_rail.gd`, `ui/cabinet/bag_contents.gd`
- Modify: `ui/cabinet/cabinet_screen.gd`, `ui/cabinet/cabinet_shelves.gd`, `project.godot` (`bag_prev`, `bag_next`, `bag_travel`, `bag_remove`), `test/unit/test_project_settings.gd`
- Test: `test/unit/ui/cabinet/test_bag_editor.gd`

**Interfaces:**
- Produces:
  - `class_name BagRail extends VBoxContainer`, with `func select_next(step: int) -> void`, which wraps.
  - `class_name BagContents extends VBoxContainer`, with `func name_field() -> LineEdit`, `func delete_button() -> Button`, `func confirm_dialog() -> ConfirmationDialog` and `func lines() -> PackedStringArray`, the status, invalid and missing lines.
  - `CabinetScreen` handles `bag_prev`, `bag_next`, `bag_travel` and `bag_remove` while `page == &"bag"`.

- [ ] **Step 1: Write the failing tests.**
  - `test_clicking_a_shelf_stack_adds_a_copy`: emit `pressed` on `stack_control(tile)`, and `bag.listed_of(tile) == 1`.
  - `test_a_refused_stack_is_disabled_with_its_reason`: at the copy cap, the tooltip is `"Copy cap reached"`.
  - `test_minus_removes_a_copy`.
  - `test_renaming_on_submit`.
  - `test_a_short_bag_lists_what_is_missing`: `"Missing 1 × Cinder clay · Cobalt Indigo"`.
  - `test_delete_asks_first`: pressing **Delete bag** shows the dialog and leaves the bag in `cabinet.bags`. `confirmed` deletes it.
  - `test_deleting_the_open_bag_returns_to_the_boxes`: `page == &"bags"`.
  - `test_bag_next_switches_the_open_bag`: parse an `InputEventAction` `bag_next`.
  - `test_bag_travel_toggles_the_mark`.
  - Add the four bindings to `test_project_settings.gd`, keyboard keys only, matching how that file pins the others. Assert the joypad buttons separately in a new `test_bag_actions_have_controller_buttons`.
- [ ] **Step 2: Confirm they fail.** **Step 3: Implement it.** **Step 4: Confirm they pass**, and run the full `bash scripts/test.sh`. **Step 5: Commit.** `git commit -m "feat: edit, delete and switch bags in the split view"`
