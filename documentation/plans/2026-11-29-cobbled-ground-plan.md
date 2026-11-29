# Cobbled, divinely-lit ground — implementation plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Replace the realm board's code-generated checker with a baked cobble material lit by divine power in every gap, brightest along hex boundaries, with the board's outer lid ending ragged rather than cut.

**Architecture:** A Material Maker graph is committed and baked to four maps; `realm/hex_surface.gdshader` samples them and keeps what a texture cannot know — the hex seam from #163, a per-face UV projection so risers do not smear, a tangent basis rebuilt from the face, and a rim break driven by per-edge exposure carried in UV2.y.

**Tech Stack:** Godot 4.7.2-stable (Forward+), GDScript, GUT 9.7.1, gdlint, Material Maker 1.7, Pillow.

**Spec:** `documentation/plans/2026-11-29-cobbled-ground-design.md`

## Global Constraints

- gdlint: `max-line-length: 100`, `max-public-methods: 40`, no `duplicated-load`.
- No shader may declare a texture filter hint of its own; hints live only in the `common/*.gdshaderinc` files, guarded by `test/unit/common/test_surface_shader.gd`.
- No uniform is given a default in a shader: `RenderingServer.shader_get_parameter_default` returns null headless, so a defaulted uniform is neither single-sourced nor testable. Every value comes from a `BoardMaterial` constant or `HexCoordinates.CIRCUMRADIUS`.
- Winding is clockwise and load-bearing (#150, #161): `geometric.dot(shading) < 0` for every triangle. `_build_mesh` may not reorder triangles.
- `.import` sidecars are committed. Textures import lossless with mipmaps.
- `FurnitureView` keeps `BoardMaterial.create()` and is not touched.
- Run tests with `bash scripts/test.sh <path under test/unit/>`; lint with `bash scripts/lint.sh`.

## Review Focus

1. **A hex at depth 0** has no risers, so the wall-UV branch never runs — the lid must still sample and seam correctly. *Task 3.*
2. **`set_hexes` shrinking the board** turns a formerly interior hex into a rim hex; its exposure must refresh, not just that of hexes newly added. *Task 5.*
3. **`set_depth` rebuilds the mesh**, and `_restore_generated_state` and `rebuild()` both call it — exposure must survive, so it is stored on `HexSpace`, not passed through once. *Task 5.*
4. **Edge index versus `DIRECTIONS` index.** `corner_offsets()` runs anticlockwise from 0° and `DIRECTIONS` runs the other way; edge `i`'s neighbour is `DIRECTIONS[(6 - i) % 6]`. Getting this wrong breaks the rim on the wrong edges and looks plausible. *Task 5.*
5. **The editor preview path.** `HexSpace._ready` and `RealmBoard._refresh_preview` build spaces under `@tool`; `create_ground()` now `load()`s PNGs rather than generating an image. *Task 2.*

---

### Task 1: Commit the material and the bake pipeline

**Files:**
- Create: `assets/realm/cobble.ptex`, `assets/realm/cobble.ptex.sha256`
- Create: `assets/realm/cobble_albedo.png`, `cobble_normal.png`, `cobble_emission.png`, `cobble_orm.png` (+ `.import` sidecars)
- Create: `scripts/bake-materials.sh`
- Modify: `.env.example`, `CONTRIBUTING.md`, `CLAUDE.md`
- Test: `test/unit/realm/test_cobble_assets.gd`

**Interfaces:**
- Consumes: nothing.
- Produces: the four texture paths above; `BoardMaterial` loads them in Task 2.

- [ ] **Step 1: Open `zz_spike/src/cobble-coarse.ptex` in the Material Maker GUI, save it, and use what it writes as `assets/realm/cobble.ptex`.** This is a manual step and the only one in the plan. The graph is hand-written JSON that has only reached the CLI exporter; the whole case for this approach is that it opens in the GUI. If the GUI rewrites it, that rewrite is the committed file.

- [ ] **Step 2: Vendor `scripts/bake-materials.sh` from `~/Workspace/material_maker_1_7_linux/mm-export.sh`**, reading the install path from a new `MATERIAL_MAKER` key in `.env` (beside `GODOT`), *verifying* `override.cfg` and `mm_wait_device.gd` are present rather than installing them, and adding a downsample of each exported map from 2048² to 256² with a box filter.

- [ ] **Step 3: Bake, and write the hash**

Run: `bash scripts/bake-materials.sh assets/realm/cobble.ptex`
Expected: four PNGs in `assets/realm/`, each 256×256, and `cobble.ptex.sha256` holding the graph's SHA-256.

- [ ] **Step 4: Write the failing tests**

```gdscript
const PTEX := "res://assets/realm/cobble.ptex"
const MAPS := ["albedo", "normal", "emission", "orm"]

func test_every_map_the_shader_samples_is_committed_at_tessera_scale() -> void:
	for map: String in MAPS:
		var texture: Texture2D = load("res://assets/realm/cobble_%s.png" % map)
		assert_not_null(texture, "%s is missing" % map)
		assert_eq(texture.get_width(), 256)
		assert_eq(texture.get_height(), 256)

func test_the_bake_still_matches_the_graph_it_came_from() -> void:
	assert_eq(
		FileAccess.get_sha256(ProjectSettings.globalize_path(PTEX)),
		FileAccess.get_file_as_string(PTEX + ".sha256").strip_edges(),
		"the graph moved and the textures did not -- re-run scripts/bake-materials.sh"
	)

func test_the_stones_are_the_palette_and_not_a_gradient() -> void:
	var image := (load("res://assets/realm/cobble_albedo.png") as Texture2D).get_image()
	var seen: Dictionary = {}
	for y in image.get_height():
		for x in image.get_width():
			seen[image.get_pixel(x, y).to_rgba32()] = true
	assert_lt(seen.size(), 400, "a quantized palette, not a continuous ramp")
```

- [ ] **Step 5: Run to verify they fail**

Run: `bash scripts/test.sh realm/test_cobble_assets.gd`
Expected: FAIL — the assets do not exist yet if Step 3 has not run, or the hash file is absent.

- [ ] **Step 6: Run to verify they pass, then lint**

Run: `bash scripts/test.sh realm/test_cobble_assets.gd && bash scripts/lint.sh`
Expected: PASS, lint clean.

- [ ] **Step 7: Document and commit.** `.env.example` gains `MATERIAL_MAKER`; `CONTRIBUTING.md` gains Pillow as a maintainer dependency and the "re-bake after editing the graph" line; `CLAUDE.md`'s structural table gains a line saying art sources live in `assets/<system>/` beside their bakes.

```bash
git add assets/realm scripts/bake-materials.sh .env.example CONTRIBUTING.md CLAUDE.md test/unit/realm/test_cobble_assets.gd
git commit -m "Commit the cobble graph, its bakes and the pipeline that makes them"
```

---

### Task 2: The board wears the baked cobble

**Files:**
- Create: `common/surface_maps.gdshaderinc`
- Modify: `realm/board_material.gd`, `realm/hex_surface.gdshader`
- Test: `test/unit/realm/test_board_material.gd`, `test/unit/common/test_surface_shader.gd`

**Interfaces:**
- Consumes: the four texture paths from Task 1.
- Produces: `BoardMaterial.create_ground()` with `albedo_texture`, `normal_texture`, `orm_texture`, `emission_texture` set; `BoardMaterial.UV_SCALE` is not introduced — the shader reads `uv_scale`, set from `HexSpace.UV_SCALE`.

- [ ] **Step 1: Write the failing tests**

```gdscript
func test_the_ground_samples_every_map_the_bake_produces() -> void:
	var material := BoardMaterial.create_ground()
	for parameter: String in ["albedo_texture", "normal_texture", "orm_texture", "emission_texture"]:
		assert_not_null(material.get_shader_parameter(parameter), parameter)

func test_the_ground_no_longer_generates_its_own_texture() -> void:
	var albedo: Texture2D = BoardMaterial.create_ground().get_shader_parameter("albedo_texture")
	assert_eq(albedo.get_width(), 256, "the baked cobble, not the 8px checker")

func test_the_shader_is_told_the_uv_scale_the_mesh_used() -> void:
	assert_almost_eq(
		BoardMaterial.create_ground().get_shader_parameter("uv_scale") as float,
		HexSpace.UV_SCALE, 0.0001, "the mesh and the shader cannot be allowed to disagree"
	)

func test_a_space_the_editor_preview_builds_gets_the_same_material() -> void:
	# `HexSpace._ready` and `RealmBoard._refresh_preview` build spaces under `@tool`, and
	# `create_ground` now loads imported PNGs where it used to generate an Image in memory.
	# A missing `.import` would leave the preview -- and this -- with a null texture.
	var space: HexSpace = add_child_autofree(preload("res://realm/hex_space.tscn").instantiate())
	space.configure(Vector2i.ZERO, BoardMaterial.create_ground())
	space.set_depth(0)
	var material: ShaderMaterial = space.get_node("MeshInstance3D").material_override
	assert_not_null(material.get_shader_parameter("albedo_texture"))
```

In `test_surface_shader.gd`, generalise the existing guard to a second include: `common/surface_maps.gdshaderinc` declares `normal_texture`, `orm_texture` and `emission_texture`, its consumers are `["res://realm/hex_surface.gdshader"]`, and no consumer of either include may contain a `filter_` hint of its own.

- [ ] **Step 2: Run to verify they fail**

Run: `bash scripts/test.sh realm/test_board_material.gd && bash scripts/test.sh common/test_surface_shader.gd`
Expected: FAIL — `normal_texture` is null and `surface_maps.gdshaderinc` does not exist.

- [ ] **Step 3: Create `common/surface_maps.gdshaderinc`** declaring the three non-albedo samplers: `normal_texture` and `orm_texture` as `filter_linear_mipmap` (interpolating a normal is correct), `emission_texture` as `source_color, filter_nearest_mipmap` (interpolating a tessera is not). A separate file from `surface_sampler.gdshaderinc` so `common/surface.gdshader`, which needs only albedo, does not gain three unused parameters on every furniture material.

- [ ] **Step 4: Rewrite `BoardMaterial`**, replacing `_tessera()` with `load()` of the four committed maps, keeping `create()` on `common/surface.gdshader` with its generated checker for furniture, and adding `uv_scale` from `HexSpace.UV_SCALE`.

- [ ] **Step 5: Have `hex_surface.gdshader` include `surface_maps.gdshaderinc`** and sample `albedo_texture` as it already does. No shading change in this task.

- [ ] **Step 6: Run the realm and common suites**

Run: `bash scripts/test.sh realm && bash scripts/test.sh common`
Expected: PASS. `test_furniture_view.gd` must still pass unchanged — furniture is not grouted and not cobbled.

- [ ] **Step 7: Commit**

```bash
git add common/surface_maps.gdshaderinc realm/board_material.gd realm/hex_surface.gdshader test/unit
git commit -m "Wear the baked cobble instead of a generated checker"
```

---

### Task 3: Risers stop smearing, and the stones gain relief

**Files:**
- Modify: `realm/hex_surface.gdshader`, `realm/board_material.gd`
- Test: `test/unit/realm/test_board_material.gd`

**Interfaces:**
- Consumes: Task 2's samplers and `uv_scale`.
- Produces: `BoardMaterial.RELIEF` and the `relief` uniform.

- [ ] **Step 1: Write the failing test**

```gdscript
func test_the_normal_map_strength_is_a_constant_and_not_a_shader_default() -> void:
	assert_almost_eq(
		BoardMaterial.create_ground().get_shader_parameter("relief") as float,
		BoardMaterial.RELIEF, 0.0001
	)
```

- [ ] **Step 2: Run to verify it fails**

Run: `bash scripts/test.sh realm/test_board_material.gd`
Expected: FAIL — `RELIEF` is not declared.

- [ ] **Step 3: Add the wall UV projection and the tangent basis to `fragment()`.** A `world_vertex` varying from `MODEL_MATRIX`; the lid keeps `world_vertex.xz * uv_scale` with tangent `+X` and binormal `+Z`; a wall uses `vec2(dot(world_vertex.xz, along), -world_vertex.y) * uv_scale` where `along` is the horizontal perpendicular of the face normal, with tangent `along` and binormal `-Y`. Sample `normal_texture`, scale its `xy` by `relief`, compose against the face basis and write `NORMAL` through `VIEW_MATRIX`, since `NORMAL` is view-space in `fragment()`. Set `ROUGHNESS` from `orm_texture.g`.

The working version of this is `zz_spike/cobble_spike.gdshader`, which was rendered and measured; the mesh carries no usable tangents, so `SurfaceTool.generate_tangents()` is not the answer here.

- [ ] **Step 4: Run tests, lint**

Run: `bash scripts/test.sh realm && bash scripts/lint.sh`
Expected: PASS, lint clean.

- [ ] **Step 5: Render the board and confirm no riser smears.** Flat hexes included — a depth-0 board exercises the lid branch only (Review Focus 1).

- [ ] **Step 6: Commit**

```bash
git add realm/hex_surface.gdshader realm/board_material.gd test/unit/realm/test_board_material.gd
git commit -m "Project a riser's UV along its wall and give the stones relief"
```

---

### Task 4: The divine power

**Files:**
- Modify: `realm/hex_surface.gdshader`, `realm/board_material.gd`, `realm/realm.tscn`
- Test: `test/unit/realm/test_board_material.gd`, `test/unit/realm/test_realm_lighting.gd`

**Interfaces:**
- Consumes: Task 3's shader.
- Produces: `BoardMaterial.SEAM_COLOR`, `SEAM_ENERGY`, `SEAM_FLOOR`, `DIVINE_ENERGY`, `SEAM_DARKENING`; `GROUT_COLOR` and the `grout_color` uniform are removed.

- [ ] **Step 1: Write the failing tests**

```gdscript
func test_the_seam_is_the_web_burning_harder_and_not_a_second_light() -> void:
	var material := BoardMaterial.create_ground()
	assert_gt(material.get_shader_parameter("seam_energy") as float, 1.0,
		"a hex boundary is where the pile is held together hardest")
	assert_lt(material.get_shader_parameter("seam_floor") as float, 0.1,
		"a solid bar along the rim reads as neon piping")

func test_the_stone_under_a_seam_darkens_so_the_light_is_what_is_seen() -> void:
	assert_lt(BoardMaterial.create_ground().get_shader_parameter("seam_darkening") as float, 1.0)

func test_nothing_tints_the_seam_into_the_albedo_any_more() -> void:
	var source := FileAccess.get_file_as_string("res://realm/hex_surface.gdshader")
	assert_false(source.contains("grout_color"), "replaced by seam_color, which is emissive")
	assert_null(BoardMaterial.create_ground().get_shader_parameter("grout_color"))
```

In `test_realm_lighting.gd`:

```gdscript
func test_emission_blooms_or_the_divine_power_is_only_flat_colour() -> void:
	var environment: Environment = _realm().get_node("WorldEnvironment").environment
	assert_true(environment.glow_enabled, "light that does not bloom does not read as light")
	assert_lt(environment.glow_hdr_threshold, 1.0, "or nothing on the board ever reaches it")
```

- [ ] **Step 2: Run to verify they fail**

Run: `bash scripts/test.sh realm/test_board_material.gd && bash scripts/test.sh realm/test_realm_lighting.gd`
Expected: FAIL — the constants do not exist and `glow_enabled` is false.

- [ ] **Step 3: Write the emission in `fragment()`**

`EMISSION = texture(emission_texture, uv).rgb * divine_energy * (1.0 + seam * seam_energy) + seam_color * seam * seam_floor`, and `ALBEDO = mix(albedo, albedo * seam_darkening, seam)`. `seam` is the existing `mix(max(corner, lip), lid, top)` from #163, unchanged.

- [ ] **Step 4: Set the constants** to the balance the renders settled: `DIVINE_ENERGY = 1.0`, `SEAM_ENERGY = 2.2`, `SEAM_FLOOR = 0.055`, `SEAM_DARKENING = 0.22`, `SEAM_COLOR = Color(0.35, 0.85, 1.0)`. Enable glow on `realm.tscn` at intensity 0.55, bloom 0.1, HDR threshold 0.85.

- [ ] **Step 5: Run tests, lint**

Run: `bash scripts/test.sh realm && bash scripts/lint.sh`
Expected: PASS, lint clean.

- [ ] **Step 6: Commit**

```bash
git add realm test/unit/realm
git commit -m "Light the gaps between stones, brightest where two hexes meet"
```

---

### Task 5: The board's rim ends like a rock

**Files:**
- Modify: `realm/hex_space.gd`, `realm/realm_board.gd`, `realm/hex_surface.gdshader`, `realm/board_material.gd`
- Test: `test/unit/realm/test_hex_space.gd`, `test/unit/realm/test_realm_board.gd`, `test/unit/realm/test_board_material.gd`

**Interfaces:**
- Consumes: Task 4's shader.
- Produces: `HexSpace.set_exposure(exposed: Array[bool]) -> void` (six entries, indexed by edge, edge `i` spanning `corner_offsets()[i]` to `[i + 1]`); `BoardMaterial.RIM_BREAK_WIDTH`.

- [ ] **Step 1: Write the failing tests**

```gdscript
# test_hex_space.gd
func test_an_exposed_edge_marks_only_its_own_two_corners() -> void:
	var space := _space(Vector2i.ZERO, 2)
	var exposed: Array[bool] = [true, false, false, false, false, false]
	space.set_exposure(exposed)
	var arrays: Array = space.get_node("MeshInstance3D").mesh.surface_get_arrays(0)
	var uv2: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV2]
	# Lid fan triangle 0 is (centre, corners[0], corners[1]) -- edge 0.
	assert_almost_eq(uv2[0].y, 0.0, 0.0001, "the hex centre is never exposed")
	assert_almost_eq(uv2[1].y, 1.0, 0.0001)
	assert_almost_eq(uv2[2].y, 1.0, 0.0001)
	assert_almost_eq(uv2[3].y, 0.0, 0.0001, "triangle 1 belongs to edge 1, which is interior")

func test_exposure_survives_the_mesh_being_rebuilt() -> void:
	# `set_depth` rebuilds the mesh, and `_restore_generated_state` and `RealmBoard.rebuild`
	# both call it. Exposure that only lived in the old arrays would silently vanish.
	var space := _space(Vector2i.ZERO, 1)
	space.set_exposure([true, true, false, false, false, false] as Array[bool])
	space.set_depth(3)
	var uv2: PackedVector2Array = (
		space.get_node("MeshInstance3D").mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV2]
	)
	assert_almost_eq(uv2[1].y, 1.0, 0.0001, "edge 0 is still exposed after the rebuild")

func test_a_space_with_no_exposure_set_is_interior_everywhere() -> void:
	var space := _space(Vector2i.ZERO, 0)
	for drop: Vector2 in space.get_node("MeshInstance3D").mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV2]:
		assert_almost_eq(drop.y, 0.0, 0.0001)
```

```gdscript
# test_realm_board.gd
func test_a_hex_on_the_rim_is_exposed_on_the_edges_that_face_nothing() -> void:
	var board := _board()
	board.build([Vector2i.ZERO, Vector2i(1, 0)] as Array[Vector2i])
	var uv2: PackedVector2Array = (
		board.hex_space(Vector2i.ZERO).get_node("MeshInstance3D")
		.mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV2]
	)
	# `corner_offsets()` runs anticlockwise from 0 degrees and `DIRECTIONS` runs the other
	# way, so edge `i`'s neighbour is `DIRECTIONS[(6 - i) % 6]`. (1, 0) is `DIRECTIONS[0]`,
	# which is edge 0 -- the one edge of the origin hex that must NOT break.
	assert_almost_eq(uv2[1].y, 0.0, 0.0001, "edge 0 faces its neighbour")
	assert_almost_eq(uv2[4].y, 1.0, 0.0001, "edge 1 faces nothing")

func test_shrinking_the_board_exposes_a_hex_that_used_to_be_interior() -> void:
	var board := _board()
	board.build([Vector2i.ZERO, Vector2i(1, 0)] as Array[Vector2i])
	board.set_hexes([Vector2i.ZERO] as Array[Vector2i])
	var uv2: PackedVector2Array = (
		board.hex_space(Vector2i.ZERO).get_node("MeshInstance3D")
		.mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV2]
	)
	assert_almost_eq(uv2[1].y, 1.0, 0.0001, "its neighbour left; edge 0 now faces nothing")
```

```gdscript
# test_board_material.gd
func test_the_rim_break_never_eats_ground_a_piece_can_stand_on() -> void:
	# Not an invented number: `FurnitureView.PRISM_INSET` leaves exactly this much of every
	# lid with no furniture geometry on it, and the break is bounded by that margin. The
	# board does not reference FurnitureView to get it (`adr/0018`), so this pins the
	# relationship instead -- if the inset moves, this fails rather than the rim quietly
	# starting to eat placeable ground.
	var inradius := HexCoordinates.CIRCUMRADIUS * sqrt(3.0) / 2.0
	assert_almost_eq(
		BoardMaterial.RIM_BREAK_WIDTH, (1.0 - FurnitureView.PRISM_INSET) * inradius, 0.0001
	)
	assert_gt(BoardMaterial.RIM_BREAK_WIDTH, BoardMaterial.GROUT_WIDTH * 4.0,
		"clamped to the grout band, no whole stone fits and the break is a hairline")
```

- [ ] **Step 2: Run to verify they fail**

Run: `bash scripts/test.sh realm/test_hex_space.gd && bash scripts/test.sh realm/test_realm_board.gd`
Expected: FAIL with "Invalid call. Nonexistent function 'set_exposure'".

- [ ] **Step 3: Add `set_exposure` to `HexSpace`**, storing into a `_exposure: Array[bool]` field defaulting to six `false`, and rebuilding the mesh. `_add_vertex` gains the edge's exposure as UV2.y; `_build_mesh` passes edge `i`'s exposure to the two corner vertices of each of its three triangles and 0.0 to the fan centre. Triangle order is not changed (#150, #161).

- [ ] **Step 4: Have `RealmBoard` compute exposure** in `_add_space` and again for every surviving space in `set_hexes`, from `_spaces` membership — edge `i` is exposed when `hex + HexCoordinates.DIRECTIONS[(6 - i) % 6]` is absent.

- [ ] **Step 5: Break the lid in the shader.** An `exposure` varying from UV2.y; `discard` where `exposure` scaled against the stone height from `orm_texture`/the albedo's own luminance exceeds a threshold, bounded so the break reaches no further in than `rim_break_width`. Whole stones drop out rather than the surface fading, which is why this is `discard` and not alpha. The lid only — a riser has no bottom face behind it and would show the skybox through the board.

- [ ] **Step 6: Run the full suite and lint**

Run: `bash scripts/test.sh && bash scripts/lint.sh`
Expected: PASS, lint clean.

- [ ] **Step 7: Render the board and confirm the rim reads as a rock that ends**, and that a hex exposed on five edges still shows its whole placeable lid.

- [ ] **Step 8: Commit**

```bash
git add realm test/unit/realm
git commit -m "Break the board's outer lid into loose stones"
```

---

### Task 6: Remove the spike

**Files:**
- Delete: `zz_spike/`

- [ ] **Step 1: Confirm nothing in `realm/` or `test/` references `zz_spike`**

Run: `grep -rn "zz_spike" --include=*.gd --include=*.gdshader --include=*.tscn . | grep -v '^./zz_spike'`
Expected: no output.

- [ ] **Step 2: Delete it and commit**

```bash
rm -rf zz_spike && git add -A && git commit -m "Remove the cobble spike now its graph and bakes are committed"
```
