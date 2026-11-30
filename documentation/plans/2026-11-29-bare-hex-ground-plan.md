# Bare Hex Ground Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development
> (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use
> checkbox (`- [ ]`) syntax for tracking.

**Goal:** A bare hex's top face reads as sandy loam with rock outcroppings, moss on the chunk
crests and a visible hex boundary, on its own material and its own mesh surface, while the
risers keep #165's cobble unchanged.

**Architecture:** `realm/hex_surface.gdshader` splits in two — `riser_surface.gdshader` is
today's wall path with the lid branch cut out, `lid_surface.gdshader` is new and samples a new
baked `ground` material instead of the cobble. `HexSpace` commits the lid fan as surface 0 and
the walls as surface 1 and dresses them with two surface override materials. #165's rim break
and the whole exposure pipeline that fed it are deleted.

**Tech Stack:** Godot 4.7.2-stable Forward+, GDScript, GUT, Material Maker 1.7, Pillow.

**Spec:** `documentation/plans/2026-11-29-bare-hex-ground-design.md`

**Branch:** continue on `feature/165-cobbled-divinely-lit-ground`. One pull request; #165 ships
with this work in it.

## Global Constraints

- Godot 4.7.2-stable, Forward+, GDScript. `gdlint` with `max-line-length: 100`.
- `HexCoordinates.CIRCUMRADIUS` is the single source of truth for hex size; nothing holds a
  second copy of it.
- Every shader uniform is set from a GDScript constant and never defaulted in the shader.
- A texture filter hint is declared in exactly one place, an include;
  `test/unit/common/test_surface_shader.gd` enforces it.
- `.import` and `.uid` sidecars are committed for every new script, shader, include and asset.
- The board does not depend on what stands on it (`adr/0018`).
- Albedo and emission stay nearest-filtered; normal and ORM stay linear-filtered (`adr/0001`).
- `LID_UV_SCALE` is derived from `HexSpace.UV_SCALE`, never written out.
- Run `bash scripts/test.sh` for the whole suite and `bash scripts/lint.sh` before each commit.
- Never merge the pull request.

## Review Focus

1. **A hex with no neighbours, and a wing joined to the core by one edge** — every hex now
   looks identical whatever is beside it. Pinned in Task 2.
2. **The editor preview's save cycle**, where `_clear_generated_state` now has two surface
   materials to drop; a missed one writes generated state into `hex_space.tscn`. Pinned in
   Task 5.
3. **`hex_space.tscn` opened on its own**, where `_ready` configures a lone hex and must build
   both materials itself. Pinned in Task 5.
4. **A depth-0 board**, where every hex still has risers down to `BASE_Y` — surface 1 is never
   empty. Pinned in Task 3.
5. **The lip where a lid meets its own riser**, the one place both bakes are visible at once:
   lid rock and riser rock must be the same six colours. Pinned in Task 4.

---

## File Structure

| File | Responsibility |
|---|---|
| `test/prototypes/165-bare-hex-ground/` | The approved spike, promoted. The reference render. |
| `realm/hex_seam.gdshaderinc` | The uniforms both board shaders use. New. |
| `common/surface_maps.gdshaderinc` | Normal + ORM samplers. Loses `emission_texture`. |
| `common/surface_emission.gdshaderinc` | The emission sampler. New; riser only. |
| `realm/riser_surface.gdshader` | `git mv` of `hex_surface.gdshader`, wall path only. |
| `realm/lid_surface.gdshader` | New. The ground maps, the hex boundary, nothing else. |
| `realm/board_material.gd` | `create_lid()` + `create_riser()` replace `create_ground()`. |
| `realm/hex_space.gd` | Two mesh surfaces, two surface override materials. |
| `realm/realm_board.gd` | Holds both materials. Loses `_refresh_exposure`. |
| `assets/realm/ground.ptex` (+ `.size`, `.sha256`, three maps) | The lid's art. New. |
| `scripts/bake-materials.sh` | Per-graph output size; an emissionless graph bakes. |
| `test/unit/realm/test_ground_assets.gd` | The new bake, pinned. New. |

**My call:** `riser_surface.gdshader` is a `git mv` of `hex_surface.gdshader` so the wall path
keeps its history; the lid is a new file.

---

### Task 1: Promote the spike into `test/prototypes/165-bare-hex-ground/`

The spike is untracked at `zz_spike/` in the repo root, outside the documented structural
directories, and `git clean -fdx` would destroy it. Everything after this task is judged
against its render, so it is promoted first. A prototype is a **self-contained Godot project**
(`test/prototypes/README.md`), so the game files it needs are copied in as a snapshot and
edited to stand alone.

**Files:**
- Create: `test/prototypes/165-bare-hex-ground/{project.godot,main.tscn,main.gd,README.md}`
- Create: `test/prototypes/165-bare-hex-ground/surface.gdshader` (from
  `zz_spike/spike_surface.gdshader`)
- Create: `test/prototypes/165-bare-hex-ground/{hex_space.gd,hex_space.tscn,hex_coordinates.gd,elevation.gd}`
  (snapshots of the `realm/` originals)
- Create: `test/prototypes/165-bare-hex-ground/gen_ground.py` (from
  `/tmp/claude-1000/-home-beebul-Workspace-cosmicparade/00cdb742-a081-4c00-ad96-fee42ff2c7ac/scratchpad/gen_ground.py`)
- Create: `test/prototypes/165-bare-hex-ground/loamy_{albedo,normal,orm}.png`,
  `cobble_{albedo,normal,orm,emission}.png`, `render_{loamy,mixed,stony}.png`, each with its
  `.import`
- Delete: `zz_spike/`

**Interfaces:**
- Produces: `test/prototypes/165-bare-hex-ground/render_loamy.png` — **the reference render**.
  Tasks 4 and 5 are judged by eye against it.
- Produces: `gen_ground.py`, the description of the result Task 4's graph has to match.

- [ ] **Step 1: Copy the assets and the generator in**

`loamy_*`, the three `render_*`, and `cobble_{albedo,normal,orm,emission}.png` from
`assets/realm/`, each with its `.import` sidecar. Drop `stony_*` and `mixed_*` maps: their
renders are the comparison evidence, the maps are not.

- [ ] **Step 2: Snapshot the four game files it needs**

`realm/hex_space.gd`, `realm/hex_space.tscn`, `realm/hex_coordinates.gd`,
`realm/elevation.gd`, unchanged except: delete the `Engine.is_editor_hint()` branch from
`HexSpace._ready` (it calls `BoardMaterial`, which the prototype does not carry) and point
`hex_space.tscn`'s script `ExtResource` at the local copy. Note both edits in the README.

Do **not** copy `realm_board.gd` — it reaches `RealmGeometry`, which reaches `PlacedWing` and
`WingShape`. `main.gd` instances the spaces itself, which is all the board did here.

- [ ] **Step 3: Write `surface.gdshader`**

`zz_spike/spike_surface.gdshader` with the two `#include` lines replaced by the uniform
declarations from `common/surface_sampler.gdshaderinc` and `common/surface_maps.gdshaderinc`,
hints and all, so the prototype has no `res://common/` mirror.

- [ ] **Step 4: Write `main.gd` and `main.tscn`**

`zz_spike/spike_render.gd` with two changes: build the radius-3 hex list inline instead of
through `RealmGeometry` (every `Vector2i(q, r)` with `HexCoordinates.distance` to the origin
≤ 3), and instance `hex_space.tscn` in a loop instead of calling `RealmBoard.build`. Keep the
camera, Sun, Fill and Environment constants exactly as they are — they are the realm's own
framing, which is what makes the render evidence. Keep the variant argument; only `loamy` has
maps, so default to it and print a clear error for the other two.

`main.tscn` is one `Node3D` with the script. `project.godot` follows
`test/prototypes/28-raised-hex-ground-legibility/project.godot`, with
`config/name="bare-hex-ground"` and `run/main_scene="res://main.tscn"`.

- [ ] **Step 5: Write `README.md`**

Follow `28-raised-hex-ground-legibility/README.md`: what it builds, how to re-run it, what the
render answered (the three rock proportions, the seam going readable once the web came off,
the tile size, the loam pass), and the two snapshot edits from Step 2. State plainly that
`render_loamy.png` is the bar the real material is matched against, and that the Python
generator describes the result rather than specifying the graph.

- [ ] **Step 6: Run the prototype**

Run: `"$GODOT" --path test/prototypes/165-bare-hex-ground --resolution 1600x900 main.tscn -- loamy`
Expected: it quits on its own and writes `render_loamy.png`. Open the PNG: a stepped hex
plateau, loam with rock outcrops and moss caps, hex lines readable, no see-through gaps. If the
project leaves `project.godot` or a `.uid` modified, that is Godot normalizing on first open —
commit it.

- [ ] **Step 7: Lint**

Run: `bash scripts/lint.sh`
Expected: no errors. GDScript under `test/prototypes/` is linted.

- [ ] **Step 8: Commit, and delete the spike**

```bash
git rm -r --cached --ignore-unmatch zz_spike 2>/dev/null; rm -rf zz_spike
git add test/prototypes/165-bare-hex-ground
git commit -m "Keep the bare-ground spike as the prototype behind the decision"
```

Expected: `git status` clean apart from the design doc's plan file.

---

### Task 2: Delete the rim break and the exposure pipeline

A revert of #165's `Break the board's outer lid into loose stones`, written forward. The break
eats the lid only; a hex is a hollow prism with outward-facing walls, so a break is a hole you
see the sky through with a glowing lip in front of it. Nothing about the board will vary with
what is beside a hex after this.

**Files:**
- Modify: `realm/hex_space.gd` — drop `_exposure`, `set_exposure`, `_add_vertex`'s `exposure`
  argument, UV2's second channel
- Modify: `realm/realm_board.gd` — drop `_refresh_exposure` and both call sites
- Modify: `realm/hex_surface.gdshader` — drop the `rim_break_width` uniform, the `exposure`
  varying, the `discard`
- Modify: `realm/board_material.gd` — drop `FURNITURE_FREE_MARGIN`, `RIM_BREAK_WIDTH`, the
  `rim_break_width` parameter
- Test: `test/unit/realm/test_hex_space.gd`, `test_realm_board.gd`, `test_board_material.gd`

**Interfaces:**
- Produces: `HexSpace._add_vertex(tool: SurfaceTool, vertex: Vector3, normal: Vector3) -> void`
  — three arguments, writing `set_uv2(Vector2(_top_height - vertex.y, 0.0))`.
- Produces: a `HexSpace` with no neighbour-dependent state at all.

- [ ] **Step 1: Delete the tests the feature owned**

From `test_hex_space.gd`: `test_an_exposed_edge_marks_only_its_own_two_corners`,
`test_exposure_survives_the_mesh_being_rebuilt`,
`test_a_space_with_no_exposure_set_is_interior_everywhere`.
From `test_realm_board.gd`: `_exposure_of`, `_pair`,
`test_a_hex_on_the_rim_is_exposed_on_the_edges_that_face_nothing`,
`test_the_hex_that_arrives_stops_its_neighbour_breaking_on_that_edge`,
`test_shrinking_the_board_exposes_a_hex_that_used_to_be_interior`,
`test_a_neighbour_off_the_mapping_s_fixed_points_pins_which_edge_faces_it`.
From `test_board_material.gd`: `test_the_rim_break_never_eats_ground_a_piece_can_stand_on`.

- [ ] **Step 2: Write the failing test that replaces them** (Review Focus 1)

In `test_realm_board.gd`:

```gdscript
## Nothing about a hex varies with what is beside it any more: #165's rim break is gone, and
## with it the only thing that ever asked. A wing joined to the core by a single edge used to
## be the hard case; now it is the same case as any other.
func test_a_lone_hex_is_built_no_differently_from_one_with_six_neighbours() -> void:
	var lone: RealmBoard = add_child_autofree(RealmBoard.new())
	lone.build([Vector2i.ZERO] as Array[Vector2i])
	var crowded: RealmBoard = add_child_autofree(RealmBoard.new())
	var hexes: Array[Vector2i] = [Vector2i.ZERO]
	for direction: Vector2i in HexCoordinates.DIRECTIONS:
		hexes.append(direction)
	crowded.build(hexes)
	var alone: Array = _arrays_of(lone, Vector2i.ZERO)
	var surrounded: Array = _arrays_of(crowded, Vector2i.ZERO)
	assert_eq(alone[Mesh.ARRAY_VERTEX], surrounded[Mesh.ARRAY_VERTEX], "same geometry")
	assert_eq(alone[Mesh.ARRAY_TEX_UV2], surrounded[Mesh.ARRAY_TEX_UV2], "same UV2")
```

with `_arrays_of(board: RealmBoard, hex: Vector2i) -> Array` returning
`board.hex_space(hex).get_node("MeshInstance3D").mesh.surface_get_arrays(0)`.

And in `test_hex_space.gd`, replacing the deleted exposure tests:

```gdscript
## UV2 carries one number now. The second channel was #165's exposure and nothing reads it.
func test_uv2_second_channel_carries_nothing() -> void:
	var space := _space(Vector2i(-1, 2), 3)
	var uv2: PackedVector2Array = (
		space.get_node("MeshInstance3D").mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV2]
	)
	for pair: Vector2 in uv2:
		assert_almost_eq(pair.y, 0.0, 0.0001)
```

- [ ] **Step 3: Run them to verify they fail**

Run: `bash scripts/test.sh realm/test_realm_board.gd`
Expected: FAIL — the lone hex's UV2 differs from the surrounded one on edge channels.

- [ ] **Step 4: Cut the machinery**

`hex_space.gd`: delete `_exposure` and `set_exposure`, drop `_add_vertex`'s fourth argument and
the `exposure` local in `_build_mesh`, write `0.0` as UV2's second component, and rewrite the
`_add_vertex` and lid-fan comments so neither mentions exposure.
`realm_board.gd`: delete `_refresh_exposure` and its calls in `build` and `set_hexes`.
`hex_surface.gdshader`: delete the `rim_break_width` uniform, the `exposure` varying and its
`vertex()` line, and the whole `stone`/`erosion`/`discard` block with its comment.
`board_material.gd`: delete `FURNITURE_FREE_MARGIN`, `RIM_BREAK_WIDTH` and the
`rim_break_width` parameter line, and the doc paragraph about the rim break.

- [ ] **Step 5: Run the suite**

Run: `bash scripts/test.sh`
Expected: all pass. `test_realm_board.gd`'s `GROUND_SHADER` constant and
`test_hex_space.gd`'s vertex-index assertions are untouched by this task — the fan is still
one triangle per edge.

- [ ] **Step 6: Lint and commit**

```bash
bash scripts/lint.sh
git add -A realm test/unit/realm
git commit -m "Drop the board's rim break, and the exposure that only fed it"
```

---

### Task 3: Commit the lid and the walls as two mesh surfaces

Two surfaces so each face can wear its own material in Task 5. `material_override` still covers
the whole mesh, so nothing about what is rendered changes here — only the split.

**Files:**
- Modify: `realm/hex_space.gd:114-140` (`_build_mesh`)
- Test: `test/unit/realm/test_hex_space.gd`

**Interfaces:**
- Produces: an `ArrayMesh` with surface 0 = the lid's six-triangle fan (18 vertices, all
  normals `Vector3.UP`) and surface 1 = the twelve wall triangles (36 vertices, all normals
  horizontal).
