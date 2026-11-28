# Hex Edge Grout Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Draw a dark grout band inside every hex's own rim on the realm board, so each hex reads as a distinct cell.

**Architecture:** A new `realm/hex_surface.gdshader` measures each fragment's reach toward the hex boundary from model-space position — three dot products, since a flat-top hexagon is the intersection of three slabs — and mixes `ALBEDO` toward a grout colour past a threshold, gated on the model-space normal so risers are untouched. The sampler declaration moves to a `.gdshaderinc` that both the shared shader and the new one include, so the `filter_nearest_mipmap` hint keeps one source of truth. `BoardMaterial` gains a second entry point; `FurnitureView` keeps the first.

**Tech Stack:** Godot 4.7.2-stable, GDScript, Godot shading language, GUT 9.7.1.

**Spec:** `documentation/plans/2026-11-28-hex-edge-grout-design.md`

## Global Constraints

- Godot **4.7.2-stable**. Run tests with `bash scripts/test.sh <path relative to test/unit/>`; lint with `bash scripts/lint.sh`.
- gdlint: `max-line-length: 100`, tabs for indentation. Lint must pass before every commit — the pre-push hook enforces it.
- No new `class_name` is added, so `bash scripts/import.sh` is not needed.
- `HexCoordinates.CIRCUMRADIUS` is the single source of truth for hex size. No shader or test may hard-code a hex dimension derived from it.
- `BoardMaterial.GROUT_WIDTH` is **0.08**; `GROUT_COLOR` is a dark violet-grey. Grout is **lit**, not unshaded. The shader declares no defaults — the material is the only source for every uniform.
- Branch per `CONTRIBUTING.md → Branches`: topic prefix, issue number fused into the slug. Full PR metadata (labels, assignee, milestone, project + Status) applied when the PR opens.
- Never merge the PR.

## Review Focus

1. **A riser whose whole side face turns grout-coloured.** Every riser fragment sits exactly on the hex boundary, so without the normal gate the band swallows the side and speckles at the equality. Pinned in Task 2 by asserting the mesh invariant the gate relies on: top-fan normals are exactly `Vector3.UP`, riser normals are horizontal.
2. **The furniture prism grouted at the wrong radius.** `FurnitureView` insets its hexes by `PRISM_INSET = 0.7`, so the board's inradius would put a band *inside* the prism's face rather than at its rim. Pinned in Task 3.
3. **`grout_width` at or past `hex_inradius`**, which makes `step()` return 1 everywhere and grouts the whole hex. Pinned in Task 2, both for the shipped value and for the widest the inspector's hint range allows.
4. **A raised hex losing its grout.** The shader reads only `xz`, so depth must not move the top face sideways. Pinned in Task 2.
5. **`CIRCUMRADIUS` changing and the shader not following.** Pinned in Task 2 by deriving the expected inradius from `HexCoordinates` in the assertion rather than writing a number.

---

### Task 1: Move the sampler declaration into an include

**Files:**
- Create: `common/surface_sampler.gdshaderinc`
- Modify: `common/surface.gdshader`
- Test: `test/unit/common/test_surface_shader.gd` (create)

**Interfaces:**
- Produces: `res://common/surface_sampler.gdshaderinc`, declaring `uniform sampler2D albedo_texture : source_color, filter_nearest_mipmap;` and nothing else.

- [ ] **Step 1: File the issue and branch**

Open a GitHub issue describing the gap — the board draws no hex edges because UVs come from world position, so neighbouring hexes share one continuous tessera field — and link both the design doc and this plan. Then branch `feature/<issue>-grout-the-hex-edges`.

- [ ] **Step 2: Commit the design doc and this plan**

```bash
git add documentation/plans/2026-11-28-hex-edge-grout-design.md documentation/plans/2026-11-28-hex-edge-grout-plan.md
git commit -m "Design grout for the hex edges"
```

- [ ] **Step 3: Write the failing test**

In `test/unit/common/test_surface_shader.gd`:

