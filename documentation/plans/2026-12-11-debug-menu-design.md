# Debug menu — design

## Why

Nothing on screen says what the realm's controls or debug keys are. The thirteen `debug_*`
keys (`1`–`0`, `-`, `=`, `]`) and every game control are invisible unless you read
`project.godot` or `realm/realm.gd`, and the three debug readouts are bare Labels on the right
edge with no backdrop, hard to read against the skybox. The menu is a UX fix for the
developer: make what exists visible, readable and clickable.

## Goals

- One debug menu docked to the **left edge** of the screen, **collapsible** to a small tab.
- It lists the game controls and the debug keys with their **live bindings**, read from
  `InputMap`, so a changed binding shows up without touching the menu.
- Every `debug_*` action is also a **button** that does exactly what its key does.
- The three readouts (`DebugReadout`, `MeldReadout`, `TerrainReadout`) **move into the menu** as
  sections, on a readable backdrop.

## Non-goals

- No player-facing presentation: this is debug-only, like everything it replaces.
- No new debug actions, no console, no rebinding UI.
- No change to what any readout computes.

## Anti-goals

- A button and its key doing different things. There is one place that says what each debug
  action does.
- The menu covering `RequirementList` (top-left, player-facing placeholder).
- Clicks on the menu reaching the board.

## Constraints

- Debug builds only, as today: hidden and inert when `OS.is_debug_build()` is false.
- No autoload (CLAUDE.md → Autoloads). The menu is realm-only and lives in `realm/`.
- No multiplayer exists yet; the menu is local UI.
- Readout tests read `text()` and must keep passing unchanged where they test content.

## Approaches

1. **One debug dispatch, called by keys and buttons (picked).** Realm's `_debug_input` /
   `_tile_debug_input` become a lookup into one `run_debug_action(action: StringName) -> bool`.
   The key path calls it; the menu emits `debug_action_requested(action)` and realm routes that to
   the same function. One list of behaviour, testable by calling it directly. Costs a small
   refactor of realm's input code.
2. **Buttons synthesise the key event** (`Input.parse_input_event`). Leaves realm untouched but
   makes behaviour depend on input routing (the click is mid-GUI dispatch) and forces tests to
   inject events. Rejected.
3. **A global overlay (autoload)** usable on every screen. Rejected: the debug actions only exist
   in the realm, and the project rules out autoloads without a cross-system need.

## Decided

- **Dispatch:** approach 1. `run_debug_action` keeps today's behaviour per action exactly,
  including `_refresh_readout()` after granting adherents, and returns whether it handled the
  action. The key path still checks `OS.is_debug_build()` and still runs the tile keys before the
  carry/ring checks, in their current order.
- **Placement:** a `CanvasLayer` child of `realm.tscn`, a panel anchored to the left edge, from
  just below `RequirementList` (y ≈ 232) to the bottom margin, ~380 px wide, with a dark
  semi-opaque backdrop and a scrolling column.
- **Collapse:** a header button (`◂ Debug` / `▸`) collapses the panel to a narrow tab on the
  left edge and back. *(Builder's call taken here: it starts expanded so it is discoverable; the
  state lasts for the session and is not saved.)*
- **Sections, top to bottom:** Readouts (Altar/adherents/Swell, Meld, Terrain), Debug actions,
  Controls.
- **Debug actions:** one row per `debug_*` action: a button with a readable name and the live
  key. The two cursor-targeted actions (lift wing, empty vessel) act on the last hex aimed at
  before the pointer moved onto the menu, as the key does; their tooltip says so.
- **Controls:** every non-`debug_*`, non-`ui_*` action in `InputMap`, grouped by prefix (Realm,
  Camera, Bag), name humanised from the action, with every bound event (key, mouse,
  pad) shown as text.
- **Readouts:** each stays its own class with the same `refresh(...)` and `text()`, but stops being
  a `CanvasLayer` that positions its own Label; it becomes a `MarginContainer` section that lives
  inside `realm/debug_menu.tscn`. The menu exposes them as `readout`, `meld` and `terrain`; realm
  reads them from there. `TerrainReadout` takes its board and cursor from a `bind(board, cursor)`
  call instead of exported paths into the realm scene.
- **Toggle key** *(builder's call)*: a new `debug_toggle_menu` action on `` ` `` (backtick)
  collapses and expands the menu; `test_project_settings.gd` pins its binding like the others. Not
  F1: that test bans the whole function row from debug affordances (F5–F8 are the editor's
  run controls). The toggle is the menu's own key, not a debug action: it gets no button and
  `run_debug_action` does not handle it.
- **Modal rule kept:** today the tile keys (`0`, `-`, `]`) work over an open modal and the other
  debug keys do not. `run_debug_action` applies the same rule, so a button behaves like its key.

## Left to the builder

- Exact sizes, colours and fonts within "readable on the skybox".
- Human names for actions where the humanised action name reads badly (a small override map is
  fine).
- How the `visible == OS.is_debug_build()` tests move from the readouts to the menu.

## Testing

- `run_debug_action` called directly for each action: the same effect as the key did before.
- Key path regression: pressing a `debug_*` action still runs it; release builds do nothing.
- Menu: lists every `debug_*` action with its current binding; changing a binding in
  `InputMap` changes the shown text after a refresh; a button press emits
  `debug_action_requested` with its action; collapse/expand toggles the body.
- Readout tests unchanged in content.