- Consumes: `_add_vertex(tool, vertex, normal)` from Task 2.

- [ ] **Step 1: Write the failing tests**

```gdscript
## Two surfaces, so the lid and the walls can wear different materials. Surface 0 is the lid:
## the shader that dresses it is the one a biome will replace.
func test_the_lid_is_surface_zero_and_the_walls_are_surface_one() -> void:
	var space := _space(Vector2i(1, -2), 2)
	var mesh: ArrayMesh = space.get_node("MeshInstance3D").mesh
	assert_eq(mesh.get_surface_count(), 2)
	var lid: PackedVector3Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_NORMAL]
	var walls: PackedVector3Array = mesh.surface_get_arrays(1)[Mesh.ARRAY_NORMAL]
	assert_eq(lid.size(), 18, "six triangles from the centre")
	assert_eq(walls.size(), 36, "two triangles per edge")
	for normal: Vector3 in lid:
		assert_almost_eq(normal.y, 1.0, 0.001, "a lid normal points up")
	for normal: Vector3 in walls:
		assert_almost_eq(normal.y, 0.0, 0.0001, "a wall normal is horizontal")


## A flat board still has walls: every hex drops to `BASE_Y` whatever its depth, so surface 1
## is never empty and the riser material is never dressing nothing.
func test_a_hex_at_depth_zero_still_has_a_wall_surface() -> void:
	var mesh: ArrayMesh = _space(Vector2i.ZERO, 0).get_node("MeshInstance3D").mesh
	assert_eq(mesh.get_surface_count(), 2)
	assert_eq(mesh.surface_get_arrays(1)[Mesh.ARRAY_VERTEX].size(), 36)
```