```gdscript
func test_the_filter_hint_lives_in_one_include_both_shaders_can_share() -> void:
	var include := FileAccess.get_file_as_string("res://common/surface_sampler.gdshaderinc")
	assert_string_contains(include, "filter_nearest_mipmap")
	var shared := FileAccess.get_file_as_string("res://common/surface.gdshader")
	assert_string_contains(shared, "#include \"res://common/surface_sampler.gdshaderinc\"")
	assert_false(
		shared.contains("filter_nearest_mipmap"),
		"the hint must not be declared twice: the include is the one source of truth"
	)


func test_the_shared_shader_still_exposes_the_texture_it_samples() -> void:
	var shader: Shader = load("res://common/surface.gdshader")
	var names: Array = RenderingServer.get_shader_parameter_list(shader.get_rid()).map(
		func(parameter: Dictionary) -> String: return parameter["name"]
	)
	assert_has(names, "albedo_texture")
```

- [ ] **Step 4: Run it and confirm it fails**

Run: `bash scripts/test.sh common/test_surface_shader.gd`
Expected: FAIL — the include file does not exist, so `get_file_as_string` returns empty.

- [ ] **Step 5: Create the include and rewrite the shared shader to use it**

`common/surface_sampler.gdshaderinc` holds only the `albedo_texture` uniform, with a comment carrying the reason the existing shader's header gives for the hint. `common/surface.gdshader` keeps its header comment and its `fragment()`, replacing its own uniform line with the `#include`.

- [ ] **Step 6: Run the test and the whole suite**

Run: `bash scripts/test.sh common/test_surface_shader.gd` then `bash scripts/test.sh`
Expected: PASS, and no existing test regresses — `test_board_material.gd` still resolves the shared shader.

- [ ] **Step 7: Lint and commit**

```bash
bash scripts/lint.sh
git add common/surface_sampler.gdshaderinc common/surface.gdshader test/unit/common/test_surface_shader.gd
git commit -m "Hold the texture filter hint in one shader include"
```

---

### Task 2: The hex surface shader and the ground material

**Files:**
- Create: `realm/hex_surface.gdshader`
- Modify: `realm/board_material.gd`
- Test: `test/unit/realm/test_board_material.gd`, `test/unit/realm/test_hex_space.gd`

**Interfaces:**
- Consumes: `res://common/surface_sampler.gdshaderinc` from Task 1.
- Produces: `BoardMaterial.create_ground() -> ShaderMaterial`, carrying `res://realm/hex_surface.gdshader` with `albedo_texture`, `hex_inradius`, `grout_width` and `grout_color` all set. `BoardMaterial.create()` is unchanged. New constants on `BoardMaterial`: `GROUT_WIDTH := 0.08`, `GROUT_COLOR := Color(0.14, 0.12, 0.2)`. Shader uniforms: `hex_inradius: float`, `grout_width: float`, `grout_color: vec3`.

- [ ] **Step 1: Write the failing tests**

In `test/unit/realm/test_board_material.gd`:

```gdscript
func test_the_ground_uses_the_hex_shader_that_grouts_its_edges() -> void:
	var material := BoardMaterial.create_ground()
	assert_eq(material.shader, load("res://realm/hex_surface.gdshader"))
	assert_not_null(material.get_shader_parameter("albedo_texture"))


func test_the_grout_sits_at_the_hex_edge_circumradius_puts_it_at() -> void:
	var material := BoardMaterial.create_ground()
	assert_almost_eq(
		material.get_shader_parameter("hex_inradius") as float,
		HexCoordinates.CIRCUMRADIUS * sqrt(3.0) / 2.0,
		0.0001,
		"the band must follow CIRCUMRADIUS, not a copied number"
	)


func test_the_grout_is_narrower_than_the_hex_so_it_reads_as_a_band() -> void:
	var material := BoardMaterial.create_ground()
	assert_lt(
		material.get_shader_parameter("grout_width") as float,
		material.get_shader_parameter("hex_inradius") as float,
		"a band as wide as the inradius grouts the whole hex"
	)


func test_the_width_cannot_be_dialled_past_the_hex_in_the_inspector() -> void:
	var shader: Shader = BoardMaterial.create_ground().shader
	var widths: Array = RenderingServer.get_shader_parameter_list(shader.get_rid()).filter(
		func(parameter: Dictionary) -> bool: return parameter["name"] == "grout_width"
	)
	var ceiling: float = (widths[0]["hint_string"] as String).split(",")[1].to_float()
	assert_lt(ceiling, HexCoordinates.CIRCUMRADIUS * sqrt(3.0) / 2.0)


func test_furniture_keeps_the_plain_surface_shader() -> void:
	assert_eq(BoardMaterial.create().shader, load("res://common/surface.gdshader"))
```

