# Realm Camera Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** The realm camera becomes its own scene that moves across the ground, turns around y, and stays within a radius that grows with the realm, so the player can bring the Mooring and every wing into view.

**Architecture:** `realm/camera/realm_camera.tscn` has three children:
- `CameraMove` moves its root;
- `CameraRotate` turns its root;
- `CameraBounds` clamps its root, running last through a higher `process_priority`.

Each behaviour node finds the root as its parent and owns one behaviour. The realm instances the scene in place of its `Camera3D`, hands `CameraBounds` its radius after every layout, and switches camera input off while a modal is open.

**Tech Stack:** Godot 4.7.2, GDScript, GUT 9.7.1.

**Spec:** `documentation/plans/2026-12-08-realm-camera-design.md`

## Global Constraints

- **The root (`RealmCamera`, a `Node3D`)** is the camera's ground point, at y = 0. It starts at `Vector3(2.2, 0, 3.1)`, halfway from where the old camera looked toward the Mooring's pier, so the opening view takes in the whole board and the pier at the old height and angle.
- **The `Camera3D` child** keeps today's basis, a 40° downward tilt and 35° of yaw: `Basis(Vector3(0.819152, 0, -0.573576), Vector3(-0.3687, 0.766044, -0.52654), Vector3(0.43944, 0.642788, 0.627507))`. Its local origin is `Vector3(5.469, 8.0, 7.810)`.
- **Only the root moves or turns.** The camera's local transform never changes. The root's position y stays 0, and its rotation x and z stay 0.
- **Defaults**, all `@export`:
  - `CameraMove.speed = 6.0` units/s;
  - `CameraRotate.turn_speed = 90.0` °/s and `CameraRotate.drag_degrees_per_pixel = 0.3`;
  - `CameraBounds.process_priority = 10`, against 0 for the others.
- **Directions:**
  - **Moving:** forward moves along the camera's facing flattened to XZ, and right along the camera's x axis flattened to XZ.
  - **Turning:** `camera_rotate_left` *increases* `root.rotation.y`. A middle-drag to the right turns as `camera_rotate_right` does.
- **The bounds' radius:**
  - It is the largest `HexCoordinates.center_of(hex).length()` over `board.hexes()`, plus `sqrt(3) * HexCoordinates.CIRCUMRADIUS` (one hex step), all times `CameraBounds.REACH = 0.6`.
  - The clamp keeps the root's XZ distance from the origin at or below the radius.
- **Input actions (`project.godot`)**, with joypad device `-1` (all devices):

  | Action | Keys | Joypad |
  |---|---|---|
  | `camera_move_left` | `KEY_A`, `KEY_LEFT` | `JOY_AXIS_RIGHT_X` −1 |
  | `camera_move_right` | `KEY_D`, `KEY_RIGHT` | `JOY_AXIS_RIGHT_X` +1 |
  | `camera_move_forward` | `KEY_W`, `KEY_UP` | `JOY_AXIS_RIGHT_Y` −1 |
  | `camera_move_back` | `KEY_S`, `KEY_DOWN` | `JOY_AXIS_RIGHT_Y` +1 |
  | `camera_rotate_left` | `KEY_Q` | `JOY_AXIS_TRIGGER_LEFT` +1 |
  | `camera_rotate_right` | `KEY_E` | `JOY_AXIS_TRIGGER_RIGHT` +1 |

  Each action has `deadzone = 0.2`. `realm_target_*` lose their key events and keep only their left-stick event.
- **The camera ignores input while `Realm.is_modal_open()`.** Q and E belong to the cabinet screen then.
- **New `class_name` scripts:** run `bash scripts/import.sh`. **Hand-written scenes:** run `bash scripts/assign-uids.sh`.

## Review Focus

1. **Moving after a turn.** Once the camera has turned 90°, W must still move "up the screen", not toward world −Z. Tested in Task 1 (`test_forward_follows_the_turned_camera`).
2. **Holding two keys.** Moving diagonally must not be faster than moving straight. Tested in Task 1 (`test_diagonal_is_no_faster_than_straight`).
3. **The realm shrinks under the camera.** Lifting a wing into the hand can lower the radius below where the root stands, and the root must be pulled back inside. Tested in Task 1 (`test_a_smaller_radius_pulls_the_root_back`).
4. **Q, E or WASD while the cabinet screen is open.** The camera must not move or turn. Tested in Task 2 (`test_a_modal_freezes_the_camera`).
5. **Mouse picking after a turn.** The ray must come from the moved camera, so a click lands on the hex under the pointer. Tested in Task 2 (`test_picking_follows_the_moved_camera`).

