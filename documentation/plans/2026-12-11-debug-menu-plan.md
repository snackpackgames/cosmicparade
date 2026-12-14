# Debug Menu Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** A collapsible debug menu on the realm's left edge that shows the readouts, a button per debug action and every control with its live binding.

**Architecture:** Realm's debug key handling collapses into one `run_debug_action(action)` that both the keys and the menu's buttons call. A new `DebugMenu` scene (`realm/debug_menu.tscn`) owns the three readouts as sections, builds the action buttons and the controls list from `InputMap`, and collapses to a tab. It replaces the three `CanvasLayer` readouts in `realm.tscn`.

**Tech Stack:** Godot 4.7.2, GDScript, GUT 9.7.1.

**Spec:** `documentation/plans/2026-12-11-debug-menu-design.md`

## Global Constraints

- Debug builds only: the menu is hidden and its toggle key inert when `OS.is_debug_build()` is false.
- No autoload. Everything lives in `realm/`, tests in `test/unit/realm/`.
- No debug affordance on a function key (`test_no_debug_affordance_sits_on_a_function_key`).
- The menu never covers `RequirementList` (top-left, offsets 16,16 → 316,216): the panel starts at y = 232.
- Every script declares a `class_name`; run `bash scripts/import.sh` after adding one.
- Hand-written `.tscn` files get their uid from `bash scripts/assign-uids.sh`; commit `.uid` sidecars.
- Full `snake_case` names; `bash scripts/lint.sh` must pass.

## Review Focus

1. **Modal open:** a non-tile debug button pressed while the workbench/cabinet/ring is open must do nothing, exactly like its key. Tile actions (`debug_refill_stock`, `debug_raise_bond`, `debug_toggle_sails`) still work. Pinned in Task 1.
2. **Clicks falling through:** a click on a menu button must not also reach realm's `_unhandled_input` as `realm_lift_or_place`. Buttons and the panel use `MOUSE_FILTER_STOP`. Pinned in Task 5 (the panel's filter).
3. **Collapsed menu:** collapsing hides the body but the readouts keep refreshing, so expanding shows current text, not stale text. Pinned in Task 5.
4. **An action with no binding** (or a rebind to nothing) shows "unbound", not an empty string. Pinned in Task 3.
5. **Release build:** the toggle key does nothing and the menu stays hidden. Pinned in Task 5 and Task 6.

---

### Task 1: One debug dispatch in realm

**Files:**
- Modify: `realm/realm.gd` (`_debug_input` ~L701, `_tile_debug_input` ~L726, new constants near `WING_SHAPES`)
- Test: `test/unit/realm/test_realm_debug_actions.gd` (new)

**Interfaces:**
- Produces:
  - `const DEBUG_ACTIONS: Array[StringName]`: the 13 actions in key order: `debug_begin_wing_swell`, `debug_lift_wing`, `debug_cycle_wing_figure`, `debug_lift_furniture`, `debug_take_ring`, `debug_lift_shrine`, `debug_grant_adherents`, `debug_empty_vessel`, `debug_lift_stone`, `debug_refill_stock`, `debug_raise_bond`, `debug_pass_parade`, `debug_toggle_sails`.
  - `const TILE_DEBUG_ACTIONS: Array[StringName]`: `debug_refill_stock`, `debug_raise_bond`, `debug_toggle_sails`.
  - `const CURSOR_DEBUG_ACTIONS: Array[StringName]`: `debug_lift_wing`, `debug_empty_vessel`.
  - `func run_debug_action(action: StringName) -> bool`: runs the action's existing body and returns true. Returns false for an action not in `DEBUG_ACTIONS`, and for a non-tile action while `is_modal_open()`.