Then update every existing test in the file that reads `surface_get_arrays(0)` to ask the
surface it means: winding (`test_every_face_is_wound_so_it_is_not_culled`) runs over both;
`test_the_top_face_is_the_only_part_the_grout_gate_lets_through` becomes two loops, one per
surface, with no branch; `test_uv2_carries_how_far_each_vertex_falls_below_the_top_face` and
`test_raising_a_hex_does_not_move_its_top_face_sideways` run over both;
`test_the_top_face_falls_no_distance_at_all_below_itself` and
`test_uv2_second_channel_carries_nothing` read surface 0.

- [ ] **Step 2: Run them to verify they fail**

Run: `bash scripts/test.sh realm/test_hex_space.gd`
Expected: FAIL — `get_surface_count()` is 1.

- [ ] **Step 3: Split `_build_mesh`**

Two `SurfaceTool`s, the lid's committed first; `tool.commit(existing)` chains the second into
the same `ArrayMesh`. Keep both loops over the same six corners so the winding, normals and
UVs are what they already are.

- [ ] **Step 4: Run the suite**

Run: `bash scripts/test.sh`
Expected: all pass. `test_realm_board.gd`'s `_arrays_of` reads surface 0, which is now the lid
— still the right surface for that test's question.

- [ ] **Step 5: Lint and commit**

