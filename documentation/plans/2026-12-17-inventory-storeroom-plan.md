# Inventory and Storeroom Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Players hold their unplaced furniture and shrines in a **Storeroom**. They browse it in an **Inventory** menu that pins as a tray or a drawer, lift from it straight into the carry, and stow pieces back into it. Cancelled, stowed and displaced pieces return to it visibly.

**Architecture:**
- A `Storeroom` (`RefCounted`, owned by `Realm`, no autoload) counts unplaced pieces per `PieceDefinition`, with no capacity. Its starting set is an authored `StoreroomSet` `.tres`.
- Shrine capacity stays on `RealmState`, but now only limits how many shrines *stand*.
- The carry gains a third way out, `Carry.stow()`, which `Realm.stow()` gates.
- The UI lives in `ui/inventory/`, built in code like `FruitPicker`:
  - an `Inventory` coordinator node owns the HUD button;
  - the full `InventoryMenu` with its Storeroom tab;
  - a pinned `StoreroomTray` or `StoreroomDrawer`;
  - `PieceFlight` arcs that show a piece returning.

**Tech Stack:** Godot 4.7.2, GDScript, GUT 9.7.1.

**Spec:** the resolved tickets of [Map: the Inventory menu and its Storeroom](https://github.com/snackpackgames/cosmicparade/issues/324). Read their resolution comments:
- [#325 what the store holds](https://github.com/snackpackgames/cosmicparade/issues/325)
- [#326 how a piece goes back](https://github.com/snackpackgames/cosmicparade/issues/326)
- [#327 naming](https://github.com/snackpackgames/cosmicparade/issues/327)
- [#328 the prototyped menu](https://github.com/snackpackgames/cosmicparade/issues/328), whose prototype is on branch `research/328-inventory-storeroom-prototype`
- [#329 bindings and debug keys](https://github.com/snackpackgames/cosmicparade/issues/329)

Settled ADRs this must not re-decide: `adr/0016` (the carry verb and sticky orientation), `adr/0018` (the board never asks what stands on it), `adr/0019` (nothing draws outside its own node), `adr/0020` and `adr/0026` (the Cabinet as the precedent store).

## Global Constraints

- **Names:**
  - `Storeroom` and `Realm.storeroom` for the store; **Inventory** for the menu.
  - Never "stock" for this store. That word is `MaterialStock`, `FruitStock` and `SpiritStock`.
  - `Realm.lift_from_inventory` keeps its name.
- **Placeholder set:** Mushroom Stool ×3, Fern Bench ×3, Standing Stone ×3, Shrine (`plain_shrine.tres`) ×2. The Altar is never in it. Debug refill (`0`) **resets** each listed count to its set amount and leaves board pieces alone.
- **No capacity on the Storeroom.** Adding never fails.
- **Shrine capacity** limits shrines *standing on the board*. A Swell that raises capacity by N also adds N plain shrines to the Storeroom.
- **Lift refusals,** in order, with the exact copy:
  - count 0 → `"None left"`;
  - a definition with a vessel while `standing >= capacity` → `"Shrine capacity full (%d/%d)" % [standing, capacity]`.

  A refused lift does nothing.
- **Shrine entries** show `"%d/%d standing" % [standing, capacity]`. Ask the definition's `vessel` spec, never its class (`adr/0018`).
- **Stow** applies only to a held `BoardPiece` whose definition the Storeroom `holds()`. It does nothing for a wing, the Mooring pier and fixture, and the Altar.
- **Offerings:** a shrine with an offering that enters the Storeroom, whether stowed or displaced, gives its offering back through `FruitStock.give_back(fruit, parades_left)`.
- **Bindings:**
  - `realm_inventory` on `I` and `JOY_BUTTON_Y`;
  - `realm_stow` on `F` and `JOY_BUTTON_X`;
  - keyboard `X` stays `realm_toggle_walls`;
  - the pinned tray and drawer get no action, and their buttons use `focus_mode = FOCUS_NONE`.
- **Retired:** `debug_lift_furniture` (`4`), `debug_lift_shrine` (`6`), `debug_lift_stone` (`9`), `Realm.lift_from_stock`, `Realm.DEBUG_PIECE` and `Realm.STANDING_STONE`. Keys 4, 6 and 9 are left unbound, and the other debug keys keep their numbers.
- **Look:** placeholder only. Copy and layout follow #328, not an art direction.
- **Project conventions:**
  - Every new script declares a `class_name`. Run `bash scripts/import.sh` after adding one.
  - Hand-written `.tscn` and `.tres` files get uids from `bash scripts/assign-uids.sh`. Commit the `.uid` sidecars.
  - `bash scripts/lint.sh` must pass (line length 100).
  - Use full `snake_case` names.

## Review Focus

1. **Cancel inside the open menu during a carry** closes the menu only. The piece stays in hand, so `realm_cancel` must not also reach the carry. Pinned in Task 7.
2. **Place pressed while the menu is open mid-carry** (gamepad A, or a click behind the menu) must not place the carried piece, because the menu is modal. Pinned in Task 7.
3. **A swap whose new lift is refused after the cancel.** For example, a board shrine is in hand at full capacity and the player picks a Storeroom shrine. A swap is literally cancel, then lift: the board shrine goes home, the refused lift does nothing, and the hand ends empty. Nothing is lost or conjured. Pinned in Task 7.
4. **Lifting the last copy and then cancelling** takes the count 0 → 1. The menu card and the tray slot un-dim without reopening, because they refresh on `Storeroom.changed`. Pinned in Tasks 6 and 9.
5. **A click on a tray slot or drawer row during a carry** must not also reach the realm's `_unhandled_input` as a place. The slots are `Button`s, which consume the click. Pinned in Task 11.

---

## Phase 1: The Storeroom and its realm wiring

### Task 1: `Storeroom` and its authored set

**Files:**
- Create: `realm/storeroom.gd`, `realm/storeroom_set.gd`, `data/realm/storeroom_set/placeholder.tres`
- Test: `test/unit/realm/test_storeroom.gd`, `test/unit/realm/test_storeroom_set.gd`

**Interfaces:**
- Produces:
  - `class_name StoreroomSet extends GameData`, with `@export var pieces: Array[PieceDefinition] = []` and `@export var amounts: Array[int] = []`. The two arrays are parallel and in display order.
  - `class_name Storeroom extends RefCounted`:
    - `signal changed`
    - `static func starting(set: StoreroomSet) -> Storeroom`
    - `func count(definition: PieceDefinition) -> int`: 0 for an unknown definition.
    - `func holds(definition: PieceDefinition) -> bool`: whether the store keeps this definition at all. True once it is listed by a set or has been added.
    - `func add(definition: PieceDefinition, amount: int = 1) -> void`
    - `func take(definition: PieceDefinition) -> bool`: false, with no change, at 0.
    - `func total() -> int`
    - `func entries() -> Array[PieceDefinition]`: a copy, in order of first listing.
    - `func refill(set: StoreroomSet) -> void`: each listed definition goes to its amount, and the rest are untouched.
  - `changed` fires once per successful `add`, `take` or `refill`. It never fires on a refused `take`.

- [ ] **Step 1: Write the failing tests.**
  - In `test_storeroom.gd`, build a set in code from `mushroom_stool.tres` ×3 and `fern_bench.tres` ×1:
    - `test_starting_counts_each_listed_piece`: `count(stool) == 3`, `count(bench) == 1` and `total() == 4`.
    - `test_take_removes_one_and_refuses_at_zero`: two `take(bench)` calls return `true` then `false`, and `count(bench) == 0`.
    - `test_add_has_no_capacity`: `add(stool, 100)` makes `count(stool) == 103`.
    - `test_an_unlisted_piece_is_not_held_until_added`: `holds(altar.tres)` is false. After `add(altar)` it is true and `entries().back() == altar`.
    - `test_refill_resets_listed_counts_only`: take 2 stools and add a standing stone. After `refill(set)`, `count(stool) == 3` and `count(stone) == 1`.
    - `test_changed_fires_on_change_but_not_on_refusal`: `watch_signals`, then empty the benches. A further refused `take` leaves `get_signal_emit_count(store, "changed")` unchanged.
    - `test_entries_is_a_copy`: clearing the returned array leaves `entries().size() == 2`.
  - In `test_storeroom_set.gd`, load `res://data/realm/storeroom_set/placeholder.tres`:
    - `test_the_placeholder_set_is_three_of_each_furniture_piece_and_two_shrines`: `pieces` equals the four loaded definitions in the order stool, bench, stone, shrine. `amounts == [3, 3, 3, 2]`.
    - `test_the_altar_is_never_in_the_set`: `pieces` does not contain `altar.tres`.

- [ ] **Step 2: Run them and expect a failure.** Run `bash scripts/test.sh realm/test_storeroom.gd` and `bash scripts/test.sh realm/test_storeroom_set.gd`. Expect parse errors: `Storeroom` and `StoreroomSet` are unknown.

- [ ] **Step 3: Implement.**
  - Store counts in `Dictionary[PieceDefinition, int]`, plus an `Array[PieceDefinition]` order, as `FruitStock` does.
  - Write `placeholder.tres` by hand, following `data/realm/shrine/plain_shrine.tres` for the header style.
  - Run `bash scripts/import.sh` and `bash scripts/assign-uids.sh`.

- [ ] **Step 4: Run the tests again.** Both files should pass.

- [ ] **Step 5: Commit.** Message: `feat: add the Storeroom and its placeholder set`.

### Task 2: Shrine capacity limits standing shrines

**Files:**
- Modify: `realm/board/realm_state.gd` (`shrines_in_stock`, ~L85-88, and the `shrine_capacity` doc, ~L14)
- Modify: `realm/realm.gd:271` (`lift_from_stock` reads `state.shrine_room()` in place of `shrines_in_stock()`, until Task 3 deletes it)
- Test: `test/unit/realm/board/test_realm_state.gd`, `test/unit/common/carry/test_carry.gd:199`, `test/unit/realm/test_realm.gd` L322-369 (the `shrines_in_stock()` assertions become `shrine_room()`, same numbers)

**Interfaces:**
- Produces:
  - `func shrines_standing() -> int`: `vessel_placements().size()`.
  - `func shrine_room() -> int`: `shrine_capacity - shrines_standing()`.
  - `shrines_in_stock()` is removed.

- [ ] **Step 1: Rewrite the tests that used `shrines_in_stock()`.** These are `test_realm_state.gd` L144-176 and L281-285, and `test_carry.gd:199`. Assert `shrine_room()` with the same numbers they had. Rename `test_a_new_realm_holds_two_shrines_in_stock` to `test_a_new_realm_has_room_for_two_shrines`. Add `test_shrines_standing_counts_placed_vessels`: place one shrine, and `shrines_standing() == 1` and `shrine_room() == 1`.
- [ ] **Step 2: Run the tests and expect a failure.** Run `bash scripts/test.sh realm/board/test_realm_state.gd`. Expect it to fail because `shrine_room` doesn't exist yet.
- [ ] **Step 3: Implement the two functions, delete `shrines_in_stock` and repoint `realm.gd:271`.** Make the `shrine_capacity` doc say that capacity limits how many shrines stand, and that the shrines owned are counted in the Storeroom.
- [ ] **Step 4: Run everything.** Run `bash scripts/test.sh` and `bash scripts/lint.sh`. Both should pass.
- [ ] **Step 5: Commit.** Message: `refactor: shrine capacity limits standing shrines, not owned ones`.

### Task 3: The realm lifts from the Storeroom and returns to it

**Files:**
- Modify: `realm/realm.gd`:
  - the constants near L40
  - `var` declarations near L100
  - `lift_from_inventory` (L252) and `lift_from_stock` (L268-273)
  - `take_ring` (~L360)
  - `refill_stock` (~L414)
  - `_on_placed` (~L800) and `_on_cancelled` (~L840)
- Modify: `realm/realm_debug_actions.gd` (`debug_lift_shrine` → `_realm.lift_from_inventory(Realm.STOCK_SHRINE)`)
- Test: `test/unit/realm/test_realm_storeroom.gd` (new), `test/unit/realm/test_realm.gd` (L313-369), `test/unit/ui/spirit_roster/test_spirit_roster_screen.gd:141`

**Interfaces:**
- Consumes: `Storeroom` and `StoreroomSet` (Task 1); `RealmState.shrine_room()` and `shrines_standing()` (Task 2).
- Produces, on `Realm`:
  - `const STOREROOM_SET := preload("res://data/realm/storeroom_set/placeholder.tres")`
  - `const NONE_LEFT := "None left"`, `const SHRINE_CAPACITY_FULL := "Shrine capacity full (%d/%d)"` and `const SHRINES_STANDING := "%d/%d standing"`
  - `var storeroom := Storeroom.starting(STOREROOM_SET)`
  - `func lift_refusal(definition: PieceDefinition) -> String`: `""` when it may be lifted. It doesn't consider whether a carry is under way.
  - `func standing_text(definition: PieceDefinition) -> String`: `""` unless `definition.vessel != null`.
  - `func lift_from_inventory(definition: PieceDefinition) -> bool`: false when carrying or refused. Otherwise it takes one from the Storeroom, then lifts as today.
  - `signal piece_returned(piece: PieceDefinition)`: unchanged, now emitted *after* the Storeroom has counted the piece.
  - Private `func _return_to_storeroom(piece: BoardPiece) -> void`. It gives a held offering back to `fruit_stock`, calls `storeroom.add(piece.definition)` and emits `piece_returned`. It does not free the node. Task 5 and Task 12 extend it.
  - `lift_from_stock` is removed.

- [ ] **Step 1: Write the failing tests** in `test_realm_storeroom.gd`. Build the realm as `test_realm.gd`'s `_realm()` does, and use `_place` as `test_realm.gd` defines it.
  - `test_a_new_realm_holds_the_placeholder_set`: `realm.storeroom.count(stool) == 3` and `count(shrine) == 2`.
  - `test_lifting_takes_one_and_cancelling_puts_it_back`: after a lift, `count(stool) == 2`. After `carry.cancel()`, `count(stool) == 3`.
  - `test_placing_keeps_it_taken`: lift, `carry.aim(Vector2i(2, 0))`, `assert_true(carry.place())`, and `count(stool) == 2`.
  - `test_a_piece_at_zero_is_refused`:
    - Take all three stools with `storeroom.take`.
    - `lift_refusal(stool) == Realm.NONE_LEFT`.
    - `assert_false(realm.lift_from_inventory(stool))`, and the carry is not carrying.
  - `test_a_shrine_at_full_capacity_is_refused`:
    - `_place` two shrines.
    - `lift_refusal(shrine) == "Shrine capacity full (2/2)"`.
    - `lift_from_inventory(shrine)` returns false, and `count(shrine) == 2`.
  - `test_standing_text_is_for_vessels_only`: `standing_text(stool) == ""` and `standing_text(shrine) == "0/2 standing"`.
  - `test_a_ring_swell_grants_the_shrines_its_capacity_adds`:
    - `realm.balance.grant(100)`, then `realm.take_ring()`.
    - `realm.state.shrine_capacity == 3` and `count(shrine) == 3`.
  - `test_refill_resets_the_storeroom`: take 2 stools, call `realm.refill_stock()`, and `count(stool) == 3`.
  - `test_a_displaced_piece_returns_to_the_storeroom`: copy `test_realm.gd`'s straddler setup (L290-304), then `count(bench) == 4` after the place. A shrine is a single hex and can never straddle a seam, so the offering give-back is tested through stow in Task 5.
- [ ] **Step 2: Run them and expect failures.** Run `bash scripts/test.sh realm/test_realm_storeroom.gd`.
- [ ] **Step 3: Implement.**
  - `lift_from_inventory`: refuse first, then `storeroom.take`, then the existing body.
  - `_on_cancelled`: call `storeroom.add(returned)` before emitting `piece_returned`.
  - `_on_placed`: call `_return_to_storeroom(piece)` for each displaced piece, then `queue_free` it.
  - `take_ring`: read `swell.next_tier()` before buying. When hexes arrived and its `shrine_capacity_delta > 0`, call `storeroom.add(STOCK_SHRINE, delta)`.
  - `refill_stock`: add `storeroom.refill(STOREROOM_SET)`.
  - Delete `lift_from_stock`.
  - Update the header doc's list of seams.
- [ ] **Step 4: Migrate the existing tests.**
  - `test_realm.gd` L313-369: replace `realm.lift_from_stock()` with `realm.lift_from_inventory(Realm.STOCK_SHRINE)`, and, where a test is about how many shrines the player owns, change the `shrine_room()` assertions Task 2 left into `realm.storeroom.count(Realm.STOCK_SHRINE)`. Keep `shrine_room()` where the test is about capacity.
  - `test_lifting_from_an_empty_stock_does_nothing` becomes `test_lifting_a_shrine_at_full_capacity_does_nothing`.
  - `test_there_is_no_way_to_stow_the_altar` asserts the Storeroom's shrine count before and after.
  - `test_spirit_roster_screen.gd:141`: change it the same way.
  - Run the whole suite. A test that lifts one definition more times than the placeholder set holds, without returning it, must seed its own copies with `realm.storeroom.add(definition, n)`. Do not raise the placeholder amounts.
- [ ] **Step 5: Run everything.** Run `bash scripts/test.sh` and `bash scripts/lint.sh`. Both should pass.
- [ ] **Step 6: Commit.** Message: `feat: the realm lifts from and returns to the Storeroom`.

---

## Phase 2: Stow

### Task 4: `Carry.stow`, the third way out

**Files:**
- Modify: `common/carry/carry.gd`
- Test: `test/unit/common/carry/test_carry.gd`

**Interfaces:**
- Produces:
  - `signal stowed`
  - `func stow() -> bool`: false when not carrying. Otherwise it clears the carry *without* calling `carriable.commit` or `carriable.restore`, emits `stowed` and returns true.
  - It does not set the sticky orientation, because only a place sets it.
  - The class doc names three ways out: place, cancel and stow.

- [ ] **Step 1: Write the failing tests.** Use the carriable fixtures `test_carry.gd` already uses.
  - `test_stow_ends_the_carry_without_commit_or_restore`:
    - `watch_signals(carriable)`, lift, `assert_true(carry.stow())`.
    - `assert_false(carry.is_carrying())`.
    - `committed` and `restored` were not emitted, and `stowed` was emitted on the carry.
  - `test_stow_does_nothing_when_idle`: `assert_false(carry.stow())`.
  - `test_stow_leaves_the_sticky_orientation_alone`:
    - Place once at orientation 2.
    - Lift with -1, rotate once, and stow.
    - The next lift with -1 has `orientation == 2`.
- [ ] **Step 2: Run them and expect failures.** Run `bash scripts/test.sh common/carry/test_carry.gd`.
- [ ] **Step 3: Implement `stow` with `_clear()`.**
- [ ] **Step 4: Run the tests again.** `common/carry/test_carry.gd` should pass.
- [ ] **Step 5: Commit.** Message: `feat: stow is a third way out of a carry`.

### Task 5: `Realm.stow` and the `realm_stow` action

**Files:**
- Modify: `realm/realm.gd`: the vars, `lift_from_inventory`, `lift_under_cursor`, `_ready` (connect `carry.stowed`), `_unhandled_input`, `_on_carry_ended` and `_return_to_storeroom`.
- Modify: `project.godot`, adding the `realm_stow` input.
- Test: `test/unit/realm/test_realm_stow.gd` (new), `test/unit/test_project_settings.gd`

**Interfaces:**
- Consumes: `Carry.stow()` and `stowed` (Task 4); `storeroom.holds()` and `_return_to_storeroom` (Tasks 1 and 3).
- Produces:
  - `var _held_piece: BoardPiece`: set by `lift_from_inventory` and `lift_under_cursor`, and cleared in `_on_carry_ended`. It stays null for a wing and the Mooring.
  - `func stow() -> bool`: false unless `_held_piece != null and storeroom.holds(_held_piece.definition)`. When it applies, it calls `carry.stow()`.
  - On `stowed`, the realm takes the piece, runs `_on_carry_ended()`, then `_return_to_storeroom(piece)`, then `piece.queue_free()`.
  - InputMap action `realm_stow`: `KEY_F` (physical) and `JOY_BUTTON_X`.

- [ ] **Step 1: Write the failing tests** in `test_realm_stow.gd`:
  - `test_stowing_a_placed_piece_takes_it_off_the_board_into_the_storeroom`:
    - `_place` a stool at `(2, 0)`, aim there, and `lift_under_cursor()`.
    - `assert_true(realm.stow())`.
    - `state.occupant_at(Vector2i(2, 0)) == null` and `storeroom.count(stool) == 4`.
    - After `await wait_process_frames(1)`, the piece node is freed.
  - `test_stowing_a_piece_from_the_storeroom_is_the_same_as_cancelling`: lift a stool from inventory, then `stow()`, and `count(stool) == 3`.
  - `test_stowing_a_fed_shrine_gives_its_offering_back`: place a shrine, `offer` a moss plum, lift it, and `stow()`. The whole moss plums are restored, and `count(shrine) == 3`.
  - `test_the_altar_cannot_be_stowed`:
    - Aim at `Vector2i.ZERO`, `lift_under_cursor()`.
    - `assert_false(realm.stow())`, and the carry is still carrying.
    - Then `carry.cancel()`.
  - `test_a_wing_cannot_be_stowed`: use the `_wing_on_the_board` setup from `test_realm.gd`. `lift_wing_under_cursor()`, `assert_false(realm.stow())`, and the carry is still carrying.
  - `test_the_stow_key_stows`: press an `InputEventAction` `realm_stow` through `realm._unhandled_input`, as `test_realm_pieces.gd` L220 does for a debug action. The stool count is restored.
  - In `test_project_settings.gd`, add `EXPECTED_STOW := {"key": KEY_F, "button": JOY_BUTTON_X}` and `test_stow_is_on_f_and_gamepad_x`. Assert both bindings the way the roster test does. Also assert `realm_toggle_walls` still answers to `KEY_X`.
- [ ] **Step 2: Run them and expect failures.** Run `bash scripts/test.sh realm/test_realm_stow.gd` and `bash scripts/test.sh test_project_settings.gd`.
- [ ] **Step 3: Implement.** Add `realm_stow` to `project.godot` beside `realm_rotate`, copying its event shapes. In `_unhandled_input`, place the `realm_stow` branch after `realm_cancel`.
- [ ] **Step 4: Run everything.** Run `bash scripts/test.sh` and `bash scripts/lint.sh`. Both should pass.
- [ ] **Step 5: Commit.** Message: `feat: stow a carried piece into the Storeroom on F / gamepad X`.

---

## Phase 3: The Inventory's full menu

### Task 6: `FootprintGlyph` and `InventoryMenu`

**Files:**
- Create: `ui/inventory/footprint_glyph.gd`, `ui/inventory/inventory_menu.gd`, `ui/inventory/inventory_menu.tscn`
- Test: `test/unit/ui/inventory/test_footprint_glyph.gd`, `test/unit/ui/inventory/test_inventory_menu.gd`

**Interfaces:**
- Consumes: `Storeroom` (Task 1).
- Produces:
  - `class_name FootprintGlyph extends Control`. It draws its own small hexes in `_draw` (`adr/0019`).
    - `func show_piece(definition: PieceDefinition) -> void`: uses `definition.carriable.shape`, or `Footprint.Shape.SINGLE` when there is no carriable.
    - `func hex_count() -> int`
  - `class_name InventoryMenu extends Control`: a full-rect modal built in `_ready` like `FruitPicker`.
    - `signal lift_requested(definition: PieceDefinition)` and `signal closed`.
    - `const TABS := ["Storeroom", "Cabinet · later", "Pantry · later"]`. Only Storeroom is enabled.
    - `const LIFT := "Lift"` and `const DIMMED := 0.45`.
    - `func open(storeroom: Storeroom, refusal: Callable, standing: Callable) -> void`. `refusal` and `standing` each take a `PieceDefinition` and return a `String`.
    - `func close() -> void`, `func is_open() -> bool` and `func refresh() -> void`.
    - `func card_for(definition: PieceDefinition) -> Button`
    - `func select(definition: PieceDefinition) -> void`: the first entry is selected on open.
    - `func lift_button() -> Button`
    - `func detail_lines() -> Array[String]`: the name, then each `criterion.describe()` of `definition.carriable.criteria`, then the standing text if not empty, then the refusal if not empty.
    - `func tab_buttons() -> Array[Button]`
  - Card text is `"%s ×%d" % [piece_name, count]`, plus `"\n" + refusal` when refused. A refused card stays enabled so its detail can be read, but has `modulate.a = DIMMED`. The Lift button is disabled with `tooltip_text = refusal`.
  - When open, `_input` closes the menu and calls `set_input_as_handled()` on `ui_cancel`, `realm_cancel` or `realm_inventory`.
  - The menu reconnects to `storeroom.changed` → `refresh()` while open.

- [ ] **Step 1: Write the failing tests.**
  - Glyph: `test_a_bench_draws_three_hexes` (`hex_count() == 3`) and `test_a_piece_with_no_carriable_draws_one`.
  - Menu: use a fresh `Storeroom.starting(load(placeholder))`, `refusal = func(d): return "None left" if store.count(d) == 0 else ""` and `standing = func(_d): return ""`.
    - `test_open_lists_every_entry_with_its_count`: `card_for(stool).text` begins `"Mushroom Stool ×3"`.
    - `test_only_the_storeroom_tab_is_enabled`: `tab_buttons()` has 3 entries, and only `[0]` is enabled.
    - `test_detail_lists_the_criteria`: select the bench. `detail_lines()` contains each `describe()` of the bench's criteria.
    - `test_lift_emits_the_selected_definition`: `watch_signals`, select the bench, `lift_button().pressed.emit()`, and `lift_requested` was emitted with `[bench]`.
    - `test_an_entry_at_zero_stays_listed_and_dimmed`: take 3 stools, then `open`. The card exists, its `modulate.a == DIMMED`, and after `select(stool)` the Lift button is disabled with `tooltip_text == "None left"`.
    - `test_the_card_undims_when_the_count_returns` (Review Focus 4): open with the stools at 0, `store.add(stool)`, and the card is no longer dimmed.
    - `test_cancel_closes_and_is_handled`: open, press an `InputEventAction` `realm_cancel` through `_input`, `is_open()` is false, and `closed` was emitted.
- [ ] **Step 2: Run them and expect failures.** Run `bash scripts/test.sh ui/inventory`.
- [ ] **Step 3: Implement.** The layout copies the prototype's variant A (`test/prototypes/328-inventory-storeroom/variant_a.gd` on the research branch): a tab row, a card grid (`GridContainer`, 4 columns) and a detail pane with a glyph, lines and a Lift button. The `.tscn` is a full-rect `Control` with the script, like `fruit_picker.tscn`. Run `import.sh` and `assign-uids.sh`.
- [ ] **Step 4: Run the tests again.** `ui/inventory` should pass.
- [ ] **Step 5: Commit.** Message: `feat: the Inventory menu with its Storeroom tab`.

### Task 7: The `Inventory` node, its HUD button and the `realm_inventory` action

**Files:**
- Create: `ui/inventory/inventory.gd`, `ui/inventory/inventory.tscn`
- Modify: `realm/realm.tscn` (add `Inventory` under `HUD` before `FlightLayer`, `unique_name_in_owner`), `realm/realm.gd`, `project.godot`
- Test: `test/unit/ui/inventory/test_inventory.gd`, `test/unit/realm/test_realm_inventory.gd`, `test/unit/test_project_settings.gd`

**Interfaces:**
- Consumes: `InventoryMenu` (Task 6); `Realm.lift_refusal`, `standing_text` and `lift_from_inventory` (Task 3).
- Produces:
  - `class_name Inventory extends Control`: full rect with `MOUSE_FILTER_IGNORE`. It owns:
    - a `Button` HUD button, top right below the Spirits button: `offset_top = 100`, `offset_bottom = 132`, the same horizontal offsets as `SpiritsButton`, and `focus_mode = FOCUS_NONE`;
    - its `InventoryMenu`.
  - `signal lift_requested(definition: PieceDefinition)`: emitted after the menu has closed.
  - `const BUTTON_TEXT := "Inventory · %d"`, which shows `storeroom.total()`.
  - `func bind(storeroom: Storeroom, refusal: Callable, standing: Callable) -> void`
  - `func open_menu() -> void`, `func close_menu() -> void`, `func toggle_menu() -> void` and `func is_menu_open() -> bool`
  - `func hud_button() -> Button` and `func menu() -> InventoryMenu`
  - On `Realm`:
    - `@onready var inventory: Inventory = %Inventory`
    - `func pick_from_inventory(definition: PieceDefinition) -> bool`: cancels any carry, then returns `lift_from_inventory(definition)`. That is the whole swap, with no special case.
    - `is_modal_open()` includes `inventory.is_menu_open()`.
    - `_unhandled_input` opens the menu on `realm_inventory`, *including mid-carry*. It sits beside `realm_roster`, which stays refused mid-carry.
  - InputMap action `realm_inventory`: `KEY_I` (physical) and `JOY_BUTTON_Y`.

- [ ] **Step 1: Write the failing tests.**
  - `test_inventory.gd`:
    - `test_the_hud_button_counts_the_storeroom`: after `bind`, `hud_button().text == "Inventory · 11"`.
    - `test_the_hud_button_opens_the_menu`: emitting `hud_button().pressed` makes `is_menu_open()` true.
    - `test_a_lift_closes_the_menu_then_asks`: `lift_requested` is emitted with the definition, and `is_menu_open()` is false.
  - `test_realm_inventory.gd`:
    - `test_the_inventory_key_opens_the_menu_mid_carry`: lift a stool, press `realm_inventory` through `_unhandled_input`, and `inventory.is_menu_open()` is true while `carry.is_carrying()` stays true.
    - `test_cancel_in_the_menu_keeps_the_carry` (Review Focus 1): lift, then open the menu. Send `realm_cancel` with `Input.parse_input_event` and `await wait_process_frames(2)`. The menu is closed, the carry is still carrying, and `count(stool) == 2`.
    - `test_place_is_ignored_while_the_menu_is_open` (Review Focus 2): lift, open the menu, and press `realm_lift_or_place` through `realm._unhandled_input`. The carry is still carrying.
    - `test_picking_lifts_from_the_storeroom`: `pick_from_inventory(bench)` makes the carry carry, and `count(bench) == 2`.
    - `test_picking_while_carrying_swaps`: lift a stool, then `pick_from_inventory(bench)`. `count(stool) == 3` and `count(bench) == 2`.
    - `test_a_refused_swap_leaves_the_hand_empty` (Review Focus 3):
      - `_place` two shrines, aim at one, `lift_under_cursor()`.
      - `pick_from_inventory(Realm.STOCK_SHRINE)` returns false.
      - The carry is not carrying, `state.shrines_standing() == 2` (the lifted one went home), and `count(shrine) == 2`.
  - `test_project_settings.gd`: `test_inventory_is_on_i_and_gamepad_y`.
- [ ] **Step 2: Run them and expect failures.** Run `bash scripts/test.sh ui/inventory/test_inventory.gd` and `bash scripts/test.sh realm/test_realm_inventory.gd`.
- [ ] **Step 3: Implement.**
  - In `_ready`, the realm calls `inventory.bind(storeroom, lift_refusal, standing_text)` and connects `inventory.lift_requested` to `pick_from_inventory`.
  - `Inventory` refreshes its button text on `storeroom.changed`.
  - Add `realm_inventory` to `project.godot` beside `realm_roster`.
  - Run `assign-uids.sh` for `inventory.tscn`.
- [ ] **Step 4: Run everything.** Run `bash scripts/test.sh` and `bash scripts/lint.sh`. Both should pass.
- [ ] **Step 5: Commit.** Message: `feat: open the Inventory on I / gamepad Y and lift from it`.

### Task 8: Retire the debug lift keys

**Files:**
- Modify: `realm/realm_debug_actions.gd` (`ALL`, `match`, the key-order doc), `realm/realm.gd` (the header doc L10-28, `DEBUG_PIECE`, `STANDING_STONE`), `project.godot` (remove `debug_lift_furniture`, `debug_lift_shrine` and `debug_lift_stone`)
- Test: `test/unit/test_project_settings.gd` (`EXPECTED_DEBUG_ACTIONS`), `test/unit/realm/test_realm_mooring.gd:119`, `test/unit/realm/test_realm_pieces.gd` (L220, the standing-stone key test)

**Interfaces:**
- Produces:
  - `RealmDebugActions.ALL` has 10 actions. The debug menu shows 10 buttons, and `test_debug_menu.gd:58` already compares against `ALL.size()`.
  - `Realm.DEBUG_PIECE` and `Realm.STANDING_STONE` no longer exist. `STOCK_SHRINE` stays, because the Swell's shrine grant uses it.

- [ ] **Step 1: Change the tests.**
  - Remove the three rows from `EXPECTED_DEBUG_ACTIONS`.
  - Add `test_the_retired_debug_lift_actions_are_gone`: `InputMap.has_action` is false for all three.
  - Delete `test_debug_lift_stone_lifts_a_standing_stone`.
  - In `test_realm_mooring.gd:119`, use `realm.lift_from_inventory(preload("res://data/realm/furniture/mushroom_stool.tres"))`.
- [ ] **Step 2: Run the tests and expect a failure.** Run `bash scripts/test.sh test_project_settings.gd`. Expect `test_the_retired_debug_lift_actions_are_gone` to fail.
- [ ] **Step 3: Implement the removals.** Rewrite the realm header's debug-key list so it no longer mentions `4`, `6` or `9`, and so it names `lift_from_inventory` as the Inventory's entry point, not a debug seam.
- [ ] **Step 4: Run everything.** Run `bash scripts/test.sh` and `bash scripts/lint.sh`. Both should pass.
- [ ] **Step 5: Commit.** Message: `chore: retire the debug lift keys now the Storeroom lifts`.

---

## Phase 4: The pinned tray and drawer

### Task 9: `StoreroomTray`

**Files:**
- Create: `ui/inventory/storeroom_tray.gd`
- Test: `test/unit/ui/inventory/test_storeroom_tray.gd`

**Interfaces:**
- Consumes: `FootprintGlyph` (Task 6) and `Storeroom` (Task 1).
- Produces: `class_name StoreroomTray extends PanelContainer`, anchored bottom-centre, with `MOUSE_FILTER_STOP`.
  - Signals: `slot_pressed(definition: PieceDefinition)`, `full_menu_requested` and `minimize_requested`.
  - `const FULL_MENU := "Full menu"` and `const MINIMIZE := "Minimize"`.
  - `func show_entries(storeroom: Storeroom, refusal: Callable, standing: Callable) -> void`: it re-renders on `storeroom.changed` until called again.
  - `func slot_for(definition: PieceDefinition) -> Button`, `func full_menu_button() -> Button` and `func minimize_button() -> Button`.
  - Each slot is a `Button` with `focus_mode = FOCUS_NONE`. It holds a `FootprintGlyph` and a count badge with the text `"×%d"`.
  - A slot's `tooltip_text` is the hover card: the name, the criteria lines, the standing text and the refusal, joined by newlines and skipping empties.
  - A refused slot is dimmed (`modulate.a = InventoryMenu.DIMMED`) and `disabled`.

- [ ] **Step 1: Write the failing tests.**
  - `test_one_slot_per_entry_with_its_count`: four slots, and the stool slot's badge reads `"×3"`.
  - `test_a_slot_asks_for_its_piece`: `slot_pressed` is emitted with `[bench]`.
  - `test_a_refused_slot_is_dimmed_and_disabled`.
  - `test_the_slot_follows_the_count` (Review Focus 4): `take` the last stool and the slot is disabled; `add` it back and the slot is enabled.
  - `test_slots_take_no_focus`: `focus_mode == Control.FOCUS_NONE`.
- [ ] **Step 2: Run them and expect failures.** Run `bash scripts/test.sh ui/inventory/test_storeroom_tray.gd`.
- [ ] **Step 3: Implement.** Follow the layout of the prototype's `variant_b.gd`.
- [ ] **Step 4: Run the tests again.** `test_storeroom_tray.gd` should pass.
- [ ] **Step 5: Commit.** Message: `feat: the Storeroom tray`.

### Task 10: `StoreroomDrawer`, which folds to a rail during a carry

**Files:**
- Create: `ui/inventory/storeroom_drawer.gd`
- Test: `test/unit/ui/inventory/test_storeroom_drawer.gd`

**Interfaces:**
- Consumes: the same as Task 9.
- Produces: `class_name StoreroomDrawer extends PanelContainer`, anchored to the right edge below the HUD buttons, with `MOUSE_FILTER_STOP`.
  - The same three signals as `StoreroomTray`, and the same `show_entries`, `full_menu_button()` and `minimize_button()`.
  - `func row_for(definition: PieceDefinition) -> Button`: a lift button reading `"%s ×%d"`, with `focus_mode = FOCUS_NONE`.
  - `func expand(definition: PieceDefinition) -> void` and `func expanded_lines(definition: PieceDefinition) -> Array[String]`. An expanded row shows the criteria lines, the standing text and the refusal. Each row has a toggle that expands it.
  - `func set_carrying(carrying: bool, piece_name: String) -> void`. While `carrying` is true, the drawer shows only the rail:
    - `"Carrying %s" % piece_name`, with this line omitted when `piece_name` is empty;
    - `const RAIL_HINT := "Place · Stow · Cancel · Turn"`;
    - one chip per entry, `"%s ×%d"`.
  - `func is_rail() -> bool`

- [ ] **Step 1: Write the failing tests.**
  - `test_one_row_per_entry`: four rows, and the bench row reads `"Fern Bench ×3"`.
  - `test_expanding_a_row_shows_its_criteria`
  - `test_carrying_folds_to_a_rail_naming_the_piece`: `set_carrying(true, "Fern Bench")` makes `is_rail()` true, and the rail text contains `"Carrying Fern Bench"` and `RAIL_HINT`.
  - `test_a_carry_with_no_piece_name_shows_no_name_line`
  - `test_ending_the_carry_unfolds`
  - `test_refused_rows_are_dimmed_and_disabled`
- [ ] **Step 2: Run them and expect failures.** Run `bash scripts/test.sh ui/inventory/test_storeroom_drawer.gd`.
- [ ] **Step 3: Implement.** Follow the prototype's `variant_c.gd`.
- [ ] **Step 4: Run the tests again.** `test_storeroom_drawer.gd` should pass.
- [ ] **Step 5: Commit.** Message: `feat: the Storeroom drawer and its carry rail`.

### Task 11: Pinning, minimizing and the realm's carry signals

**Files:**
- Modify: `ui/inventory/inventory.gd`, `ui/inventory/inventory_menu.gd` (the pin buttons), `realm/realm.gd` (`_on_lifted`, `_on_carry_ended`)
- Test: `test/unit/ui/inventory/test_inventory.gd`, `test/unit/ui/inventory/test_inventory_menu.gd`, `test/unit/realm/test_realm_inventory.gd`

**Interfaces:**
- Consumes: `StoreroomTray` (Task 9), `StoreroomDrawer` (Task 10) and `Inventory` (Task 7).
- Produces:
  - On `InventoryMenu`:
    - `signal pin_requested(kind: StringName)`
    - `func pin_tray_button() -> Button` and `func pin_drawer_button() -> Button`, with the text `"Pin as tray"` and `"Pin as drawer"`.
  - On `Inventory`:
    - `const TRAY := &"tray"`, `const DRAWER := &"drawer"` and `const NONE := &""`
    - `var pinned: StringName = TRAY`: a new player starts with the tray pinned. The choice is not saved, because saving is out of scope.
    - `func pin(kind: StringName) -> void`: it also closes the menu.
    - `func minimize() -> void`: sets `pinned = NONE`. Only the HUD button is left.
    - `func tray() -> StoreroomTray` and `func drawer() -> StoreroomDrawer`
    - `func set_carrying(carrying: bool, piece_name: String) -> void`: forwards to the drawer. The tray ignores it, because it stays open during a carry.
    - Shell visibility: the pinned shell is visible exactly when the menu is closed. Closing the menu, or lifting from it, shows the pinned shell again. The shells' `slot_pressed` goes out as `lift_requested`. `full_menu_requested` calls `open_menu`, and `minimize_requested` calls `minimize`.
  - The realm calls `inventory.set_carrying(true, _held_piece.definition.piece_name if _held_piece else "")` on lift, and `set_carrying(false, "")` in `_on_carry_ended`.

- [ ] **Step 1: Write the failing tests.**
  - `test_a_new_inventory_shows_the_tray`: `pinned == Inventory.TRAY` and `tray().visible`.
  - `test_pinning_the_drawer_swaps_the_shell_and_closes_the_menu`
  - `test_minimize_unpins_and_leaves_the_button`: `pinned == NONE`, neither shell is visible, and `hud_button().visible` stays true.
  - `test_the_shell_hides_while_the_menu_is_open_and_returns_on_close`
  - `test_the_shells_full_menu_button_opens_the_menu`
  - `test_the_drawer_folds_while_the_realm_carries`: in `test_realm_inventory.gd`, pin the drawer, lift a stool, and `drawer().is_rail()` is true. After `carry.cancel()` it is false.
  - `test_the_tray_stays_open_while_carrying`
  - `test_a_slot_click_does_not_reach_the_realm` (Review Focus 5), in `test_realm_inventory.gd`:
    - Lift a stool with the tray pinned (the default).
    - Send a left-click `InputEventMouseButton` at the bench slot's global centre with `Input.parse_input_event`, then `await wait_process_frames(2)`.
    - The carry now holds a bench (`count(bench) == 2`, `count(stool) == 3`): the click swapped and did not place the stool.
- [ ] **Step 2: Run them and expect failures.** Run `bash scripts/test.sh ui/inventory` and `bash scripts/test.sh realm/test_realm_inventory.gd`.
- [ ] **Step 3: Implement.** The coordinator holds a tray and a drawer as children and calls `show_entries` on both in `bind`.
- [ ] **Step 4: Run everything.** Run `bash scripts/test.sh` and `bash scripts/lint.sh`. Both should pass.
- [ ] **Step 5: Commit.** Message: `feat: pin the Inventory as a tray or a drawer, or minimize it`.

---

## Phase 5: Returns are visible

### Task 12: `PieceFlight` into the showing shell

**Files:**
- Create: `ui/inventory/piece_flight.gd`
- Modify: `ui/inventory/inventory.gd`, `ui/inventory/storeroom_tray.gd`, `ui/inventory/storeroom_drawer.gd`, `realm/realm.gd` (`_return_to_storeroom` and its three callers)
- Test: `test/unit/ui/inventory/test_piece_flight.gd`, `test/unit/ui/inventory/test_inventory.gd`, `test/unit/realm/test_realm_inventory.gd`

**Interfaces:**
- Consumes: `Inventory`, the tray and the drawer (Task 11); `FootprintGlyph` (Task 6).
- Produces:
  - `class_name PieceFlight extends Control`:
    - `static func launch(parent: Control, definition: PieceDefinition, from: Vector2, to: Vector2, landed: Callable) -> PieceFlight`
    - `const EDGE := 48`, `const SECONDS := 0.6` and `const ARC_HEIGHT := 120.0`
    - The path is a quadratic Bézier from `from` to `to`, with its control point at the midpoint lifted by `ARC_HEIGHT` (screen-up), tweened with `tween_method`. It calls `landed` when it arrives, then frees itself, as `TileFlight` does.
  - On `Inventory`:
    - `func target_position(definition: PieceDefinition) -> Vector2`: the global centre of the definition's tray slot when the tray is pinned, of its drawer row or chip when the drawer is pinned, or of the HUD button otherwise.
    - `func pulse(definition: PieceDefinition) -> void`: pulses that same control, as `CabinetIndicator.pulse` does.
  - On `Realm`, `_return_to_storeroom(piece: BoardPiece, from_world: Vector3)`:
    - The Storeroom counts the piece first, so the count changes at once. Then `piece_returned` is emitted. Then a `PieceFlight` launches on `flight_layer`, from `camera.unproject_position(from_world)` to `inventory.target_position(definition)`, landing on `inventory.pulse.bind(definition)`.
    - `from_world` is `HexCoordinates.center_of(piece.hexes[0])` when the piece has hexes. Otherwise, for a piece cancelled from inventory, it is `cursor.global_position`, captured before the carry ends.
    - A cancelled inventory lift goes through `_return_to_storeroom` as well, instead of the bare `storeroom.add` from Task 3.

- [ ] **Step 1: Write the failing tests.**
  - `test_a_flight_lands_and_frees_itself`: launch with a landed callback that pushes into an `Array`. After `await wait_seconds(PieceFlight.SECONDS + 0.2)`, the array has one entry and the flight is not valid.
  - `test_the_flight_arcs_above_the_straight_line`: sample `position` at roughly half time. Its y is less than the straight line's midpoint y by at least `ARC_HEIGHT / 4`.
  - `test_the_target_follows_the_pinned_shell`: with the tray pinned, the target equals the stool slot's global centre. When minimized, it equals the HUD button's centre.
  - `test_stowing_launches_a_flight_and_counts_at_once`, in `test_realm_inventory.gd`: place, lift and stow a stool. The Storeroom count is already 4 in the same frame, and `flight_layer` has a `PieceFlight` child.
  - `test_a_displaced_piece_flies_home`: the straddler setup, after which `flight_layer` has a `PieceFlight` child.
- [ ] **Step 2: Run them and expect failures.** Run `bash scripts/test.sh ui/inventory` and `bash scripts/test.sh realm/test_realm_inventory.gd`.
- [ ] **Step 3: Implement.**
- [ ] **Step 4: Run everything.** Run `bash scripts/test.sh` and `bash scripts/lint.sh`. Both should pass.
- [ ] **Step 5: Commit.** Message: `feat: returning pieces arc into the Inventory`.

---

## Phase 6: The README glossary

### Task 13: Inventory, Storeroom, Pantry and Shrines in the README

**Files:**
- Modify: `README.md` (the Terminology table, ~L92-117; the Realm → Shrines paragraph, ~L185-190; the Swell row; the Settled → **Shrine capacity** bullet, ~L488-490)

No code and no tests. This phase is independent of Phases 1 to 5, because the README is the design document and describes unbuilt things too.

- [ ] **Step 1: Add three rows** to the Terminology table, directly after **Cabinet**:
  - **Inventory**: "The menu of everything you own, one tab per store: Storeroom, Cabinet and Pantry. Not a store itself. It opens full-screen and pins as a tray or a drawer."
  - **Storeroom**: "Your furniture and shrines that are not on the board, kept as counts per piece, with no capacity. You lift from it into a carry, and stowed, cancelled and displaced pieces go back to it. The Altar never enters it."
  - **Pantry**: "The Inventory tab for fruit. Not built yet."
- [ ] **Step 2: Rewrite the Shrines paragraph's first sentence.** The new text should say that shrines are pieces you own and keep in the Storeroom until placed, and that **shrine capacity** limits how many stand on the realm at once. A Swell that raises capacity by one also grants a shrine. Keep the rest of the paragraph, from "Fruit placed in a shrine's…" onward.
- [ ] **Step 3: Update the Swell row.** It now reads "…enlarge your realm and raise its shrine capacity, granting a shrine per point raised."
- [ ] **Step 4: Rewrite the Settled → Shrine capacity bullet's first two sentences** to match Step 2. Its bold lead becomes "**Shrine capacity: how many shrines may stand at once, freely placed, footprints must not collide.**" Then say you own as many shrines as the capacity (two at the start, four after both ring Swells, and never more), keep the unplaced ones in the Storeroom, and may put each anywhere on the realm while capacity allows. Keep the rest of the bullet, from "Only the shrines themselves may not collide…" onward.
- [ ] **Step 5: Check the cross-references.** Run `grep -n "one shrine per point\|as stock" README.md`. It should find nothing: Steps 2 and 4 remove the two old phrasings. Step 3's new "a shrine per point raised" is not matched, because the pattern starts with "one".
- [ ] **Step 6: Commit.** Message: `docs: add Inventory, Storeroom and Pantry to the glossary`.