In `test/unit/realm/test_hex_space.gd`:

```gdscript
func test_the_top_face_is_the_only_part_the_grout_gate_lets_through() -> void:
	var space := _space(Vector2i(1, -2), 2)
	var mesh: ArrayMesh = space.get_node("MeshInstance3D").mesh
	var arrays: Array = mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var top := Elevation.height_for_depth(2)
	for i in vertices.size():
		var on_top := is_equal_approx(vertices[i].y, top) and normals[i].y > 0.5
		var on_riser := is_equal_approx(normals[i].y, 0.0)
		assert_true(
			on_top or on_riser,
			"vertex %d has normal %v: the shader gates grout on normal.y" % [i, normals[i]]
		)
		if on_top and normals[i].y > 0.5:
			assert_eq(normals[i], Vector3.UP, "a top normal must be exactly up")


func test_raising_a_hex_does_not_move_its_top_face_sideways() -> void:
	var flat := _space(Vector2i.ZERO, 0)
	var raised := _space(Vector2i.ZERO, 4)
	var flat_vertices: PackedVector3Array = (
		flat.get_node("MeshInstance3D").mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	)
	var raised_vertices: PackedVector3Array = (
		raised.get_node("MeshInstance3D").mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	)
	for i in 18:
		assert_almost_eq(raised_vertices[i].x, flat_vertices[i].x, 0.0001)
		assert_almost_eq(raised_vertices[i].z, flat_vertices[i].z, 0.0001)
```

- [ ] **Step 2: Run them and confirm they fail**

Run: `bash scripts/test.sh realm/test_board_material.gd` then `bash scripts/test.sh realm/test_hex_space.gd`
Expected: the `test_board_material.gd` additions FAIL on `create_ground` not existing; the `test_hex_space.gd` additions should PASS already, since they pin invariants the current mesh happens to hold. If either of those two fails, stop — the shader's normal gate or its `xz`-only reading is unsound and the design needs revisiting before any shader is written.

- [ ] **Step 3: Write `realm/hex_surface.gdshader`**

Take the sketch in the spec's "The how, as decided" section, with one correction and one note.

The correction: declare all three uniforms **without initialisers** — `uniform float hex_inradius;`, `uniform float grout_width : hint_range(0.0, 0.3);`, `uniform vec3 grout_color : source_color;`. The spec's sketch defaults `hex_inradius` to `0.8660254`, which is a second copy of a number `HexCoordinates.CIRCUMRADIUS` owns, and a shader default cannot be read back headless (`RenderingServer.shader_get_parameter_default` returns null with no rendering server), so a defaulted uniform is neither single-sourced nor testable. The material is the only source for all three.

The note: `point` is `local_vertex.xz`, so `point.y` is the hex's **z** axis and the `vec2(0.0, 1.0)` dot reduces to `abs(point.y)` — keep a comment saying so, because it reads like a mistake. Carry a header comment explaining why the normal gate exists, not just what it does.

- [ ] **Step 4: Implement `BoardMaterial.create_ground() -> ShaderMaterial` in `realm/board_material.gd`**

Reuse the existing texture generation rather than duplicating it — extract the `Image` build into a private static helper both entry points call. Set `hex_inradius` from `HexCoordinates.CIRCUMRADIUS * sqrt(3.0) / 2.0`, `grout_width` from `GROUT_WIDTH` and `grout_color` from `GROUT_COLOR`. Update the class doc to say which entry point is the ground and which is everything else, and why the ground's numbers live here rather than in the shader.

- [ ] **Step 5: Run both test files and the whole suite**

Run: `bash scripts/test.sh realm/test_board_material.gd`, then `bash scripts/test.sh`
Expected: PASS, nothing regressed.