- [ ] **Step 1: Write the failing tests** in `test_realm_debug_actions.gd`. Build the realm as `test_realm_parade.gd` does (`add_child_autofree(REALM_SCENE.instantiate())`, `await wait_frames(1)`), with an `after_each` that waits one process frame.
  - `test_pass_parade_runs_from_the_dispatch`: `watch_signals(realm)`; `assert_true(realm.run_debug_action(&"debug_pass_parade"))`; `assert_signal_emitted(realm, "parade_passed")`.
  - `test_grant_adherents_refreshes_the_balance`: note `realm.balance.adherents`; run `&"debug_grant_adherents"`; `assert_eq(realm.balance.adherents, before + Swell.DEBUG_GRANT)`.
  - `test_unknown_action_is_not_handled`: `assert_false(realm.run_debug_action(&"realm_cancel"))`.
  - `test_a_non_tile_action_does_nothing_while_a_modal_is_open`: `realm.open_roster()`, `assert_true(realm.is_modal_open())`, `watch_signals(realm)`, `assert_false(realm.run_debug_action(&"debug_pass_parade"))`, `assert_signal_not_emitted(realm, "parade_passed")`.
  - `test_a_tile_action_still_runs_while_a_modal_is_open`: `realm.open_roster()`, `assert_true(realm.run_debug_action(&"debug_toggle_sails"))`.
  - `test_every_debug_action_is_declared_in_the_input_map`: for each in `Realm.DEBUG_ACTIONS`, `assert_true(InputMap.has_action(action))`.

- [ ] **Step 2: Run, expect failure** (`run_debug_action` not found)

Run: `bash scripts/test.sh realm/test_realm_debug_actions.gd`

- [ ] **Step 3: Implement.** Add the three constants and `run_debug_action` as a `match` over the action carrying today's bodies unchanged (including `_refresh_readout()` after granting, and `_wing_figure` cycling). Reduce `_debug_input(event)` and `_tile_debug_input(event) -> bool` to: find the first action in their list (`DEBUG_ACTIONS` minus tiles / `TILE_DEBUG_ACTIONS`) where `event.is_action_pressed(action)` and call `run_debug_action`. Keep both functions and their call sites in `_unhandled_input` as they are, since existing tests call `_debug_input` directly.

- [ ] **Step 4: Run the new tests and the realm suite**

Run: `bash scripts/test.sh realm`
Expected: all pass, including `test_realm_parade`, `test_realm_pieces`, `test_realm_mooring`, `test_realm_spirit_selection`, `test_realm_tiles`.

- [ ] **Step 5: Commit**: `refactor(realm): one debug dispatch for keys and buttons`

---

### Task 2: The menu's toggle key

**Files:**
- Modify: `project.godot` (`[input]`)
- Modify: `test/unit/test_project_settings.gd`

- [ ] **Step 1: Write the failing test.** Add `"debug_toggle_menu": KEY_QUOTELEFT` to `EXPECTED_DEBUG_ACTIONS` (the two existing tests then cover it: declared, on its key, off the function row).
- [ ] **Step 2: Run, expect failure**: `bash scripts/test.sh test_project_settings.gd` (`debug_toggle_menu should be declared`).
- [ ] **Step 3: Declare `debug_toggle_menu`** in `project.godot` with one `InputEventKey`, `physical_keycode` 96, in the same form as the other `debug_*` entries. Keyboard only.
- [ ] **Step 4: Run, expect pass.**
- [ ] **Step 5: Commit**: `feat(realm): declare the debug menu's toggle key`

---

### Task 3: Binding text

**Files:**
- Create: `realm/binding_text.gd`
- Test: `test/unit/realm/test_binding_text.gd`

**Interfaces:**
- Produces: `class_name BindingText extends RefCounted` with `static func for_action(action: StringName) -> String`: every event bound to the action, joined with `" / "`; `"unbound"` when the action has no events or doesn't exist. And `static func for_event(event: InputEvent) -> String`. A key reads `OS.get_keycode_string(physical_keycode)` when that is set, otherwise `OS.get_keycode_string(keycode)` (so `KEY_EQUAL` reads `"Equal"`, `KEY_QUOTELEFT` reads `"QuoteLeft"`). Mouse buttons read `"Mouse Left"`, `"Mouse Right"`, `"Mouse Middle"`, `"Wheel Up"`, `"Wheel Down"`, else `"Mouse %d"`. A joypad button reads `"Pad %d"`, a joypad axis `"Pad axis %d%s"` with `+`/`-`.