---

## Phase 1: The camera scene

### Task 1: `RealmCamera`, `CameraMove`, `CameraRotate`, `CameraBounds` and their input actions

**Files:**
- Create:
  - `realm/camera/realm_camera.gd`, `realm/camera/realm_camera.tscn`;
  - `realm/camera/camera_move.gd`, `realm/camera/camera_rotate.gd`, `realm/camera/camera_bounds.gd`.
- Modify: `project.godot` (the six actions; strip the keys from `realm_target_*`), `test/unit/test_project_settings.gd`
- Test: create `test/unit/realm/camera/test_camera_move.gd`, `test/unit/realm/camera/test_camera_rotate.gd` and `test/unit/realm/camera/test_camera_bounds.gd`.

**Interfaces:**
- Produces:
  - `class_name RealmCamera extends Node3D`:
    - `var input_enabled := true`;
    - `func camera() -> Camera3D`, which returns `%Camera3D`;
    - `func bounds() -> CameraBounds`.
  - `class_name CameraMove extends Node`:
    - `@export var speed := 6.0`;
    - `func apply(push: Vector2, delta: float) -> void`. Here `push` is `Input.get_vector("camera_move_left", "camera_move_right", "camera_move_forward", "camera_move_back")`: x is right and y is back. `_process` calls it with that vector only while the parent's `input_enabled` is true.
  - `class_name CameraRotate extends Node`:
    - `@export var turn_speed := 90.0` and `@export var drag_degrees_per_pixel := 0.3`;
    - `func apply(turn: float, delta: float) -> void`, where `turn` is `Input.get_axis("camera_rotate_right", "camera_rotate_left")`, so positive turns left;
    - `func drag(pixels_x: float) -> void`. `_unhandled_input` calls it with `event.relative.x` for an `InputEventMouseMotion` whose `button_mask` has `MOUSE_BUTTON_MASK_MIDDLE`, while input is enabled. It does not mark the event handled.
  - `class_name CameraBounds extends Node`:
    - `var radius := INF`;
    - `static func radius_for(hexes: Array[Vector2i]) -> float`;
    - `func apply() -> void`, which `_process` calls every frame whether or not input is enabled.

- [ ] **Step 1: Write the failing tests.** Each test instances `realm_camera.tscn` with `add_child_autofree` and calls `apply` directly.
  - `test_move.gd`:
    - `test_forward_moves_up_the_screen`: `apply(Vector2(0, -1), 0.5)` moves the root by 3.0 along the camera's flattened forward, and y stays 0.
    - `test_right_moves_along_the_camera_x`.
    - `test_diagonal_is_no_faster_than_straight`: `apply(Vector2(1, -1), 1.0)` moves the root by 6.0, within 0.001. `apply` limits `push` to length 1, so a raw diagonal can't move faster.
    - `test_forward_follows_the_turned_camera`: set `root.rotation.y = PI / 2`, then `apply(Vector2(0, -1), 1.0)`. The displacement equals `6.0 *` the turned camera's flattened forward.
    - `test_input_disabled_leaves_it_still`: with `input_enabled = false` and `camera_move_forward` pressed through `Input.action_press`, one `_process(0.5)` leaves the root where it was. Release the action in `after_each`.
  - `test_rotate.gd`:
    - `test_rotate_left_turns_counter_clockwise`: `apply(1.0, 0.5)` raises `rotation.y` by `deg_to_rad(45)`.
    - `test_only_y_turns`: rotation x and z stay 0, and the camera's local transform is unchanged.
    - `test_middle_drag_turns_by_pixels`: `drag(100)` changes `rotation.y` by `-deg_to_rad(30)`.
    - `test_full_turn_is_allowed`: `apply(1.0, 4.0)` (360°) leaves the camera facing as it started, within 0.001.
  - `test_bounds.gd`:
    - `test_radius_for_a_disc`: `radius_for(HexCoordinates.disc(Vector2i.ZERO, 2))` equals `HexCoordinates.center_of(Vector2i(2, 0)).length() + sqrt(3)`.
    - `test_root_outside_is_clamped_to_the_radius`: with `radius = 5`, root at `(10, 0, 0)`. After `apply()` it is at `(5, 0, 0)`.
    - `test_root_inside_is_untouched`.
    - `test_a_smaller_radius_pulls_the_root_back`: root at `(4, 0, 3)`, and the radius changes from 10 to 2. After `apply()`, the root's length is 2 and its direction is kept.
    - `test_bounds_run_after_the_movers`: `bounds().process_priority` is greater than the move and rotate nodes'.
  - `test_project_settings.gd`:
    - add `EXPECTED_CAMERA_KEYS` and `EXPECTED_CAMERA_AXES` from the *Global Constraints* table, and a test that every one of them is bound;
    - add `test_cursor_stepping_is_left_stick_only`: each `realm_target_*` has no `InputEventKey`.
