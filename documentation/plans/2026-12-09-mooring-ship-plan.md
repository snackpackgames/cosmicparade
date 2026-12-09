# The Mooring's Ship Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Replace the Mooring's placeholder box with a space whale's head emerging from a porcelain
nautilus shell. It bobs on a glowing wake, and its fins are solar sails that unfurl on departure.

**Architecture:**
- A hand-editable `ship.blend` (kept out of Godot's import by `.gdignore`) is exported by
  `scripts/bake-ship.sh` to a committed `ship.glb`.
- `realm/board/ship.tscn` (`class_name Ship`) instances that model under a bobbing `Body` pivot. It
  dresses each part with a Godot shader and owns its wake, sail animation and fade.
- The `Mooring` instances it at the berth, poses it, and calls `set_shown`.

**Tech Stack:** Godot 4.7.2 GDScript and spatial shaders, GUT 9.7.1, Blender 5.2.2 (maintainer
tool only), glTF binary.

**Spec:** `documentation/plans/2026-12-09-mooring-ship-design.md`

## Global Constraints

- Blender is never needed by CI or contributors. `ship.glb` and its `.import` are committed.
- GDScript never builds the ship's meshes. The ship draws only inside its own node (`adr/0019`).
- Exact object and node names: `Shell`, `Head`, `EyeLeft`, `EyeRight`, `SailLeft`, `SailRight`.
- The ship's forward is +Z in Godot (−Y in Blender). Each part keeps its origin: the export does not
  apply location.
- Constants: `BOB_HEIGHT := 0.04`, `BOB_PERIOD := 3.2`, `UNFURL_SECONDS := 1.6`.
- The folded ship fits within 1.8 × 1.3 in xz.
- Every new script declares a `class_name`. Run `bash scripts/import.sh` after adding one.
- Hand-written `.tscn` files get their uid from `bash scripts/assign-uids.sh`.
- `bash scripts/lint.sh` passes: 100-character lines, at most 40 public methods per file.
- Commit trailer:
  `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>` and
  `Claude-Session: https://claude.ai/code/session_01P84iaUytfJKDTrM1NZtUeT`.

## Before Task 1

- File a GitHub issue, "Mooring ship: a space whale in a nautilus shell", with labels `enhancement`
  and `area:realm` and milestone `M4: Spirits and bonding`.
- Branch `feature/288-mooring-ship` from `feature/285-mooring-pier-deck` (PR #286).
- Commit the design and this plan as `docs: design and plan the Mooring's ship (#288)`.
- `BLENDER` in `.env` is `/home/beebul/Desktop/blender-5.2.2-linux-x64/blender`.

## Review Focus

1. **A pier lifted while the sails are open.** The fade must hide the sails and the wake too, not
   only the shell (Task 2 test: `set_shown(0.0)` hides every `GeometryInstance3D`, found by walking
   the tree rather than by a fixed list).
2. **`depart()` pressed twice, or `return_to_berth()` while folded.** Neither may snap the sails or
   replay from the wrong end (Task 3 test).
3. **A Move or Swell re-poses the ship while it bobs.** The bob must never write the ship's own
   transform, or the berth position drifts (Task 2 test).
4. **The glb re-baked with a renamed or missing part.** The scene must fail loudly in a test, not
   load with a sail missing (Task 1 test on names; Task 2 test that `Ship` finds every part).
5. **The `.blend` edited without a re-bake.** The game keeps the old ship, so the hash test must
   say so (Task 1 test).

---

### Task 1: The ship model, its source and its bake

**Files:**
- Create: `assets/realm/ship/source/ship.blend`, `assets/realm/ship/source/.gdignore`,
  `assets/realm/ship/source/ship.blend.sha256`, `assets/realm/ship/ship.glb` and its `.import`
- Create: `scripts/bake-ship.sh`
- Modify: `.env.example` (an optional `BLENDER` entry, written like `MATERIAL_MAKER`'s);
  `.gitignore` (correct the "Godot 4 imports it directly" comment: the `.blend` is committed, and
  kept from Godot's importer by `.gdignore`); `assets/realm/README.md` (a source row for
  `ship.blend` → `ship.glb`, re-baked with `scripts/bake-ship.sh`)
- Test: `test/unit/realm/board/test_ship_assets.gd`

**Interfaces:**
- Produces: `res://assets/realm/ship/ship.glb`, a `PackedScene` whose root holds `MeshInstance3D`
  children named `Shell`, `Head`, `EyeLeft`, `EyeRight`, `SailLeft` and `SailRight`. The eyes may be
  children of `Head`, so find them with `find_child(name, true, false)`. Each sail's node origin is
  its fin root.

- [ ] **Step 1: Write the failing tests** in `test_ship_assets.gd`:

```gdscript
const GLB := "res://assets/realm/ship/ship.glb"
const BLEND := "res://assets/realm/ship/source/ship.blend"
const PARTS := ["Shell", "Head", "EyeLeft", "EyeRight", "SailLeft", "SailRight"]

func test_the_model_holds_every_part_by_name() -> void   # each PARTS name found, is MeshInstance3D
func test_the_folded_ship_fits_one_hex() -> void
	# merge Shell's and Head's global AABBs (the model's sails are open, so they are left out);
	# assert max(size.x, size.z) <= 1.8 and min(size.x, size.z) <= 1.3
func test_the_head_faces_forward_of_the_shell() -> void   # Head AABB centre z > Shell AABB centre z
func test_each_sail_pivots_at_the_head() -> void
	# sail global origin within 0.15 of Head's global AABB (grow(0.15).has_point)
func test_the_model_still_matches_its_blend() -> void
	# same shape as test_planks_assets' hash test: both hashes 64 long, then equal
```

- [ ] **Step 2: Run** `timeout 120 bash scripts/test.sh realm/board/test_ship_assets.gd`.
  Expected: every test FAILS (no glb, no blend).

- [ ] **Step 3: Build the first-pass `ship.blend`** with a one-off Blender Python script kept in the
  scratchpad, not committed. Run it with `"$BLENDER" --background --python <script>`. It uses
  simple shapes, as the design describes:
  - **`Shell`:** a nautilus spiral of growing circular cross-sections, e.g. a curve with a bevel or
    a screw modifier, applied. The opening faces −Y, about 1.1 across and 0.5 thick.
  - **`Head`:** a stretched UV sphere coming out of the opening, with a blunt brow and a flattened
    jaw.
  - **`EyeLeft` / `EyeRight`:** small flattened spheres with a lid ridge.
  - **`SailLeft` / `SailRight`:** thin fans of 4–5 ribbed panels, modelled **open**, each with its
    origin set to the fin root.
  - Apply rotation and scale, never location. Keep the waterline at z = 0, then save.

- [ ] **Step 4: Write `scripts/bake-ship.sh`**, following `bake-materials.sh`'s shape (header
  comment, `config.sh`, `die`):
  - Require `BLENDER` to be set and executable, with a message pointing at `.env.example`.
  - Run `"$BLENDER" --background "$SOURCE" --python-expr` with
    `bpy.ops.export_scene.gltf(filepath=..., export_format='GLB', export_yup=True,
    export_materials='NONE', export_animations=False, export_apply=False)`.
  - Then write `sha256sum` of the `.blend` to `.sha256`, run `scripts/import.sh`, and check the glb
    is non-empty.
  - Add `.gdignore` (empty) to `source/`.

- [ ] **Step 5: Bake and test.** Run `bash scripts/bake-ship.sh`, then
  `timeout 120 bash scripts/test.sh realm/board/test_ship_assets.gd`.
  Expected: 5/5 PASS. If the size or forward test fails, fix the `.blend`, never the test.

- [ ] **Step 6: Look at it.** Render the glb windowed (scratchpad `shot.gd` pattern, camera on the
  model) and read the PNG. Shell, head and sails must be recognisable. Adjust the `.blend` and
  re-bake until they are.

- [ ] **Step 7: Lint and commit.** Commit `feat: model the Mooring's ship, a whale in a nautilus
  shell (#288)`, including `ship.glb.import` and the `.sha256`.

---

### Task 2: The `Ship` scene — parts, bob, wake and fade

**Files:**
- Create: `realm/board/ship.gd`, `realm/board/ship.tscn`, `realm/board/wake.gdshader`
- Test: `test/unit/realm/board/test_ship.gd`

**Interfaces:**
- Consumes: `ship.glb` (Task 1).
- Produces:
  - `class_name Ship extends Node3D`, with the constants `BOB_HEIGHT`, `BOB_PERIOD` and
    `BOB_TILT_DEGREES := 2.0`.
  - `func set_shown(amount: float) -> void` and `func shown() -> float`.
  - `func part(part_name: StringName) -> MeshInstance3D`, which finds a part under `Body/Model`.
  - `func body() -> Node3D`.
- **Scene tree:**
  - `Ship` (Node3D, `ship.gd`)
    - `Body` (Node3D)
      - `Model` (instance of `ship.glb`, `editable_children`)
    - `Wake` (MeshInstance3D: a `PlaneMesh` about 2.4 × 3.2, its centre z ≈ −0.8)
    - `AnimationPlayer`

- [ ] **Step 1: Write the failing tests** in `test_ship.gd`. Build the scene with `add_child_autofree`.

```gdscript
func test_the_ship_finds_every_part() -> void        # part(name) non-null for all six names
func test_bobbing_moves_only_the_body() -> void
	# record ship.transform; for 20 frames: await process_frame,
	# assert abs(ship.body().position.y) <= Ship.BOB_HEIGHT + 0.001,
	# assert ship.transform == recorded; and the body's y changed at least once
func test_set_shown_hides_every_mesh_and_the_wake() -> void
	# set_shown(0.0): every GeometryInstance3D under the ship (find_children("*",
	# "GeometryInstance3D", true, false)) has visible == false; shown() == 0.0
func test_set_shown_restores_every_mesh() -> void    # 0.0 then 1.0: all visible, transparency 0.0
func test_the_wake_never_collides_or_shadows() -> void
	# Wake has no CollisionObject3D descendant; cast_shadow == SHADOW_CASTING_SETTING_OFF;
	# its material_override is a ShaderMaterial on wake.gdshader
```

- [ ] **Step 2: Run** `timeout 120 bash scripts/test.sh realm/board/test_ship.gd`.
  Expected: FAIL (no `ship.tscn`).

- [ ] **Step 3: Implement.**
  - `_process` sets `Body`'s position y to `BOB_HEIGHT * sin(TAU * t / BOB_PERIOD)`. It also sets a
    pitch and roll of at most `BOB_TILT_DEGREES` each, on periods that aren't multiples of
    `BOB_PERIOD` (e.g. 4.7 s and 5.9 s). `t` is the ship's own accumulated time.
  - `set_shown` walks `find_children("*", "GeometryInstance3D", true, false)` so a part added later
    still fades. On each it sets `transparency = 1 - amount` and `visible = amount > 0`.
  - `wake.gdshader`:
    - `render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never`, with
      its light in `ALBEDO` (an unshaded shader ignores `EMISSION`).
    - Ripple rings expand from under the hull with `TIME`. A luminous ribbon trails along −Z.
    - Both fade with distance and toward the quad's edges, in cyan-violet.
  - Write `ship.tscn` by hand, then run `bash scripts/import.sh` and `bash scripts/assign-uids.sh`.

- [ ] **Step 4: Run** the Step 2 command. Expected: 5/5 PASS.

- [ ] **Step 5: Lint and commit** `feat: give the Mooring's ship its own scene, bobbing on a wake
  (#288)`.

---

### Task 3: The sails unfurl on departure

**Files:**
- Modify: `realm/board/ship.gd`, `realm/board/ship.tscn` (the `unfurl` animation in an
  `AnimationLibrary`)
- Test: `test/unit/realm/board/test_ship.gd`

**Interfaces:**
- Consumes: `Ship.part()` (Task 2).
- Produces:
  - `const UNFURL_SECONDS := 1.6` and `const FOLDED_SCALE := 0.25`.
  - `func depart() -> void`, `func return_to_berth() -> void` and `func is_unfurled() -> bool`.
  - `func sail_open_amount() -> float`: 0 folded, 1 open, read from the animation position.

- [ ] **Step 1: Write the failing tests:**

```gdscript
func test_the_ship_starts_with_its_sails_folded() -> void
	# sail_open_amount() == 0; is_unfurled() false; part(&"SailLeft").scale ≈ Vector3.ONE * FOLDED_SCALE
func test_departing_opens_both_sails() -> void
	# depart(); await wait_seconds(UNFURL_SECONDS + 0.1); is_unfurled(); both sails' scale ≈ ONE
func test_returning_folds_them_again() -> void        # depart, settle, return_to_berth, settle -> folded
func test_departing_twice_does_not_restart_the_unfurl() -> void
	# depart(); wait UNFURL_SECONDS / 2; a = sail_open_amount(); depart(); await process_frame;
	# assert sail_open_amount() >= a
func test_returning_while_folded_stays_folded() -> void
	# return_to_berth() on a fresh ship; a frame later sail_open_amount() == 0
func test_the_unfurl_takes_its_time() -> void
	# the `unfurl` animation's length == UNFURL_SECONDS
```

- [ ] **Step 2: Run** `timeout 120 bash scripts/test.sh realm/board/test_ship.gd`.
  Expected: the new tests FAIL.

- [ ] **Step 3: Implement.**
  - The `unfurl` animation, `UNFURL_SECONDS` long, has tracks on `Body/Model/SailLeft:rotation`,
    `:scale`, and the same for `SailRight`.
    - Each sail runs from folded (swept back along the body and scaled to `FOLDED_SCALE`) to its
      open pose, which is its modelled transform.
    - A method or property track drives the sails' `unfurl` shader parameter; that track arrives in
      Task 4.
  - `_ready` seeks to 0.0 so the ship starts folded.
  - `depart()` plays forward from the current position. `return_to_berth()` plays backward with
    `play_backwards`, also from the current position. Neither restarts.

- [ ] **Step 4: Run** the Step 2 command. Expected: PASS.

- [ ] **Step 5: Lint and commit** `feat: unfurl the ship's solar sails on departure (#288)`.

---

### Task 4: Dress the ship — porcelain, whale skin, sails, eyes

**Files:**
- Create: `realm/board/porcelain.gdshader`, `realm/board/whale_skin.gdshader`,
  `realm/board/solar_sail.gdshader`
- Modify: `realm/board/ship.tscn` (a `material_override` on each part; the eyes get a
  `StandardMaterial3D`), `realm/board/ship.gd` (the `unfurl` parameter track or setter)
- Test: `test/unit/realm/board/test_ship.gd`

**Interfaces:**
- Consumes: the parts (Task 2) and the `unfurl` animation (Task 3).
- Produces: a `uniform float unfurl` on `solar_sail.gdshader`.

- [ ] **Step 1: Write the failing tests:**

```gdscript
func test_each_part_wears_its_own_shader() -> void
	# Shell -> porcelain.gdshader, Head -> whale_skin.gdshader, SailLeft/Right -> solar_sail.gdshader
	# (material_override is ShaderMaterial, .shader.resource_path matches)
func test_the_eyes_are_dark_and_glossy() -> void      # StandardMaterial3D, albedo v < 0.2, roughness < 0.3
func test_an_open_sail_glows() -> void
	# after depart() settles, SailLeft's material_override.get_shader_parameter("unfurl") ≈ 1.0
func test_a_folded_sail_is_dim() -> void              # fresh ship: unfurl parameter ≈ 0.0
```

- [ ] **Step 2: Run** `timeout 120 bash scripts/test.sh realm/board/test_ship.gd`. Expected: the new tests FAIL.

- [ ] **Step 3: Write the shaders.** All three use object-space coordinates (`VERTEX` passed as a
  varying), so the meshes need no UVs. Each quantizes its pattern to tesserae, as the board's
  surfaces do.
  - **`porcelain`:** an ivory to warm off-white glaze. Fine crackle (Voronoi edges), darker in the
    cracks. Thin teal and gold inlay lines following the spiral, from object-space angle and radius.
    Roughness about 0.25.
  - **`whale_skin`:** deep navy to slate, mottled with noise, paler on the underside (object-space
    y). A sparse scatter of small cyan spots in `EMISSION`, pulsing slowly with `TIME`.
  - **`solar_sail`:** thin, iridescent and semi-translucent (`ALPHA` about 0.7, `cull_disabled`),
    with darker ribs. Its emission is scaled by `unfurl`.
  - Add the `unfurl` parameter track to the `unfurl` animation, from 0 to 1 on both sails.

- [ ] **Step 4: Run** the Step 2 command. Expected: PASS.

- [ ] **Step 5: Look at it.** Render the ship scene, folded and then after `depart()`. Read both
  PNGs: is it porcelain, is the whale dark and old, and do the sails glow when open? Tune within
  the design's look.

- [ ] **Step 6: Lint and commit** `feat: dress the ship in porcelain, whale skin and solar sails
  (#288)`.

---

### Task 5: The Mooring moors the ship

**Files:**
- Modify: `realm/board/mooring.tscn` (`Ship` becomes an instance of `ship.tscn`; delete the box
  mesh and its material sub-resources), `realm/board/mooring.gd`
- Modify: `project.godot` (`debug_toggle_sails` on `physical_keycode` 61, `=`),
  `test/unit/test_project_settings.gd` (`"debug_toggle_sails": KEY_EQUAL` in
  `EXPECTED_DEBUG_ACTIONS`), `realm/realm.gd` (a branch in `_tile_debug_input` or beside it)
- Test: `test/unit/realm/board/test_mooring.gd`, `test/unit/realm/test_realm_mooring.gd`

**Interfaces:**
- Consumes: `Ship.set_shown(amount)` and `Ship.shown()` (Task 2).
- Produces: `Mooring.ship() -> Ship`. `SHIP_HEIGHT` becomes the waterline height, starting at
  0.05; Step 5 settles it.

- [ ] **Step 1: Write the failing tests.**
  - `test_mooring.gd`:

    ```gdscript
    func test_the_berth_holds_a_ship() -> void            # board.mooring_node().ship() is Ship
    func test_the_ship_faces_along_the_stem() -> void
    	# for steps in 0..5 with a pier at that turn: ship.global_basis.z (normalized) is within
    	# 0.01 of center_of(rotate((0,1), steps)).normalized()
    ```

  - `test_realm_mooring.gd`: change `_ship(realm)` to return `Ship`, via
    `realm.board.mooring_node().ship()`. Rewrite each existing assertion on `.visible` /
    `.transparency` as one on `shown()`:
    - not visible → `shown() == 0.0`;
    - `transparency > 0.5` → `shown() < 0.5`;
    - `transparency ≈ 0` → `shown() ≈ 1.0`.

    Keep the position assertions as they are.

- [ ] **Step 2: Run** `timeout 200 bash scripts/test.sh realm/board/test_mooring.gd`, the same
  for `realm/test_realm_mooring.gd`, and `test_project_settings.gd` (after adding the key to its
  table). Expected: FAIL (no `ship()`, `Ship` is a box).

- [ ] **Step 3: Implement.**
  - `ship()` returns `$Ship as Ship`, and `configure` poses `ship()`.
  - `_set_shown` calls `ship().set_shown(amount)` and keeps fading the posts and puddles itself.
  - Update the class doc comment: it no longer draws "the placeholder ship".
  - In `realm.gd`, `debug_toggle_sails` calls `board.mooring_node().ship()`'s `return_to_berth()`
    if it is unfurled, otherwise `depart()`.

- [ ] **Step 4: Run** the Step 2 commands, then the full suite:
  `timeout 590 bash scripts/test.sh > <workspace>/full.log 2>&1` and read its tail.
  Expected: all pass.

- [ ] **Step 5: Look at it.** Render the opening view and a close-up of the berth. The ship must sit
  on its wake beside the pier, not sunk and not floating high. Tune `SHIP_HEIGHT` and re-run the
  Step 2 commands.

- [ ] **Step 6: Lint and commit** `feat: moor the whale ship at the Mooring's berth (#288)`.