- [ ] **Step 1: Write the failing tests**
  - `test_a_physical_key_reads_as_its_key`: an event with `physical_keycode = KEY_7` → `"7"`.
  - `test_mouse_buttons_read_by_name`: `MOUSE_BUTTON_LEFT` → `"Mouse Left"`.
  - `test_an_action_joins_every_binding`: `BindingText.for_action(&"realm_lift_or_place")` contains `"Space"`, `"Mouse Left"` and `"Pad 0"`.
  - `test_an_unbound_action_says_so`: `InputMap.add_action(&"test_unbound")`, `for_action` → `"unbound"`, then `InputMap.erase_action` in cleanup. Also `for_action(&"no_such_action")` → `"unbound"`.
  - `test_a_rebind_shows_up`: save `InputMap.action_get_events(&"debug_pass_parade")`, replace them with one key `KEY_P`, assert `for_action` → `"P"`, restore in `after_each`.
- [ ] **Step 2: Run, expect failure.** Then `bash scripts/import.sh` after Step 3.
- [ ] **Step 3: Implement** `BindingText` as specified.
- [ ] **Step 4: Run, expect pass**: `bash scripts/test.sh realm/test_binding_text.gd`
- [ ] **Step 5: Commit**: `feat(realm): bindings as readable text`

---

### Task 4: Readouts become sections

**Files:**
- Modify: `realm/debug_readout.gd`, `realm/meld_readout.gd`, `terrain/terrain_readout.gd`
- Modify: `test/unit/terrain/test_terrain_readout.gd` only if the standalone setup needs `bind`; content assertions unchanged.

**Interfaces:**
- Produces: each readout `extends MarginContainer`, keeps `refresh(...)` and `text()` exactly. `TerrainReadout.bind(board: RealmBoard, cursor: HexCursor) -> void` replaces the `@export` board/cursor and the connections made in `_ready`; `_ready` no longer sets `visible`.

- [ ] **Step 1: Change the three classes.** `_ensure_label` creates a left-aligned Label with no anchors/offsets (`autowrap_mode = TextServer.AUTOWRAP_OFF`, `MOUSE_FILTER_IGNORE`). Remove `MARGIN`/`WIDTH`/`HEIGHT` where they become unused. Keep each class doc but replace "PLACEHOLDER LAYOUT: a single Label in a corner" with "a section of `DebugMenu`".
- [ ] **Step 2: Leave `realm.tscn` alone in this task.** `realm.gd` still finds the readouts at `$DebugReadout` / `$MeldReadout` and `TerrainReadout` by path until Task 6. For `TerrainReadout`, add one line in `realm._ready`: `$TerrainReadout.bind(board, cursor)`, and change its node type in `realm.tscn` from `CanvasLayer` to `MarginContainer` (dropping the `board`/`cursor` NodePath properties), along with the other two. Note: they render unpositioned until Task 6, which is fine.
- [ ] **Step 3: Run**: `bash scripts/test.sh realm` and `bash scripts/test.sh terrain`. Expected: all pass with unchanged content assertions.
- [ ] **Step 4: Commit**: `refactor(realm): debug readouts are sections, not corner labels`

---

### Task 5: The DebugMenu scene

**Files:**
- Create: `realm/debug_menu.gd`, `realm/debug_menu.tscn`
- Test: `test/unit/realm/test_debug_menu.gd`