```bash
bash scripts/lint.sh
git add realm/hex_space.gd test/unit/realm/test_hex_space.gd
git commit -m "Commit a hex's lid and walls as two mesh surfaces"
```

---

### Task 4: Bake the ground material

The long task, and the one with the schedule risk: Material Maker's own nodes will not
reproduce the prototype's Python-generated maps, and re-baking includes a manual save in the
GUI. **Every number below is a target to match by eye against
`test/prototypes/165-bare-hex-ground/render_loamy.png`, not a value to reproduce.**

**Files:**
- Modify: `scripts/bake-materials.sh:41-44,138-161`
- Create: `assets/realm/ground.ptex`, `ground.ptex.size`, `ground.ptex.sha256`,
  `ground_{albedo,normal,orm}.png` + `.import`
- Create: `test/unit/realm/test_ground_assets.gd`

**Interfaces:**
- Produces: `res://assets/realm/ground_albedo.png`, `_normal.png`, `_orm.png`, each 512², with
  `orm.b` the rock mask, `orm.g` roughness and `orm.r` occlusion. Task 5's lid material loads
  these three and no emission map.

- [ ] **Step 1: Teach the bake script a per-graph size and an emissionless graph**

In `scripts/bake-materials.sh`: replace `TILE_SIZE=256` with a per-graph `size`, read from
`"$abs_ptex.size"` when that file exists and defaulting to 256, rejecting anything that is not
digits. Split `MAPS` into `REQUIRED_MAPS=(albedo normal orm)` and emission as optional: the
missing-map check covers only the required three, and the downsample loop skips an output the
exporter did not produce. Update the header comment: the export target and the map list stay
named here, the size moves beside the art.

- [ ] **Step 2: Write `assets/realm/ground.ptex.size`**

One line: `512`.

- [ ] **Step 3: Write the failing asset test**

`test/unit/realm/test_ground_assets.gd`, modelled on `test_cobble_assets.gd`:

```gdscript
const PTEX := "res://assets/realm/ground.ptex"
const MAPS := ["albedo", "normal", "orm"]
## The six stone colours, hand-copied from `test_cobble_assets.gd`'s palette. The lid's rock
## and the riser's rock are the same stone, and the top edge of every wall is where both bakes
## are visible at once.
const STONE := [
	Color(0.26, 0.25, 0.34), Color(0.34, 0.32, 0.42), Color(0.32, 0.36, 0.48),
	Color(0.44, 0.42, 0.52), Color(0.46, 0.40, 0.42), Color(0.58, 0.56, 0.64),
]
const LOAM_DRY := [
	Color(0.56, 0.47, 0.35), Color(0.62, 0.53, 0.40),
	Color(0.52, 0.44, 0.33), Color(0.66, 0.58, 0.45),
]
const LOAM_DAMP := [
	Color(0.38, 0.31, 0.24), Color(0.44, 0.36, 0.27),
	Color(0.33, 0.27, 0.21), Color(0.48, 0.40, 0.30),
]
const MOSS := Color(0.23, 0.40, 0.23)
```

Tests, each on the committed PNGs:

- `test_every_map_the_lid_samples_is_committed_at_its_own_scale` — the three maps load and are
  512 × 512. The lid's tile spans four world units where the cobble's spans two, at the same
  128 px per world unit.
- `test_the_bake_still_matches_the_graph_it_came_from` — the `.sha256` beside the graph is 64
  characters and equals `FileAccess.get_sha256` of the graph, with
  `test_cobble_assets.gd`'s two length guards so a missing file cannot agree with a missing
  hash.