- [ ] **Step 6: Lint and commit**

```bash
bash scripts/lint.sh
git add realm/hex_surface.gdshader realm/board_material.gd test/unit/realm/test_board_material.gd test/unit/realm/test_hex_space.gd
git commit -m "Grout the hex edges in a shader of the board's own"
```

---

### Task 3: Put the ground material on the board

**Files:**
- Modify: `realm/realm_board.gd:46`, `realm/realm_board.gd:103`, `realm/hex_space.gd:41`
- Test: `test/unit/realm/test_realm_board.gd`, `test/unit/realm/test_furniture_view.gd`

**Interfaces:**
- Consumes: `BoardMaterial.create_ground()` from Task 2.

- [ ] **Step 1: Write the failing tests**

In `test/unit/realm/test_realm_board.gd`:

```gdscript
func test_every_space_it_builds_wears_the_grouted_ground_material() -> void:
	var board := autofree(RealmBoard.new())
	add_child(board)
	board.build([Vector2i.ZERO, Vector2i(1, 0)] as Array[Vector2i])
	for hex: Vector2i in [Vector2i.ZERO, Vector2i(1, 0)]:
		var instance: MeshInstance3D = board.hex_space(hex).get_node("MeshInstance3D")
		assert_eq(
			(instance.material_override as ShaderMaterial).shader,
			load("res://realm/hex_surface.gdshader"),
			"hex %v is not grouted" % hex
		)


func test_a_space_that_arrives_later_is_grouted_too() -> void:
	var board := autofree(RealmBoard.new())
	add_child(board)
	board.set_hexes([Vector2i(3, -1)] as Array[Vector2i])
	var instance: MeshInstance3D = board.hex_space(Vector2i(3, -1)).get_node("MeshInstance3D")
	assert_eq(
		(instance.material_override as ShaderMaterial).shader,
		load("res://realm/hex_surface.gdshader")
	)
```

In `test/unit/realm/test_furniture_view.gd`:

```gdscript
func test_a_placed_piece_is_not_grouted_at_the_board_hex_radius() -> void:
	var view := autofree(FurnitureView.new())
	add_child(view)
	view.show_placements(_one_placement(), [] as Array[InfluenceZone])
	var instance := _mesh_instance_of(view)
	assert_eq(
		(instance.material_override as ShaderMaterial).shader,
		load("res://common/surface.gdshader"),
		"the prism is inset by PRISM_INSET, so the board's inradius would band its face"
	)
```

Reuse the placement and mesh-reaching helpers already in `test_furniture_view.gd`; add `_mesh_instance_of` only if no equivalent exists.

- [ ] **Step 2: Run them and confirm the board ones fail**

Run: `bash scripts/test.sh realm/test_realm_board.gd` then `bash scripts/test.sh realm/test_furniture_view.gd`
Expected: the two board tests FAIL asserting the shared shader where the hex shader is wanted; the furniture test PASSES already and is there to stay green.

- [ ] **Step 3: Switch the board's three call sites to `create_ground()`**

`realm/realm_board.gd:46` and `:103`, and `realm/hex_space.gd:41`'s standalone-edit preview, since a hex opened on its own is still a hex. `realm/furniture_view.gd:27` stays on `create()`.

- [ ] **Step 4: Run the whole suite**

Run: `bash scripts/test.sh`
Expected: PASS.

- [ ] **Step 5: Render the board before and after**

Open `realm/realm.tscn` with a few hexes raised, save a PNG from a camera that sees both flat and raised ground, and keep the pair for the PR. This is the only check on how the grout actually looks; no test covers it.

- [ ] **Step 6: Lint, commit, and open the PR**

```bash
bash scripts/lint.sh
git add realm/realm_board.gd realm/hex_space.gd test/unit/realm/test_realm_board.gd test/unit/realm/test_furniture_view.gd
git commit -m "Wear the grouted ground material on every board space"
```

Open the PR closing the issue from Task 1, with the before/after renders in the body, labels `enhancement` + `area:realm`, assignee, the realm milestone, and the project board at Status `In Progress`.