- [ ] **Step 2: Run** `bash scripts/test.sh realm/camera`. Expect failures: the scripts don't exist yet.
- [ ] **Step 3: Implement** the scripts and the scene from the *Interfaces* and *Global Constraints*. The scene's root is `RealmCamera`, holding `Camera3D` (unique name), `CameraMove`, `CameraRotate` and `CameraBounds`. Write the actions into `project.godot`.
- [ ] **Step 4: Run** `bash scripts/import.sh`, `bash scripts/assign-uids.sh`, then `bash scripts/test.sh realm/camera`, `bash scripts/test.sh test_project_settings.gd` and `bash scripts/lint.sh`. All pass.
- [ ] **Step 5: Commit.** `git commit -m "feat: a realm camera that moves, turns and stays in bounds"`

---

## Phase 2: The camera in the realm

### Task 2: Instance the camera in the realm and size its bounds from the board

**Files:**
- Modify: `realm/realm.tscn` (replace `Camera3D` with an instance of `realm_camera.tscn` named `RealmCamera`) and `realm/realm.gd`.
- Test: create `test/unit/realm/test_realm_camera.gd`.

**Interfaces:**
- Consumes: Task 1, namely `RealmCamera.camera()`, `RealmCamera.input_enabled`, `RealmCamera.bounds()` and `CameraBounds.radius_for`.
- Produces, on `Realm`:
  - `@onready var camera_rig: RealmCamera = $RealmCamera`;
  - `camera: Camera3D`, now `camera_rig.camera()`, so every reader is unchanged;
  - at the end of `_lay_out_board()`, `camera_rig.bounds().radius = CameraBounds.radius_for(board.hexes())`;
  - `func _process(_delta)` sets `camera_rig.input_enabled = not is_modal_open()`.

- [ ] **Step 1: Write the failing tests** in `test_realm_camera.gd`:
  - `test_the_realm_camera_is_the_rig_camera`: `realm.camera == realm.camera_rig.camera()`.
  - `test_the_opening_view_shows_the_whole_board_and_its_mooring`: every board and pier hex centre is in the camera's frustum.
  - `test_the_opening_view_starts_within_its_bound`: the rig's XZ position is within the bound's radius.
  - `test_the_radius_covers_the_board`: the radius equals `CameraBounds.radius_for(realm.board.hexes())`.
  - `test_the_radius_reaches_the_mooring`: the radius is at least `HexCoordinates.center_of(hex).length()` for every hex in `realm.state.geometry.mooring.hexes()`.
  - `test_the_radius_grows_with_a_wing`: place a wing as `test_swell.gd` does. The radius afterwards is larger than before.
  - `test_a_modal_freezes_the_camera`: open the cabinet screen as `test_realm_mooring.gd` does, call `realm._process(0.0)`, then `input_enabled` is false. Close it, call `_process` again, and it is true.
  - `test_picking_follows_the_moved_camera`:
    - move the rig to `HexCoordinates.center_of(Vector2i(1, 0))` and set `rotation.y = PI / 2`;
    - take the screen point `realm.camera.unproject_position(HexCoordinates.center_of(Vector2i(1, 0)) + Vector3(0, top, 0))`, where `top` is that hex's `top_height()`;
    - `realm.cursor.hex_under_pointer(realm.camera, point)` returns `Vector2i(1, 0)`. Call `await wait_physics_frames(2)` after moving.
- [ ] **Step 2: Run** `bash scripts/test.sh realm/test_realm_camera.gd`. Expect failures.
- [ ] **Step 3: Implement** the *Produces* list. Delete the old `Camera3D` node in `realm.tscn`.
- [ ] **Step 4: Run** the full `bash scripts/test.sh` and `bash scripts/lint.sh`. All pass. The existing tests that press `realm_target_right` as an action are unaffected.
- [ ] **Step 5: Commit.** `git commit -m "feat: the realm uses the new camera, bounded by its board"`