- `test_the_lid_carries_no_emission_map` —
  `assert_false(ResourceLoader.exists("res://assets/realm/ground_emission.png"))`, because a
  lid's only light is its own boundary.
- `test_the_lid_and_the_riser_are_cut_from_the_same_stone` (Review Focus 5) — every colour in
  `STONE` holds more than 0.5% of `ground_albedo.png`'s texels, within the 0.006 tolerance
  `test_cobble_assets._palette_index` uses.
- `test_the_ground_is_its_palette_and_not_a_gradient` — the shares over
  `STONE + LOAM_DRY + LOAM_DAMP + [MOSS]` total more than 0.70, and each loam colour holds more
  than 2%.
- `test_most_of_the_surface_is_soil` — the share of texels whose `orm.b` exceeds 0.5 is between
  0.15 and 0.40. Flat sand with a few rocks on it and a busy pavement are both failures; about
  a fifth is the proportion the prototype settled.
- `test_the_rock_mask_is_a_mask_and_not_a_gradient` — more than 90% of `orm.b` texels are below
  0.15 or above 0.85. It is a mask that happens to ride in a linear-filtered map; the
  interpolation at a chunk's edge is accepted, a ramp is not.
- `test_moss_never_grows_on_the_soil` — every texel matching `MOSS` in the albedo has `orm.b`
  above 0.5 at the same coordinates. Moss takes the high points of the rock, and neither loam
  nor scree has height to be high on.
- `test_rock_is_the_smoothest_thing_up_there` — the mean `orm.g` over mask texels is lower than
  the mean over soil texels. Roughness is baked, ordered moss above loam above rock.

- [ ] **Step 4: Run it to verify it fails**

Run: `bash scripts/test.sh realm/test_ground_assets.gd`
Expected: FAIL — no `ground_albedo.png` exists.

- [ ] **Step 5: Build the graph in Material Maker**

Open `assets/realm/cobble.ptex` as the reference for how the stone palette is quantized —
`test_cobble_assets.gd` explains why the per-cell scalar is quantized *before* the palette is
read off it — then author `assets/realm/ground.ptex` to the spec's **The material** section:

- Loam over about four fifths of the surface, fine tesserae around 0.03 world units, two
  four-tone palettes chosen by a slow field over two scales so the soil drifts rather than
  blotching.
- Rock chunks about 0.33 world units across, each a few large tesserae from the six stone
  colours.
- Scree: single tesserae of stone colour in the loam, about 6% of the surface, thickest near a
  chunk.
- Moss: flat `MOSS`, hard-edged, per tessera, on the highest part of a chunk only.
- Normal from the chunks' own height — a bevel and a dome together, each chunk leaning its own
  way, with a small facet step per tessera.
- ORM: `r` the contact shadow where loam meets a chunk, `g` roughness, `b` the rock mask at 1
  on a chunk or a piece of scree and 0 on loam.

`test/prototypes/165-bare-hex-ground/gen_ground.py` is the description of the result. Its
`build()` is worth reading for what each field is doing and what order they are combined in; it
is not a node graph.

- [ ] **Step 6: Bake, re-import, render, adjust**

Run: `bash scripts/bake-materials.sh assets/realm/ground.ptex`
Expected: three maps at 512 × 512 and a `.sha256`, with no complaint about a missing emission
output.

Then copy the three maps into `test/prototypes/165-bare-hex-ground/` **temporarily** as
`loamy_*` and re-run the prototype to see the real bake on the real board; compare against the
committed `render_loamy.png`, adjust the graph, re-save in the GUI, re-bake. Restore the
committed `loamy_*` when the loop ends — the prototype records what was approved, not what was
built from it.

- [ ] **Step 7: Run the tests**

Run: `bash scripts/test.sh realm/test_ground_assets.gd`
Expected: PASS. A failure here is a statement about the graph, not about the test: the shares,
the mask's bimodality and the moss-on-rock rule are all things the spec decided.

- [ ] **Step 8: Lint and commit**

```bash
bash scripts/lint.sh
git add scripts/bake-materials.sh assets/realm test/unit/realm/test_ground_assets.gd
git commit -m "Bake the lid's loam, outcroppings, scree and moss"
```

Expected: `git status` clean — the `.import` and `.uid` sidecars are in the commit.

---

### Task 5: Two shaders, two materials, and the lid wearing the ground

**Files:**
- Create: `realm/hex_seam.gdshaderinc`, `common/surface_emission.gdshaderinc`,
  `realm/lid_surface.gdshader`
- Rename: `realm/hex_surface.gdshader` → `realm/riser_surface.gdshader` (`git mv`)
- Modify: `common/surface_maps.gdshaderinc`, `realm/board_material.gd`,
  `realm/hex_space.gd`, `realm/realm_board.gd`
- Test: `test/unit/common/test_surface_shader.gd`, `test/unit/realm/test_board_material.gd`,
  `test_hex_space.gd`, `test_realm_board.gd`, `test_surface_basis.gd`

**Interfaces:**
- Consumes: two mesh surfaces from Task 3; `ground_{albedo,normal,orm}.png` from Task 4.
- Produces: `BoardMaterial.create_lid() -> ShaderMaterial` and
  `BoardMaterial.create_riser() -> ShaderMaterial`; `create_ground()` is gone.
