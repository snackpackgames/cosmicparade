# Altar Workbench Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Selecting the Altar raises an action ring (Summon, Fire, Lustre, Carry). Fire and Lustre open one workbench where the player fires tiles from the placeholder stock, by slot columns or a catalogue, and lustres cabinet tiles. A fired tile visibly flies to a cabinet indicator.

**Architecture:**
- **Action ring.** A piece offers ring actions through a new authored capability, `ActionRingSpec` on `PieceDefinition`.
  - The realm opens the generic `ActionRing` UI for any piece that has one, and routes each chosen action to a handler it registered.
  - An action with no handler shows disabled.
  - The Mooring plan reuses this.
- **The realm scene owns the tile state:** the roster, the stock, the `Cabinet` and the `Kiln`.
- **The `Workbench`** (`ui/workbench/`) is handed the `Kiln` and an `AltarReading` when opened. It calls only `Kiln` methods.

**Tech Stack:** Godot 4.7.2, GDScript, GUT 9.7.1.

**Spec:** this plan has no design document. It implements decisions on map
[#214](https://github.com/snackpackgames/cosmicparade/issues/214):
[#221](https://github.com/snackpackgames/cosmicparade/issues/221) the prototype resolution (ring, workbench, views, previews, fly-to-cabinet),
[#218](https://github.com/snackpackgames/cosmicparade/issues/218) and [#219](https://github.com/snackpackgames/cosmicparade/issues/219) (lustre and firing),
[#220](https://github.com/snackpackgames/cosmicparade/issues/220) (shrine locks),
[#227](https://github.com/snackpackgames/cosmicparade/issues/227) (debug keys).
The reference is the prototype `test/prototypes/221-altar-firing/`, variant A plus C's catalogue.
It depends on two other plans: `documentation/plans/2026-12-06-tile-data-and-firing-rules-plan.md` (`Kiln`, `Cabinet`, `Tile`) and
`documentation/plans/2026-12-06-tile-volume-plan.md` (`TileThumbnail`).

## Global Constraints

- **The ring replaces the direct lift for a piece with ring actions.**
  - `realm_lift_or_place` over a piece whose definition has an `ActionRingSpec` opens the ring. It never lifts that piece.
  - `realm_rotate` over such a piece does nothing.
  - Carrying it is the ring's **Carry** verb, which runs the existing `lift_under_cursor()`.
  - Furniture and shrines lift exactly as today.
- **Ring copy:**

  | Action | Label | Refusal |
  |---|---|---|
  | `&"summon"` | "Summon" | "No entities to summon yet" (M4) |
  | `&"fire"` | "Fire" | — |
  | `&"lustre"` | "Lustre" | — |
  | `&"carry"` | "Carry" | — |

  Any action with no registered handler shows disabled with "Not available yet".
- **Nothing is hidden. Unavailable choices show disabled with their reason** (#221):
  - a locked clay gives `Kiln.clay_refusal`;
  - an out-of-stock material shows ×0;
  - a lustre above the bond tier gives `Kiln.lustre_refusal`.
- **Fire views.** The **slot columns** (the default) and the **catalogue** (one card per clay × glaze × atmosphere, 18 for the placeholder roster) are two views of the same choice. The workbench reopens on the view and tab used last for the session.
- **Fire ×N** runs `Kiln.fire_many`, capped by `Kiln.most_firable`. The grail capacity stays 1.
- **The preview shows both faces side by side**, front and back. Each face has, in order:
  - a `TileThumbnail` (`WORKBENCH` size);
  - its look name (front: `"<glaze_name> <look_name>"`; back: `clay_name`);
  - `"Counts as " + clay.domain_names()`;
  - its effect `describe()`;
  - the front's lustre line `"✦ <lustre_name>: <Lustre.describe()>"`, when lustred;
  - its trigger `describe()`.

  The text comes only from `describe()`.
- **Fly to the cabinet.** Each firing sends a 64 px `TileThumbnail` from the Altar's screen position (`camera.unproject_position` of the Altar's centre) to the `CabinetIndicator`. It takes `0.6` s, then the indicator pulses and shows the new count.
- **Debug keys:** `debug_refill_stock` on `KEY_0` and `debug_raise_bond` on `KEY_MINUS`. Both are declared InputMap actions pinned in `test_project_settings.gd`, and active only in a debug build, as the realm's existing ones are.
- **Controller:**
  - The ring's entries are focusable buttons laid on a circle, moved with `ui_left`/`ui_right`/`ui_up`/`ui_down`, chosen with `ui_accept`, and closed with `ui_cancel` or `realm_cancel`.
  - Every workbench control is a focusable `Control`.
- **New `class_name` scripts:** run `bash scripts/import.sh`. **Hand-written scenes and `.tres`:** run `bash scripts/assign-uids.sh` before committing.

## Review Focus

1. **Clicking the Altar mid-carry.** With a stool in hand, `realm_lift_or_place` over the Altar must still *place* (or refuse) as before, and never open the ring. Tested in Task 2 (`test_the_ring_never_opens_while_carrying`).
2. **The world reacting under an open ring.** While the ring or the workbench is open, the realm must ignore its own targeting, lift and rotate inputs. Tested in Task 2 (`test_realm_input_is_ignored_while_the_ring_is_open`).
3. **Shrines changing between openings.** The workbench reads a fresh `AltarReading` every time it opens, so a shrine placed or emptied since the last opening is reflected. Tested in Task 4 (`test_reopening_reads_the_shrines_afresh`).
4. **Fire ×N when one material is short.** N is capped by the scarcest of the three, and the count control can't exceed it. Tested in Task 5 (`test_fire_many_is_capped_by_the_scarcest_material`).
5. **Lustring the last unlustred copy.** That stack leaves the Lustre tab's list and the lustred one appears, with no stale selection. Tested in Task 6 (`test_lustring_the_last_copy_refreshes_the_list`).

---

## Phase 1 — The action ring

### Task 1: `ActionRingSpec` and the `ActionRing` UI

**Files:**
- Create: `realm/board/action_ring_spec.gd`, `ui/action_ring/action_ring.gd`, `ui/action_ring/action_ring.tscn`, `ui/action_ring/action_ring_entry.gd`
- Modify: `realm/board/piece_definition.gd` (add `actions`), `realm/board/board_piece.gd` (add `actions()`), `data/realm/altar/altar.tres`
- Test: `test/unit/realm/board/test_action_ring_spec.gd`, `test/unit/ui/action_ring/test_action_ring.gd`

**Interfaces:**
- Produces:
  - `class_name ActionRingSpec extends GameData`, with `@export var actions: Array[StringName] = []`.
  - `PieceDefinition`: `@export var actions: ActionRingSpec`. A null spec means no ring, and the capability is having the spec (`adr/0018`).
  - `BoardPiece.actions() -> Array[StringName]`, which is a copy, empty when there is no spec.
  - `class_name ActionRingEntry extends RefCounted`, with `var action: StringName`, `var label: String`, `var refusal: String` (`""` means enabled), and `static func make(action, label, refusal := "") -> ActionRingEntry`.
  - `class_name ActionRing extends Control`, with:
    - `signal chosen(action: StringName)` and `signal closed`;
    - `func open(at: Vector2, entries: Array[ActionRingEntry]) -> void`, which lays one `Button` per entry on a circle of radius 90 px around `at`, focuses the first enabled one, and shows the focused entry's refusal in a label under the ring;
    - `func close() -> void` and `func is_open() -> bool`.
  - Disabled entries are buttons with `disabled = true` and `tooltip_text = refusal`.
  - A click outside the buttons closes the ring.
- `altar.tres` gains an `ActionRingSpec` sub-resource with `actions = [&"summon", &"fire", &"lustre", &"carry"]`.

- [ ] **Step 1: Write the failing tests.**
  - `test_a_definition_without_actions_offers_none`: a furniture piece gives `actions() == []`.
  - `test_the_altar_offers_summon_fire_lustre_and_carry`: in that order.
  - `test_open_lays_one_button_per_entry_and_focuses_the_first_enabled`: entries are summon (refused), fire and carry. The focus owner is the "Fire" button.
  - `test_choosing_an_enabled_entry_emits_chosen_and_closes`: call `button.pressed.emit()`. `watch_signals` sees `chosen` with `&"fire"`, and `is_open()` is false.
  - `test_cancel_closes_without_choosing`: send an `InputEventAction` for `ui_cancel` through `ring._input(...)` or `Input.parse_input_event`. `closed` is emitted, and `chosen` is not.
- [ ] **Step 2: Run them and confirm they fail.** Run `bash scripts/import.sh && bash scripts/test.sh realm/board/test_action_ring_spec.gd` and the `ui/action_ring` tests.
- [ ] **Step 3: Implement it.**
- [ ] **Step 4: Run the tests and confirm they pass.** Also run `bash scripts/test.sh realm`, which must still pass.
- [ ] **Step 5: Run `bash scripts/assign-uids.sh` and commit.** `git commit -m "feat: let a piece offer an action ring"`

### Task 2: The realm opens the ring

**Files:**
- Modify: `realm/realm.gd`, `realm/realm.tscn` (an `ActionRing` instance under `HUD`, unique-named `%ActionRing`)
- Test: `test/unit/realm/test_realm_action_ring.gd`

**Interfaces:**
- Consumes: Task 1.
- Produces, on `Realm`:
  - `func register_ring_action(action: StringName, label: String, handler: Callable, refusal: Callable = Callable()) -> void`. `refusal`, when valid, is called with no arguments and returns `""` or a reason. It is evaluated each time the ring opens.
  - `func open_ring_under_cursor() -> bool`. It returns false, and does nothing, when the realm is carrying, the hex has no occupant, or the occupant offers no actions.
  - `func is_ring_open() -> bool`.
  - Handlers receive the piece: `handler.call(piece: BoardPiece)`.
- Registered here: summon (no handler, so its refusal is "No entities to summon yet") and carry (`lift_under_cursor`, which aims the cursor at the piece's hex first). Fire and Lustre stay unregistered until Phase 2, so they show "Not available yet".
- `_unhandled_input`:
  - while `is_ring_open()`, return at once, so the ring takes its own input;
  - for `realm_lift_or_place` while not carrying, try `open_ring_under_cursor()` first, then fall back to `lift_under_cursor()`;
  - for `realm_rotate` while not carrying over a piece with actions, do nothing.

- [ ] **Step 1: Write the failing tests.** Instance `realm.tscn` with `add_child_autofree` and aim the cursor with `realm.cursor.aim_at(Vector2i.ZERO)`; the Altar stands on the origin.
  - `test_lift_or_place_over_the_altar_opens_the_ring_and_lifts_nothing`.
  - `test_summon_shows_disabled_with_its_reason`.
  - `test_choosing_carry_lifts_the_altar`: emit the ring's `chosen` with `&"carry"`, and `realm.carry.is_carrying()` is true.
  - `test_furniture_still_lifts_directly`: place a stool with the file's `_place` helper.
  - `test_the_ring_never_opens_while_carrying`.
  - `test_realm_input_is_ignored_while_the_ring_is_open`: with the ring open, `realm_target_right` doesn't move `cursor.targeted_hex`.
- [ ] **Step 2: Confirm they fail.** **Step 3: Implement it.** **Step 4: Confirm they pass.** Run `bash scripts/test.sh realm`, including the existing `test_realm*.gd`. Any existing test that lifted the Altar with `realm_lift_or_place` must now go through the ring's Carry, so update it to choose Carry. **Step 5: Commit.** `git commit -m "feat: open the Altar's action ring instead of lifting it"`

---

## Phase 2 — Firing at the workbench

### Task 3: The realm owns the tile state, and the cabinet indicator

**Files:**
- Create: `ui/cabinet_indicator/cabinet_indicator.gd`, `ui/cabinet_indicator/cabinet_indicator.tscn`
- Modify: `realm/realm.gd`, `realm/realm.tscn` (`%CabinetIndicator` under `HUD`, top-right), `project.godot` (`debug_refill_stock` on `KEY_0`), `test/unit/test_project_settings.gd`
- Test: `test/unit/ui/cabinet_indicator/test_cabinet_indicator.gd`, `test/unit/realm/test_realm_tiles.gd`

**Interfaces:**
- Produces:
  - On `Realm`:
    - `const TILE_ROSTER := preload("res://data/tiles/tile_roster/placeholder.tres")` and `const BAG_RULES := preload("res://data/tiles/bag_rules/default.tres")`;
    - `var cabinet := Cabinet.new(BAG_RULES)`;
    - `var stock := MaterialStock.starting(TILE_ROSTER)`;
    - `var kiln := Kiln.new(TILE_ROSTER, stock, cabinet)`.
  - `class_name CabinetIndicator extends PanelContainer`, with:
    - `func show_count(total: int) -> void`, which shows `"Cabinet · %d"`;
    - `func pulse() -> void`, a 0.3 s scale tween to 1.15 and back;
    - `func target_position() -> Vector2`, its global centre.
  - The realm calls `show_count(cabinet.total())` whenever `cabinet.changed` fires.
  - `debug_refill_stock` calls `stock.refill(TILE_ROSTER)` in a debug build.

- [ ] **Step 1: Write the failing tests.**
  - `test_a_new_realm_starts_with_the_starting_stock_and_an_empty_cabinet`.
  - `test_the_indicator_follows_the_cabinet`: `realm.cabinet.add(tile)` gives a label of `"Cabinet · 1"`.
  - `test_refill_restores_stock`.
  - Add `"debug_refill_stock": KEY_0` to the existing binding table in `test_project_settings.gd`.
- [ ] **Step 2: Confirm they fail.** **Step 3: Implement it.** **Step 4: Confirm they pass.** **Step 5: Run `bash scripts/assign-uids.sh` and commit.** `git commit -m "feat: give the realm a cabinet, a stock and a kiln"`

### Task 4: The workbench and its Fire slot columns

**Files:**
- Create: `ui/workbench/workbench.gd`, `ui/workbench/workbench.tscn`, `ui/workbench/face_preview.gd`, `ui/workbench/face_preview.tscn`, `ui/workbench/fire_slots.gd`
- Modify: `realm/realm.gd` (register `&"fire"`), `realm/realm.tscn` (`%Workbench` under `HUD`, hidden)
- Test: `test/unit/ui/workbench/test_face_preview.gd`, `test/unit/ui/workbench/test_workbench_fire_slots.gd`

**Interfaces:**
- Consumes: `Kiln`, `TileThumbnail`, `AltarReading`, and `Realm.register_ring_action`.
- Produces:
  - `class_name Workbench extends Control`, with:
    - `signal fired(tiles: Array[Tile])` and `signal closed`;
    - `func open(kiln: Kiln, reading: AltarReading, tab: StringName) -> void`, where the tab is `&"fire"` or `&"lustre"`;
    - `func close() -> void` and `func is_open() -> bool`;
    - `var fire_view: StringName = &"slots"`, kept across openings;
    - `func current_tab() -> StringName`.
  - `class_name FacePreview extends VBoxContainer`, with `func show_face(tile: Tile, front: bool) -> void` and `func lines() -> PackedStringArray`, the text lines in the order given under *Global Constraints*.
  - `class_name FireSlots extends HBoxContainer`, with:
    - three columns of toggle buttons, one per roster clay, glaze and fuel;
    - each button reads `"<name> ×<stock count>"`, with `disabled` and `tooltip_text` from `Kiln.clay_refusal` or a zero stock;
    - a two-face preview from `Kiln.preview`;
    - a **Fire** button, disabled with `Kiln.fire_refusal` as its tooltip;
    - `func select(clay: Clay, glaze: Glaze, fuel: Fuel) -> void` and `func fire() -> Array[Tile]`.
  - Realm: `&"fire"` opens the workbench with `state.altar_reading()` on the Fire tab. `fired` drives the fly in Task 5. Opening also sets a flag that `_unhandled_input` honours the same way as `is_ring_open()`.

- [ ] **Step 1: Write the failing tests.**
  - `test_preview_lines_come_from_describe`: Moss loam, Copper and Dry pine give a front of `["Copper Turquoise", "Counts as Forest", "Project this tile's domain influence onto adjacent tiles.", "Flips when a meld forms adjacent."]` and a back of `["Moss loam", "Counts as Forest", "Root each adjacent own tile.", "Flips when a burgeon forms within 2 steps."]`.
  - `test_a_lustred_front_adds_its_lustre_line`: `"✦ Sap glow: Root this tile."` is the 4th line.
  - `test_a_locked_clay_shows_disabled_with_its_reason`: with an empty reading, the Moss loam button is disabled with tooltip `"Needs a Forest shrine reaching the Altar"`.
  - `test_firing_consumes_stock_and_fills_the_cabinet`.
  - `test_reopening_reads_the_shrines_afresh`: open with an empty reading, close, then open with a Forest reading, and Moss loam is enabled.
  - `test_choosing_fire_on_the_ring_opens_the_workbench_on_fire`, at realm level.
- [ ] **Step 2: Confirm they fail.** **Step 3: Implement it.** **Step 4: Confirm they pass.** **Step 5: Run `bash scripts/assign-uids.sh` and commit.** `git commit -m "feat: fire a tile from the workbench's slot columns"`

### Task 5: The catalogue, fire ×N, the remembered view, and the fly to the cabinet

**Files:**
- Create: `ui/workbench/fire_catalogue.gd`, `ui/tile_flight/tile_flight.gd`
- Modify: `ui/workbench/workbench.gd`, `realm/realm.gd`
- Test: `test/unit/ui/workbench/test_workbench_fire_catalogue.gd`, `test/unit/ui/tile_flight/test_tile_flight.gd`

**Interfaces:**
- Produces:
  - `class_name FireCatalogue extends VBoxContainer`, with:
    - a grid of one card per roster clay × glaze × atmosphere;
    - each card is a `Button` holding a `TileThumbnail` (`CATALOGUE` size) and `"<clay> · <glaze> <look>"`, with `disabled` and tooltip when `most_firable == 0`, using the clay refusal or `"Out of stock"`;
    - selecting a card shows the two-face preview, a `SpinBox` from 1 to `most_firable` and a **Fire ×N** button;
    - `func card_count() -> int`, `func select(clay: Clay, glaze: Glaze, atmosphere: Atmosphere.Kind) -> void`, `func max_times() -> int` and `func fire(times: int) -> Array[Tile]`.
  - The `Workbench` gets a Slots/Catalogue toggle on the Fire tab. Switching sets `fire_view`, and `open()` restores it. The default is `&"slots"`.
  - `class_name TileFlight extends Control`, with `static func launch(parent: Control, tile: Tile, from: Vector2, to: Vector2, landed: Callable) -> TileFlight`. It tweens a 64 px `TileThumbnail` over `0.6` s, calls `landed`, then frees itself.
  - On the realm, `Workbench.fired` launches one flight per firing call, not per tile, from `camera.unproject_position` of the Altar's centre to `CabinetIndicator.target_position()`. `landed` calls `pulse()`.

- [ ] **Step 1: Write the failing tests.**
  - `test_the_catalogue_shows_every_clay_glaze_and_atmosphere`: `card_count() == 18`.
  - `test_fire_many_is_capped_by_the_scarcest_material`: with the glaze stock at 2, `max_times() == 2`, and `fire(2)` fires 2.
  - `test_the_workbench_reopens_on_the_view_used_last`.
  - `test_a_flight_lands_and_frees_itself`: `await wait_seconds(0.7)`, then `landed` has been called and the node is freed (`is_instance_valid` is false).
- [ ] **Step 2: Confirm they fail.** **Step 3: Implement it.** **Step 4: Confirm they pass.** **Step 5: Commit.** `git commit -m "feat: fire from the catalogue and fly tiles to the cabinet"`

---

## Phase 3 — Lustre

### Task 6: The Lustre tab and the bond debug key

**Files:**
- Create: `ui/workbench/lustre_bench.gd`
- Modify: `ui/workbench/workbench.gd`, `realm/realm.gd` (register `&"lustre"`, which opens the workbench on the Lustre tab; add the `debug_raise_bond` handler), `project.godot` (`debug_raise_bond` on `KEY_MINUS`), `test/unit/test_project_settings.gd`
- Test: `test/unit/ui/workbench/test_workbench_lustre.gd`

**Interfaces:**
- Produces `class_name LustreBench extends HBoxContainer`, with:
  - a list of the cabinet's **unlustred** stacks, `"<display_name> ×<count>"`;
  - the entity's lustres (`roster.lustre_list.lustres`), each `"<lustre_name> (tier N)"`, disabled with `Kiln.lustre_refusal` as tooltip;
  - a preview of the lustred front (`FacePreview` with `tile.with_lustre(chosen)`);
  - a **Lustre** button;
  - `func select(tile: Tile, chosen: Lustre) -> void`, `func lustre() -> Tile` and `func listed_tiles() -> Array[Tile]`.
  - It refreshes on `cabinet.changed`.

- [ ] **Step 1: Write the failing tests.**
  - `test_only_unlustred_stacks_are_listed`.
  - `test_tier_two_lustres_show_disabled_at_bond_one`, with tooltip `"Needs bond tier II"`.
  - `test_raising_bond_enables_them`: call `kiln.raise_bond()`, then refresh.
  - `test_lustring_the_last_copy_refreshes_the_list`: with one copy, after `lustre()`, `listed_tiles()` holds no tile with that key and the selection is cleared.
  - `test_lustring_costs_nothing`: the stock is unchanged.
  - Add `"debug_raise_bond": KEY_MINUS` to `test_project_settings.gd`'s binding table.
- [ ] **Step 2: Confirm they fail.** **Step 3: Implement it.** **Step 4: Confirm they pass**, and run the full `bash scripts/test.sh`. **Step 5: Commit.** `git commit -m "feat: lustre a cabinet tile at the workbench"`
