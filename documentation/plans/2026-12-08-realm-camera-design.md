# Realm camera design

**Status:** approved design. The implementation plan will follow in `documentation/plans/`.

## Why

From the realm's fixed default view the player **cannot see the Mooring**. As wings are added, the realm keeps growing past that view. The player needs to move and turn the camera to see their whole realm, and the camera must stay over the realm rather than drift off into space.

## Goals

- The camera is its own scene, instanced into the realm as a child scene.
- **Move:** slide across the ground along x and z, at a fixed height (y).
- **Rotate:** turn around the vertical (y) axis only. Tilt (x) and roll (z) stay fixed.
- **Bounds:** the camera stays within a radius that grows with the realm (core, wings and Mooring), so every part of the realm can be brought into view.
- Each behaviour is a separate Godot node, added to the camera by composition.

## Non-goals

- Zoom.
- Changing the tilt.
- **A camera that follows the cursor.** The cursor is not tied to the camera:
  - the camera never follows the cursor;
  - the left stick keeps stepping the cursor in fixed world directions, whichever way the camera faces.

## Approaches considered

- **A. Independent behaviour nodes (chosen).**
  - Each behaviour node acts on the camera root in its own `_process`.
  - Only the bounds need to run in a fixed place: last. A higher `process_priority` on `CameraBounds` puts it after the others every frame, so a move never shows outside the bounds for a frame.
  - Move and rotate don't depend on each other.
- **B. A root that calls each behaviour in order.** Rejected: only the bounds care about order, and `process_priority` already covers that without a root that has to run the others.
- **C. One script with flags.** Rejected: it goes against the request for separate, composable nodes.

## Design

**The scene: `realm/camera/realm_camera.tscn`.**
- The root is a `Node3D`, the camera's **ground point**, at y = 0.
- A `Camera3D` child is mounted at today's offset from that point: the same height (8), horizontal distance and downward tilt as the current `Camera3D` in `realm/realm.tscn`. The starting view therefore looks as it does now.
- The behaviours are children of the root: `CameraMove`, `CameraRotate` and `CameraBounds`.

**`CameraMove`:**
- Inputs: WASD, the arrow keys and the right stick.
- It moves the ground point in x and z, relative to the way the camera faces: W (or pushing up) always moves "up the screen".
- Speed: an `@export`ed value, 6 units a second by default.
- It eases in and out: `acceleration` (30 units/s², full speed in about 0.2 s) while pushed, and `deceleration` (18 units/s², a glide of about a third of a second) once let go. A modal opening mid-move lets it glide to a stop.

**`CameraRotate`:**
- Inputs: Q and E, the left and right triggers, and holding the middle mouse button while dragging.
- It turns the root around y. It turns freely through 360°, with no limit.
- Speeds: `@export`ed values, 90° a second for keys and triggers and 0.3° per pixel for the mouse by default.

**`CameraBounds`:**
- It runs after the other behaviours each frame (`process_priority` higher than theirs).
- It clamps the ground point's x/z position to within `radius` of the origin.
- The realm sets `radius` whenever the board's layout changes: 60% of the furthest hex centre of the core, every wing and the Mooring pier, plus one hex. The camera sees well past its ground point, so this still brings the edges into view. A Swell, a placed wing or the Mooring therefore widens it.

**Fitting it into the realm:**
- `realm.tscn` instances `realm_camera.tscn` in place of its `Camera3D`.
- `Realm.camera` keeps pointing at a `Camera3D`, now the one inside the instance. Mouse picking (`HexCursor.hex_under_pointer`), the action ring and the workbench keep using it unchanged.
- The camera ignores input whenever the realm ignores input: while a modal screen is open, Q and E belong to the cabinet screen.

**Inputs (`project.godot`):**
- New actions:
  - `camera_move_left`, `camera_move_right`, `camera_move_forward`, `camera_move_back`: WASD, the arrows and the right stick;
  - `camera_rotate_left`, `camera_rotate_right`: Q/E and the triggers.
- The keyboard keys come off `realm_target_*`, which keep only the left stick. The mouse already moves the cursor, so the keys were doing the same job twice.
- All of these are pinned in `test/unit/test_project_settings.gd`.

## Left to the builder

- How `CameraBounds` gets the radius: a setter the realm calls, or a reference to the board. The rule is that the board never asks what is reading it.
- The details of the middle-mouse drag, and how the triggers' analogue value scales the turn speed.
- Test structure, as long as move, rotate and the bounds clamp are each tested on their own, plus a realm-level test that the radius grows when a wing or the Mooring is added.