- Produces: `HexSpace.configure(space_hex: Vector2i, lid: Material, riser: Material) -> void`.
- Produces: new constants `BoardMaterial.LID_SEAM_FLOOR := 0.30`,
  `SEAM_ROCK_OCCLUSION := 0.85`, `LID_UV_SCALE := HexSpace.UV_SCALE * 0.5`, `GROUND` as the
  `"res://assets/realm/ground_%s.png"` pattern beside `COBBLE`.

**The uniform split.** `realm/hex_seam.gdshaderinc` declares exactly the six both shaders
use — `uv_scale`, `relief`, `grout_width` (keeping its `hint_range(0.0, 0.3)`), `seam_color`,
`seam_darkening`, `seam_floor` — and each material binds its own values, so the riser's wider
band arrives as `RISER_GROUT_WIDTH` through the same name and `riser_grout_width` disappears.
Lid-only: `hex_inradius`, `seam_rock_occlusion`. Riser-only: `hex_circumradius`,
`divine_energy`, `seam_energy`. **My call:** no `lid_` prefixes on the sampler names — each
shader is its own material, so the lid binds the ground maps to `albedo_texture`,
`normal_texture` and `orm_texture`.

**Why `surface_emission.gdshaderinc` splits out:** the lid samples normal and ORM but has no
web, and an include is only honest if every shader that takes it reads everything in it. The
two existing includes are already split along exactly this line.

- [ ] **Step 1: Write the failing include test**

In `test/unit/common/test_surface_shader.gd`, extend `INCLUDES` to four rows: the sampler
include's consumers become `common/surface.gdshader`, `realm/lid_surface.gdshader` and
`realm/riser_surface.gdshader`; `MAPS_INCLUDE` drops `emission_texture` and takes both board
shaders as consumers; a new `EMISSION_INCLUDE` holds `emission_texture` with the riser alone;
and a new `SEAM_INCLUDE := "res://realm/hex_seam.gdshaderinc"` holds the six shared uniforms
with both board shaders. Rewrite
`test_the_maps_that_carry_colour_are_filtered_differently_from_the_ones_that_do_not` to read
the emission hint from its own include. Update the file's doc comment: three includes, three
consumer sets, one hint each.

- [ ] **Step 2: Write the failing material tests**

Rewrite `test/unit/realm/test_board_material.gd`'s ground tests against the two materials:

```gdscript
func test_each_face_of_the_board_wears_its_own_shader() -> void:
	assert_eq(BoardMaterial.create_lid().shader, load("res://realm/lid_surface.gdshader"))
	assert_eq(BoardMaterial.create_riser().shader, load("res://realm/riser_surface.gdshader"))


## The lid is weathered ground and the riser is the same rock cut open, so they are two bakes.
func test_the_lid_wears_the_ground_bake_and_the_riser_the_cobble() -> void:
	var lid: Texture2D = BoardMaterial.create_lid().get_shader_parameter("albedo_texture")
	var riser: Texture2D = BoardMaterial.create_riser().get_shader_parameter("albedo_texture")
	assert_eq(lid.get_width(), 512, "the ground bake")
	assert_eq(riser.get_width(), 256, "the cobble bake")


## One tile of the lid spans four world units where a riser's spans two, so the chunk layout
## does not stamp once per hex. Derived from UV_SCALE, never written out.
func test_the_lid_tiles_over_twice_the_distance_a_riser_does() -> void:
	assert_almost_eq(
		BoardMaterial.create_lid().get_shader_parameter("uv_scale") as float,
		HexSpace.UV_SCALE * 0.5,
		0.0001
	)
	assert_almost_eq(
		BoardMaterial.create_riser().get_shader_parameter("uv_scale") as float,
		HexSpace.UV_SCALE,
		0.0001
	)


## A lid has no web behind its boundary, so its floor is the whole of its light and is much
## larger than the riser's. What stops it reading as neon piping is not a small number -- it is
## the rock breaking it, so the light comes up between the chunks.
func test_the_lid_seam_is_broken_by_the_rock_rather_than_kept_dim() -> void:
	var lid := BoardMaterial.create_lid()
	assert_gt(lid.get_shader_parameter("seam_floor") as float, 0.2, "it is the only light")
	var occlusion: float = lid.get_shader_parameter("seam_rock_occlusion")
	assert_gt(occlusion, 0.5, "a boundary crossing rock has to break, or it is a solid bar")
	assert_lt(occlusion, 1.0, "and not vanish, or the hex read goes with it")


func test_the_riser_floor_stays_small_because_it_is_added_to_a_bright_web() -> void:
	var riser := BoardMaterial.create_riser()
	assert_lt(riser.get_shader_parameter("seam_floor") as float, 0.1)
	assert_gt(riser.get_shader_parameter("seam_energy") as float, 1.0)


func test_the_risers_carry_a_wider_band_than_the_lids() -> void:
	assert_gt(
		BoardMaterial.create_riser().get_shader_parameter("grout_width") as float,
		BoardMaterial.create_lid().get_shader_parameter("grout_width") as float,
		"a riser band the width of a lid's reads as a hairline at the camera's angle"
	)
```

Keep, retargeted at whichever material owns the uniform: the inradius and circumradius
CIRCUMRADIUS tests, the `hint_range` ceiling test, the band-narrower-than-the-hex test, the
relief-is-a-constant test, `test_the_stone_under_a_seam_darkens_so_the_light_is_what_is_seen`,
and `test_nothing_tints_the_seam_into_the_albedo_any_more` against both shader sources. Delete
`test_the_ground_samples_every_map_the_bake_produces` and
`test_the_ground_no_longer_generates_its_own_texture`, replaced above; rewrite
`test_a_space_the_editor_preview_builds_gets_the_same_material` per Step 3.