**Interfaces:**
- Consumes: `BindingText.for_action` (Task 3), the readout classes (Task 4), `DebugReadout`/`MeldReadout`/`TerrainReadout`.
- Produces: `class_name DebugMenu extends CanvasLayer`
  - `signal debug_action_requested(action: StringName)`
  - `const PANEL_TOP := 232.0`, `const PANEL_WIDTH := 380.0`
  - `var readout: DebugReadout`, `var meld: MeldReadout`, `var terrain: TerrainReadout` (`@onready` to `%DebugReadout`, `%MeldReadout`, `%TerrainReadout`)
  - `func show_debug_actions(actions: Array[StringName], cursor_targeted: Array[StringName]) -> void`: one row per action: a Button whose text is the humanised name (strip `debug_`, replace `_` with space, capitalise the first letter) followed by `"  [%s]" % BindingText.for_action(action)`. Pressing it emits `debug_action_requested(action)`. Cursor-targeted ones get `tooltip_text = CURSOR_TOOLTIP` (`"Acts on the last hex you aimed at before moving onto this menu."`).
  - `func action_button(action: StringName) -> Button` (null if absent)
  - `func controls_text() -> String`: one line per InputMap action that is not `debug_*` and not `ui_*`, grouped under headers `Realm`, `Camera`, `Bag` (by prefix `realm_`, `camera_`, `bag_`), as `"%s  %s" % [name, BindingText.for_action(action)]`, where name is the action with its group prefix stripped, humanised the same way (`realm_toggle_glaze` → `Toggle glaze`). Any other prefix goes under `Other`.
  - `func refresh_bindings() -> void`: rebuilds button texts and controls text; called on expand.
  - `func set_collapsed(collapsed: bool) -> void`, `func is_collapsed() -> bool`
- Scene layout: `CanvasLayer` → `%Panel` (`PanelContainer`, anchored top-left at x 0, y `PANEL_TOP`, bottom anchored at margin 16, width `PANEL_WIDTH`, `MOUSE_FILTER_STOP`, a `StyleBoxFlat` of `Color(0, 0, 0, 0.75)`) → `VBoxContainer` → `%CollapseButton` (`"◂ Debug"` / `"▸"`) and `%Body` (`ScrollContainer` → `VBoxContainer` holding section headers "Readouts", "Debug actions", "Controls", the three readouts with unique names, `%Actions` VBox, `%Controls` Label). Collapsed: `%Body` hidden and the panel shrinks to the button's width.

- [ ] **Step 1: Write the failing tests** (instantiate `preload("res://realm/debug_menu.tscn")` with `add_child_autofree`)
  - `test_it_starts_expanded`: `assert_false(menu.is_collapsed())`, `%Body` visible.
  - `test_collapse_hides_the_body_and_expand_shows_it`
  - `test_the_toggle_key_collapses_and_expands`: feed an `InputEventAction` `debug_toggle_menu` pressed to `menu._unhandled_input`; collapsed; again; expanded. Wrap the expectation in `if OS.is_debug_build()`, else assert it stays as it was.
  - `test_each_action_gets_a_button_with_its_binding`: `show_debug_actions(Realm.DEBUG_ACTIONS, Realm.CURSOR_DEBUG_ACTIONS)`; `action_button(&"debug_pass_parade").text` contains `"Pass parade"` and `"[Equal]"`; 13 buttons.
  - `test_a_button_requests_its_action`: `watch_signals(menu)`, `action_button(&"debug_take_ring").pressed.emit()`, `assert_signal_emitted_with_parameters(menu, "debug_action_requested", [&"debug_take_ring"])`.
  - `test_cursor_actions_explain_their_target`: `debug_lift_wing` tooltip == `DebugMenu.CURSOR_TOOLTIP`; `debug_take_ring` tooltip empty.
  - `test_controls_list_every_game_action_and_no_debug_one`: `controls_text()` contains `"Realm"`, `"Toggle glaze  Z"`, `"Camera"`, `"Bag"`, and does not contain `"debug"` or `"Ui "`.
  - `test_expanding_shows_a_rebind`: collapse, rebind `realm_toggle_glaze` to `KEY_G` (restore after), expand, `controls_text()` contains `"Toggle glaze  G"`.
  - `test_readouts_refresh_while_collapsed`: collapse, `menu.readout.refresh(...)` with a fresh `AltarReading`/`AdherentBalance`/`Swell` as in `test_debug_readout.gd`; `menu.readout.text()` reflects it.
  - `test_the_panel_stops_clicks`: `%Panel.mouse_filter == Control.MOUSE_FILTER_STOP`.
  - `test_the_panel_clears_the_requirement_list`: `%Panel.offset_top >= 232.0`.