- [ ] **Step 3: Write the failing space and board tests** (Review Focus 2 and 3)

In `test_hex_space.gd`, change `_space()` to
`space.configure(hex, BoardMaterial.create_lid(), BoardMaterial.create_riser())` and add:

```gdscript
## `material_override` covers a whole mesh, so the two faces are dressed per surface.
func test_each_surface_wears_the_material_for_the_face_it_is() -> void:
	var space := _space(Vector2i.ZERO, 2)
	var instance: MeshInstance3D = space.get_node("MeshInstance3D")
	assert_null(instance.material_override, "an override would cover both surfaces")
	var lid: ShaderMaterial = instance.get_surface_override_material(0)
	var riser: ShaderMaterial = instance.get_surface_override_material(1)
	assert_eq(lid.shader, load("res://realm/lid_surface.gdshader"))
	assert_eq(riser.shader, load("res://realm/riser_surface.gdshader"))


## Both materials are generated, so both are dropped before an editor save writes the scene
## and both come back after it. A missed one writes generated state into `hex_space.tscn`.
func test_neither_material_survives_into_a_saved_scene() -> void:
	var space := _space(Vector2i.ZERO, 2)
	var instance: MeshInstance3D = space.get_node("MeshInstance3D")
	space._clear_generated_state()
	assert_null(instance.mesh, "no mesh is written")
	assert_null(instance.get_surface_override_material(0), "nor the lid's material")
	assert_null(instance.get_surface_override_material(1), "nor the riser's")
	space._restore_generated_state()
	assert_not_null(instance.get_surface_override_material(0), "the lid comes back")
	assert_not_null(instance.get_surface_override_material(1), "and so does the riser")
```

`_clear_generated_state` runs before the mesh is null-checked, so the overrides have to be
cleared on the instance and remembered on the space; `set_surface_override_material` on a
surface index a null mesh does not have is what the restore path has to avoid, which is why the
restore sets the mesh first. Replace
`test_nothing_it_generates_survives_into_a_saved_scene` and
`test_the_geometry_comes_back_at_the_depth_it_had_before_the_save` with this pair.

In `test_realm_board.gd`, replace `GROUND_SHADER` and the two tests that read
`material_override` with reads of `get_surface_override_material(0)` and `(1)`, including
`test_a_space_added_without_a_build_first_is_grouted_too` — the editor's `set_hexes`-without-
`build` path has to build both materials.

Add, for `hex_space.tscn` opened on its own:

```gdscript
## `hex_space.tscn` opened as the edited scene draws a lone hex, so `_ready` builds both
## materials itself rather than waiting for a board that is not there.
func test_a_hex_scene_opened_on_its_own_dresses_both_of_its_surfaces() -> void:
	var space: HexSpace = add_child_autofree(preload("res://realm/hex_space.tscn").instantiate())
	space.configure(Vector2i.ZERO, BoardMaterial.create_lid(), BoardMaterial.create_riser())
	space.set_depth(0)
	var instance: MeshInstance3D = space.get_node("MeshInstance3D")
	for surface in 2:
		var material: ShaderMaterial = instance.get_surface_override_material(surface)
		assert_not_null(material, "surface %d is undressed" % surface)
		assert_not_null(
			material.get_shader_parameter("albedo_texture"), "surface %d has no texture" % surface
		)
```

- [ ] **Step 4: Split the basis test across the two shaders**

`test/unit/realm/test_surface_basis.gd` greps one shader source for both binormal branches.
Replace `SHADER` with the two paths and assert per file: `lid_surface.gdshader` contains
`vec3 binormal = vec3(0.0, 0.0, -1.0);` and `riser_surface.gdshader` contains
`binormal = vec3(0.0, 1.0, 0.0);`; neither contains `vec3(0.0, 0.0, 1.0)`. Keep
`test_godots_binormal_runs_against_the_texture_v_axis_and_not_along_it` exactly as it is — it
measures Godot, not the shader — and keep the doc comment's point that a mirrored relief is
something no render betrays.

- [ ] **Step 5: Run them all to verify they fail**

Run: `bash scripts/test.sh`
Expected: FAIL throughout — `create_lid` does not exist, neither shader file does, and
`configure` takes two arguments.

- [ ] **Step 6: Write the three includes**

`realm/hex_seam.gdshaderinc` with the six shared uniforms and a header saying why it exists
(the same reason `common/surface_maps.gdshaderinc` does: a uniform declared twice is one that
will eventually disagree with itself) and that `grout_width` is the band each face owns, not one
number for both. `common/surface_emission.gdshaderinc` with `emission_texture` and its
`source_color, filter_nearest_mipmap` hint, moved out of `surface_maps.gdshaderinc` with the
`adr/0001` reasoning that goes with it. Trim `surface_maps.gdshaderinc` to normal and ORM.

- [ ] **Step 7: Write `realm/riser_surface.gdshader`**

`git mv realm/hex_surface.gdshader realm/riser_surface.gdshader`, then cut it down to the wall
path: no `lid`/`reach` block, no `top` gate, no `mix(wall, lid, top)`, no lid UV branch — the
wall's own UV, tangent and binormal unconditionally. `riser_grout_width` becomes `grout_width`.
Include `hex_seam.gdshaderinc` and the three sampler includes. Behaviour and numbers are
unchanged; rewrite the header to say it dresses a cut face and that the lid is a different
material now, and keep the `1e-6` note only if the normalize it guarded is still conditional.

- [ ] **Step 8: Write `realm/lid_surface.gdshader`**

Samples the ground maps at the lid's own `uv_scale` from world `xz`; the boundary band from
`reach` against `hex_inradius - grout_width` with `step`, not `smoothstep`, as now;
`ALBEDO = mix(albedo, albedo * seam_darkening, seam)` where `albedo` has already been
multiplied by `orm.r`, which is what makes the contact shadow at a chunk's base read;
`EMISSION = seam_color * seam * seam_floor * (1.0 - seam_rock_occlusion * orm.b)` as the only
light on the face; `ROUGHNESS = orm.g` straight from the bake; the normal mapped through a
fixed basis of `tangent = vec3(1.0, 0.0, 0.0)` and `binormal = vec3(0.0, 0.0, -1.0)`, which is
Godot's own convention as `test_surface_basis.gd` measures it. No emission sampler, no `drop`,
no UV2, no wall branch, no `local_normal` — a lid's normal is always up. The rock mask is read
for one thing only: breaking the seam.

Header comment: why the web came off (the brightest gap in `cobble_emission.png` is linear blue
≈ 0.91, so a boundary built on it clipped to the same pixels as the stones beside it and
disappeared), and that the boundary deliberately does not bloom — `seam_color` at
`LID_SEAM_FLOOR` lands near 0.3 linear, under the `glow_hdr_threshold = 0.85` that
`test_realm_lighting.gd` pins, so a crisp unbloomed line reads as a seam in the rock while the
risers' web still burns.

- [ ] **Step 9: Split `BoardMaterial.create_ground`**

`create_lid()` and `create_riser()` in place of it, each setting every uniform its own shader
declares and nothing else. Add `LID_SEAM_FLOOR := 0.30`, `SEAM_ROCK_OCCLUSION := 0.85`,
`LID_UV_SCALE := HexSpace.UV_SCALE * 0.5` and `GROUND := "res://assets/realm/ground_%s.png"`;
rename `_ground_map` to take the pattern as well as the map name so both bakes load through one
`load` call and gdlint's `duplicated-load` has nothing to object to. Rewrite the class doc:
three entry points now, and why the lid's floor is six times the riser's.

- [ ] **Step 10: Take two materials through `HexSpace` and `RealmBoard`**

`HexSpace.configure(space_hex, lid, riser)` stores both and sets them with
`set_surface_override_material(0, lid)` and `(1, riser)`; `_clear_generated_state` and
`_restore_generated_state` drop and restore both, restoring the mesh before the overrides;
`_ready`'s editor branch builds both. `RealmBoard` holds `_lid_material` and `_riser_material`,
builds both where it built one, and passes both to `configure`.

- [ ] **Step 11: Run the suite**

Run: `bash scripts/test.sh`
Expected: all pass, including `test_surface_shader.gd`'s four-include table and
`test_realm_lighting.gd`'s untouched glow numbers.

- [ ] **Step 12: Render the real board and judge it** (goals 1–3, every anti-goal)

Point the prototype's `surface.gdshader`, `main.gd` and maps at nothing — instead run the game
itself: `"$GODOT" --path . realm/realm.tscn`, and look at the board at its own camera. The
questions are the spec's: does the ground read as sandy loam with rock pushing through it
without zooming in; is the hex boundary unmistakable on a flat board; does the board read as
one continuous surface rather than stamped tiles; is the boundary anything like neon piping; is
the tiling visible. If any answer is wrong, the fix is a number in `BoardMaterial` or the graph
in Task 4, not a new mechanism.

- [ ] **Step 13: Lint and commit**

```bash
bash scripts/lint.sh
git add -A common realm test/unit
git commit -m "Dress a hex's lid as weathered ground and its walls as cut rock"
```

Expected: `git status` clean, with the `.uid` sidecars for the two new includes and the new
shader in the commit.

---

## Self-Review

**Spec coverage.** Intent and the defect → Task 5 Steps 8, 12. The two shaders → Task 5. The
material → Task 4. The mesh and the materials → Tasks 3, 5. What this removes → Task 2. The
pipeline → Task 4 Steps 1, 2, 6. Acceptance → Task 1. My calls → Tasks 4, 5 (every number
appears in a test or a step). What's left to the builder → the graph's nodes (Task 4 Step 5),
how the two surfaces are committed (Task 3 Step 3), the rename (named as my call), which tests
move where (Task 5 Steps 1–4).

**Not covered, deliberately:** the spec's note that UV2 keeps being written for both surfaces
is in Task 2's Interfaces rather than a step, because it is the absence of a change.

**Type consistency.** `create_lid`/`create_riser`, `configure(hex, lid, riser)`,
`_add_vertex(tool, vertex, normal)`, `uv_scale`/`grout_width`/`seam_floor` as the names both
shaders share, `seam_rock_occlusion` lid-only, `LID_UV_SCALE`/`LID_SEAM_FLOOR`/
`SEAM_ROCK_OCCLUSION`/`GROUND` as the new constants — each used the same way everywhere it
appears.

**Review Focus coverage.** 1 → Task 2 Step 2. 2 and 3 → Task 5 Step 3. 4 → Task 3 Step 1.
5 → Task 4 Step 3.

**Risk.** Task 4 is the only task whose length is not under the builder's control: matching the
reference render through Material Maker's GUI is a bake-render-adjust loop with a manual save
in it. Nothing after it depends on the graph's internals, only on the three committed maps, so
a Task 4 that lands close-but-not-identical does not block Task 5.