- [ ] **Step 2: Run, expect failure**: `bash scripts/test.sh realm/test_debug_menu.gd`
- [ ] **Step 3: Build the scene and script.** Write `debug_menu.tscn` by hand, then run `bash scripts/assign-uids.sh` and `bash scripts/import.sh`. `_unhandled_input` handles `debug_toggle_menu` only when `OS.is_debug_build()`, then `set_input_as_handled()`.
- [ ] **Step 4: Run, expect pass.**
- [ ] **Step 5: Commit**: `feat(realm): a collapsible debug menu on the left edge`

---

### Task 6: Put the menu in the realm

**Files:**
- Modify: `realm/realm.tscn` (remove the `DebugReadout`, `MeldReadout`, `TerrainReadout` nodes; add a `DebugMenu` instance), `realm/realm.gd` (`readout`/`meld` at ~L137, `_ready` ~L153)
- Modify: `test/unit/terrain/test_terrain_readout.gd` (lookup), `test/unit/realm/test_meld_readout.gd` (`test_the_probe_is_hidden_outside_a_debug_build`)
- Test: `test/unit/realm/test_realm_debug_actions.gd` (extend)

**Interfaces:**
- Consumes: `DebugMenu` (Task 5), `run_debug_action` and the constants (Task 1), `TerrainReadout.bind` (Task 4).
- Produces: `@onready var debug_menu: DebugMenu = $DebugMenu`. `readout` and `meld` become `@onready var readout: DebugReadout = debug_menu.readout` / `meld = debug_menu.meld`.

- [ ] **Step 1: Write the failing tests** in `test_realm_debug_actions.gd`
  - `test_the_menu_is_shown_only_in_a_debug_build`: `assert_eq(realm.debug_menu.visible, OS.is_debug_build())`.
  - `test_a_menu_button_runs_its_action`: `watch_signals(realm)`, `realm.debug_menu.action_button(&"debug_pass_parade").pressed.emit()`, `assert_signal_emitted(realm, "parade_passed")`.
  - `test_the_menu_lists_every_debug_action`: for each in `Realm.DEBUG_ACTIONS`, `assert_not_null(realm.debug_menu.action_button(action))`.
- [ ] **Step 2: Run, expect failure.**
- [ ] **Step 3: Wire it.** In `realm._ready`: `debug_menu.visible = OS.is_debug_build()`, `debug_menu.terrain.bind(board, cursor)` (replacing Task 4's `$TerrainReadout.bind` line), `debug_menu.show_debug_actions(DEBUG_ACTIONS, CURSOR_DEBUG_ACTIONS)`, and connect `debug_action_requested` to a function that calls `run_debug_action` (ignoring the bool). Remove the two `readout.visible`/`meld.visible` lines. In tests: the terrain test reads `realm.debug_menu.terrain`, and the meld visibility test asserts `realm.debug_menu.visible`.
- [ ] **Step 4: Run the whole suite and lint**

Run: `bash scripts/test.sh` then `bash scripts/lint.sh`
Expected: all tests pass; lint clean (including the uid check).

- [ ] **Step 5: Look at it.** Launch the realm scene in a debug build (`$GODOT --path . res://realm/realm.tscn`) and capture or eyeball: the panel on the left below the requirement list, readable over the skybox, the collapse button and `` ` `` both working, a button (e.g. Grant adherents) changing the readout. Note anything off.
- [ ] **Step 6: Commit**: `feat(realm): the debug menu replaces the corner readouts`
