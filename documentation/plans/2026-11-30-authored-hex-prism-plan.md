# Authored Hex Prism Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Replace `HexSpace`'s hand-written `SurfaceTool` prism with two meshes baked from a CSG scene a maintainer can open and reshape, and reduce a hex's height to a node transform.

**Architecture:** One authoring scene holds two independent CSG trees, `Lid` and `Riser`, each a hexagonal prism standing on its top face at local y = 0. A bake script walks each tree, drops every exactly-horizontal face, and commits the result as an `ArrayMesh`. `hex_space.tscn` carries two `MeshInstance3D` children pointing at those meshes; `set_depth` sets the body's `position.y` and the riser's `scale.y` and builds nothing.

**Tech Stack:** Godot 4.7.2-stable Forward+, GDScript, GUT 9.7.1, gdlint (`max-line-length: 100`), bash.

**Spec:** `documentation/plans/2026-11-29-authored-hex-prism-design.md`

## Global Constraints

- Godot **4.7.2-stable**, Forward+. GDScript with static types. `gdlint` clean; `max-line-length: 100`.
- Every script declares a `class_name`, with one exception: an autoload declares none. No autoload here.
- `.uid` and `.import` sidecars are committed. A new `.res` or `.gd` brings its `.uid`.
- `HexCoordinates.CIRCUMRADIUS` is **the single source of truth for hex size**. No committed file holds a second copy of it, and no committed file encodes `HexSpace.BASE_Y`.
- `adr/0014`: a hex's height is derived from the influence on it. Nothing authored encodes a height.
- **Branch from `feature/165-cobbled-divinely-lit-ground`, not from `main`.** Tasks 4 and 5 modify `realm/riser_surface.gdshader`, `realm/lid_surface.gdshader`, `BoardMaterial.create_lid` and `LID_UV_SCALE`, none of which exist on `main` — they arrive with #165 (PR #167). Off `main` those tasks would have nothing to modify. Name per `CONTRIBUTING.md → Branches`: `feature/<issue>-authored-hex-prism`. The PR stacks on #167, or retargets `main` once #167 merges. Never merge the PR. Apply full PR metadata on open.
- Tests live in `test/unit/realm/`, extend `GutTest`, and run with `bash scripts/test.sh realm/<file>.gd`. After adding a `class_name`, run `bash scripts/import.sh` before testing.
- `test/hooks/pre_run_hook.gd` reports an unloadable test file as a failure of `test_all_test_scripts_load`; a `Parse Error` earlier in the log is the real cause.
- Lint and format exclude `.claude/` and `.agents/`. Do not add exclusions.

## Review Focus

Five conditions the spec implies that no task's own tests exercise, most likely to bite first. Each gets its test in the task that owns the code.

1. **A re-bake after `CIRCUMRADIUS` changes.** The authored polygon is a literal; changing the constant must fail loudly rather than leave the art a hex of the old size. → Task 3.
2. **A sloped authored face.** The bake drops exactly-horizontal normals; a bevel or taper is sloped and must survive, and must still give the riser shader a non-degenerate frame. → Task 3.
3. **A hex at depth 0.** The riser still has to exist and reach `BASE_Y`, which is where `scale.y` is largest, not smallest. → Task 4.
4. **An editor save mid-preview.** `position.y` and `Riser.scale.y` are derived and would otherwise land in `hex_space.tscn`, while the two meshes must survive. → Task 4.
5. **A bake run against an empty CSG result.** CSG defers mesh updates to end of frame; baking too early returns empty data and would silently commit an empty mesh. → Task 2.

---

## File Structure

| File | Responsibility |
|---|---|
| `assets/realm/hex_prism_source.tscn` | **New.** Authoring only, never instanced. Two `CSGCombiner3D` roots, `Lid` and `Riser`, each with one rotated `CSGPolygon3D`. The file a maintainer opens. |
| `assets/realm/hex_lid.res`, `hex_riser.res` | **New.** The committed bakes. |
| `scripts/bake_hex_prism.gd` | **New.** The runner: loads the source, awaits a frame, bakes both roots, filters faces, saves. Owns the filter because the filter is part of the bake. |
| `scripts/bake-meshes.sh` | **New.** Drives Godot headless on the runner. Sibling to `bake-materials.sh`. |
| `realm/hex_space.tscn` | Gains `Lid` and `Riser`; loses the single `MeshInstance3D`. |
| `realm/hex_space.gd` | Loses `_build_mesh`, `_add_vertex`, `_dress`, `UV_SCALE`. `set_depth` sets two transforms. |
| `realm/riser_surface.gdshader` | `drop` from `MODEL_MATRIX[3].y` instead of `UV2.x`. |
| `realm/board_material.gd` | `LID_UV_SCALE` stops deriving from `HexSpace.UV_SCALE`. |
| `test/unit/realm/test_hex_prism_assets.gd` | **New.** The bake's contract: footprint, filter, re-bake parity. |
| `test/unit/realm/test_hex_space.gd` | Rewritten around two nodes and two transforms. |
| `test/unit/realm/test_realm_board.gd` | `_assert_grouted` and `_arrays_of` reach the old single mesh. |

Task 1 is the authoring scene and nothing else, so a reviewer can reject the shape without rejecting the pipeline. Task 2 is the pipeline. Task 3 is the contract tests, which need both. Tasks 4 and 5 are the runtime, split because the shader change can be rejected independently of the node restructure.

---

### Task 1: The authoring scene

**Files:**
- Create: `assets/realm/hex_prism_source.tscn`
- Test: `test/unit/realm/test_hex_prism_assets.gd`

**Interfaces:**
- Produces: a scene whose root is a `Node3D` named `HexPrismSource` with two `CSGCombiner3D` children named exactly `Lid` and `Riser`. Each holds one `CSGPolygon3D` child named `Shape`, with `smooth_faces = false`, `rotation_degrees = Vector3(-90, 0, 0)`, and `polygon` set to the six corners of a hexagon of radius 1.0 taken at 60° steps from +X. `Lid/Shape.depth = 0.05`; `Riser/Shape.depth = 1.0`.

- [ ] **Step 1: Write the failing test**

```gdscript
const SOURCE := "res://assets/realm/hex_prism_source.tscn"

func test_the_authoring_scene_holds_one_csg_tree_per_face() -> void:
	var root: Node3D = autofree((load(SOURCE) as PackedScene).instantiate())
	for face: String in ["Lid", "Riser"]:
		var tree: CSGCombiner3D = root.get_node(face)
		assert_not_null(tree, "%s is missing" % face)
		var shape: CSGPolygon3D = tree.get_node("Shape")
		assert_false(shape.smooth_faces, "%s must bake flat normals" % face)
		assert_eq(shape.polygon.size(), 6, "%s is a hexagon" % face)
		# -90 about X sends +Z to -Y, so `depth` extrudes downward and the polygon
		# plane becomes the face's top at local y = 0.
		assert_almost_eq(shape.rotation_degrees.x, -90.0, 0.001, face)

func test_the_authored_hexagon_is_the_projects_own_hex() -> void:
	var root: Node3D = autofree((load(SOURCE) as PackedScene).instantiate())
	var polygon: PackedVector2Array = root.get_node("Lid/Shape").polygon
	for i in 6:
		var angle := deg_to_rad(60.0 * i)
		var expected := Vector2(cos(angle), sin(angle)) * HexCoordinates.CIRCUMRADIUS
		assert_almost_eq(polygon[i].x, expected.x, 0.0001, "corner %d x" % i)
		assert_almost_eq(polygon[i].y, expected.y, 0.0001, "corner %d y" % i)
```

- [ ] **Step 2: Run the tests to verify they fail**

Run: `bash scripts/test.sh realm/test_hex_prism_assets.gd`
Expected: FAIL — the scene does not exist, so `load` returns null and instantiate errors.

- [ ] **Step 3: Author `assets/realm/hex_prism_source.tscn`**

Write the `.tscn` by hand. The `polygon` values are the six corners above, evaluated at `CIRCUMRADIUS = 1.0`: `(1, 0)`, `(0.5, 0.866025)`, `(-0.5, 0.866025)`, `(-1, 0)`, `(-0.5, -0.866025)`, `(0.5, -0.866025)`.

Add a root-level comment in the scene's own `description` or a sibling `README` line stating that this scene is authoring input, never instanced at runtime, and that `scripts/bake-meshes.sh` is what turns it into what ships.

- [ ] **Step 4: Run the tests to verify they pass**

Run: `bash scripts/test.sh realm/test_hex_prism_assets.gd`
Expected: PASS, 2 tests.

- [ ] **Step 5: Commit**

```bash
git add assets/realm/hex_prism_source.tscn* test/unit/realm/test_hex_prism_assets.gd*
git commit -m "feat: author the hex prism as two CSG trees"
```

---

### Task 2: The bake

**Files:**
- Create: `scripts/bake_hex_prism.gd`, `scripts/bake-meshes.sh`
- Create: `assets/realm/hex_lid.res`, `assets/realm/hex_riser.res` (produced by running the script)
- Test: `test/unit/realm/test_hex_prism_assets.gd`

**Interfaces:**
- Consumes: Task 1's scene, and its `Lid` / `Riser` / `Shape` node names.
- Produces: `bake_hex_prism.gd` declaring `class_name HexPrismBake` with two static functions later tasks' tests reuse:
  - `static func bake(tree: CSGCombiner3D, keep: int) -> ArrayMesh`
  - `const KEEP_UP := 0` and `const KEEP_SIDES := 1`

  `bake` reads `tree.bake_static_mesh()` and returns a new single-surface `ArrayMesh` holding only the triangles whose face normal passes `keep`. Vertices stay unindexed and keep their normals. Surface material is left null.
  - `static func keeps(normal: Vector3, keep: int) -> bool` — the predicate, exposed so the thresholds are testable without building a CSG tree. `KEEP_UP` is `normal.y > 0.99`. `KEEP_SIDES` is `absf(normal.y) < 0.99` — **not** "exactly horizontal": a bevel or chamfer is sloped, and dropping it would defeat the reshape the whole change exists for. Only an exactly-vertical normal is dropped, which is precisely the degenerate case for the riser shader's frame.
- Produces: `assets/realm/hex_lid.res` and `assets/realm/hex_riser.res`.

- [ ] **Step 1: Write the failing test**

Review Focus 5 is the first assertion here: a bake taken before CSG has computed returns empty data, and the filter would turn that into a committed empty mesh.

```gdscript
const BAKE := preload("res://scripts/bake_hex_prism.gd")

func test_a_bake_taken_before_csg_computes_is_refused() -> void:
	var root: Node3D = add_child_autofree((load(SOURCE) as PackedScene).instantiate())
	# No awaited frame: CSG defers its mesh update to the end of the frame.
	var mesh := BAKE.bake(root.get_node("Riser"), BAKE.KEEP_SIDES)
	assert_null(mesh, "an empty CSG result must not bake to a mesh")

func test_the_lid_bakes_to_its_upward_face_alone() -> void:
	var root: Node3D = add_child_autofree((load(SOURCE) as PackedScene).instantiate())
	await get_tree().process_frame
	var mesh := BAKE.bake(root.get_node("Lid"), BAKE.KEEP_UP)
	var normals: PackedVector3Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_NORMAL]
	assert_gt(normals.size(), 0, "the lid baked nothing")
	for normal: Vector3 in normals:
		assert_gt(normal.y, 0.99, "a lid normal must point up")

func test_the_riser_bakes_to_its_vertical_faces_alone() -> void:
	var root: Node3D = add_child_autofree((load(SOURCE) as PackedScene).instantiate())
	await get_tree().process_frame
	var mesh := BAKE.bake(root.get_node("Riser"), BAKE.KEEP_SIDES)
	var normals: PackedVector3Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_NORMAL]
	assert_eq(normals.size(), 36, "six quads, two triangles each")
	for normal: Vector3 in normals:
		# This is the contract `riser_surface.gdshader` rests on: a vertical normal makes
		# `normalize(vec2(normal.x, normal.z))` a divide by zero, and NaN from there on.
		assert_gt(Vector2(normal.x, normal.z).length(), 0.01, "a riser normal needs a facing")

## The thresholds, directly. `KEEP_SIDES` must admit a slope: a bevelled rim or a chamfer is
## neither vertical nor horizontal, and dropping it would defeat the reshape this change is for.
## Only an exactly-vertical normal is degenerate for the riser shader, so only it is dropped.
func test_the_filter_drops_only_vertical_faces() -> void:
	var bevel := Vector3(0.7, 0.7, 0.0).normalized()
	assert_true(BAKE.keeps(bevel, BAKE.KEEP_SIDES), "a bevel must survive")
	assert_true(BAKE.keeps(Vector3.RIGHT, BAKE.KEEP_SIDES), "and so must a wall")
	assert_false(BAKE.keeps(Vector3.UP, BAKE.KEEP_SIDES), "but not a horizontal face")
	assert_false(BAKE.keeps(Vector3.DOWN, BAKE.KEEP_SIDES), "nor an underside")
	assert_true(BAKE.keeps(Vector3.UP, BAKE.KEEP_UP), "the lid keeps its cap")
	assert_false(BAKE.keeps(bevel, BAKE.KEEP_UP), "and nothing else")
```

- [ ] **Step 2: Run the tests to verify they fail**

Run: `bash scripts/test.sh realm/test_hex_prism_assets.gd`
Expected: FAIL — `scripts/bake_hex_prism.gd` does not exist, so the `preload` fails and `pre_run_hook.gd` reports `test_all_test_scripts_load`.

- [ ] **Step 3: Implement `HexPrismBake.bake` in `scripts/bake_hex_prism.gd`**

Return `null` when `bake_static_mesh()` returns null or its surface 0 has no vertices — that is the empty-CSG case, and it must be refused rather than written.

Compute each triangle's face normal from the vertex normals of its three corners (they are flat, so any one will do; average and normalize for safety) and keep or drop whole triangles, never individual vertices.

- [ ] **Step 4: Run the tests to verify they pass**

Run: `bash scripts/test.sh realm/test_hex_prism_assets.gd`
Expected: PASS, 6 tests.

- [ ] **Step 5: Write `scripts/bake-meshes.sh`**

Model it on `scripts/bake-materials.sh`: source `scripts/config.sh` for `$GODOT` and `$PROJECT_ROOT`, and `set -euo pipefail`.

It runs Godot headless on a runner scene that loads `hex_prism_source.tscn`, awaits `get_tree().process_frame`, calls `HexPrismBake.bake` for each tree, and `ResourceSaver.save`s the two meshes. A `--headless <scene>` run is the shape to use; a `--script` `SceneTree` run hung during investigation with the editor open on the project.

It must **die rather than write a partial result**: if either bake returns null, print which tree failed to stderr and exit non-zero without saving either mesh. Writing one of two meshes is the defect `bake-materials.sh` was hardened against at the end of #165.

- [ ] **Step 6: Run the bake and commit its output**

Run: `bash scripts/bake-meshes.sh`
Expected: writes `assets/realm/hex_lid.res` and `assets/realm/hex_riser.res`, prints each path, exits 0.

- [ ] **Step 7: Prove it refuses a broken source**

Temporarily rename `assets/realm/hex_prism_source.tscn`, run the script, and confirm it exits non-zero and wrote nothing. Restore the name.

Run: `bash scripts/bake-meshes.sh; echo "exit=$?"; ls assets/realm/hex_*.res`
Expected: non-zero exit, and the two `.res` files unchanged (compare `sha256sum` before and after).

- [ ] **Step 8: Commit**

```bash
git add scripts/bake_hex_prism.gd* scripts/bake-meshes.sh assets/realm/hex_lid.res* assets/realm/hex_riser.res* test/unit/realm/test_hex_prism_assets.gd
git commit -m "feat: bake the hex prism's two faces from the CSG source"
```

---

### Task 3: The bake's contract

**Files:**
- Test: `test/unit/realm/test_hex_prism_assets.gd`

**Interfaces:**
- Consumes: Task 1's scene, Task 2's `HexPrismBake.bake` and the two committed `.res` files.

This task adds no production code. It is its own task because it is the guard the spec calls most important, and a reviewer should be able to reject it on its own.

- [ ] **Step 1: Write the failing tests**

Review Focus 1 and 2 are tests 1 and 4 here.

```gdscript
const LID := "res://assets/realm/hex_lid.res"
const RISER := "res://assets/realm/hex_riser.res"

## The anti-goal. Exact corner positions would be the wrong assertion: a bevelled rim or a
## taper moves the top face's corners inward while the silhouette still meets the rim, so
## that test would have to be weakened on the first reshape and the guard would go with it.
func test_the_lid_spans_the_projects_own_hex_size() -> void:
	var box := (load(LID) as ArrayMesh).get_aabb()
	var span := HexCoordinates.CIRCUMRADIUS * 2.0
	assert_almost_eq(box.size.x, span, 0.001, "the lid is not a CIRCUMRADIUS hex wide")

func test_the_riser_never_reaches_past_the_lid() -> void:
	var lid := (load(LID) as ArrayMesh).get_aabb()
	var riser := (load(RISER) as ArrayMesh).get_aabb()
	assert_lt(riser.size.x, lid.size.x + 0.001, "a wall proud of the lid breaks picking")
	assert_lt(riser.size.z, lid.size.z + 0.001, "a wall proud of the lid breaks picking")

## Godot is in CI and CSG bakes headlessly, so this is stronger than hashing the source:
## it catches a hand-edited `.res` and a bake from a different Godot build too.
func test_the_committed_meshes_are_what_the_source_bakes() -> void:
	var root: Node3D = add_child_autofree((load(SOURCE) as PackedScene).instantiate())
	await get_tree().process_frame
	for pair: Array in [["Lid", BAKE.KEEP_UP, LID], ["Riser", BAKE.KEEP_SIDES, RISER]]:
		var fresh: ArrayMesh = BAKE.bake(root.get_node(pair[0] as String), pair[1] as int)
		var committed := load(pair[2] as String) as ArrayMesh
		assert_eq(
			fresh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX],
			committed.surface_get_arrays(0)[Mesh.ARRAY_VERTEX],
			"%s is stale -- re-run scripts/bake-meshes.sh" % pair[0]
		)

## Every face the riser keeps must give the shader a non-degenerate frame, whatever the shape
## is reshaped into. This is the end-to-end form of the threshold test in Task 2.
func test_every_kept_riser_face_gives_the_shader_a_frame() -> void:
	var normals: PackedVector3Array = (load(RISER) as ArrayMesh)\
			.surface_get_arrays(0)[Mesh.ARRAY_NORMAL]
	assert_gt(normals.size(), 0, "the riser baked nothing")
	for normal: Vector3 in normals:
		# `normalize(vec2(normal.x, normal.z))` is what `riser_surface.gdshader` computes
		# first, and it is NaN when that vector is zero.
		assert_gt(
			Vector2(normal.x, normal.z).length(), 0.01,
			"a face with no horizontal facing makes the riser shader NaN"
		)

func test_both_faces_are_wound_so_they_are_not_culled() -> void:
	for path: String in [LID, RISER]:
		var arrays: Array = (load(path) as ArrayMesh).surface_get_arrays(0)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		assert_null(arrays[Mesh.ARRAY_INDEX], "unindexed, read three at a time")
		for triangle in range(0, vertices.size(), 3):
			var right_hand := (
				(vertices[triangle + 1] - vertices[triangle])
				. cross(vertices[triangle + 2] - vertices[triangle])
				. normalized()
			)
			assert_lt(right_hand.dot(normals[triangle]), 0.0, "%s is inside out" % path)
```

- [ ] **Step 2: Run the tests**

Run: `bash scripts/test.sh realm/test_hex_prism_assets.gd`
Expected: all PASS. These assert properties of meshes Task 2 already committed, so they are a gate on the bake rather than a red-green cycle; if one fails, the bake is wrong, not the test.

- [ ] **Step 3: Commit**

```bash
git add test/unit/realm/test_hex_prism_assets.gd
git commit -m "test: pin the hex prism bake to CIRCUMRADIUS and its filter"
```

---

### Task 4: `HexSpace` stops building geometry

**Files:**
- Modify: `realm/hex_space.tscn`
- Modify: `realm/hex_space.gd`
- Modify: `realm/board_material.gd`
- Test: `test/unit/realm/test_hex_space.gd`, `test/unit/realm/test_realm_board.gd`

**Interfaces:**
- Consumes: Task 2's `assets/realm/hex_lid.res` and `assets/realm/hex_riser.res`.
- Produces: `HexSpace.configure(space_hex: Vector2i, lid: Material, riser: Material) -> void` and `HexSpace.set_depth(depth: int) -> void`, both unchanged in signature. `HexSpace.top_height() -> float` unchanged. `HexSpace.UV_SCALE` is **removed**; `BoardMaterial.LID_UV_SCALE` becomes `0.25` with a comment deriving it, since the mesh no longer applies a scale.

- [ ] **Step 1: Write the failing tests**

Review Focus 3 and 4 are tests 3 and 4 here.

```gdscript
func test_each_face_is_its_own_node_wearing_its_own_material() -> void:
	var space := _space(Vector2i.ZERO, 2)
	var lid: MeshInstance3D = space.get_node("Lid")
	var riser: MeshInstance3D = space.get_node("Riser")
	assert_eq(lid.mesh, load("res://assets/realm/hex_lid.res"), "the lid is authored")
	assert_eq(riser.mesh, load("res://assets/realm/hex_riser.res"), "so is the riser")
	assert_eq((lid.material_override as ShaderMaterial).shader,
			load("res://realm/lid_surface.gdshader"))
	assert_eq((riser.material_override as ShaderMaterial).shader,
			load("res://realm/riser_surface.gdshader"))

func test_a_hexs_height_is_its_transform_and_not_its_geometry() -> void:
	for depth in [0, 1, 4]:
		var space := _space(Vector2i.ZERO, depth)
		var top := Elevation.height_for_depth(depth)
		assert_almost_eq(space.position.y, top, 0.0001, "depth %d sits at its top" % depth)
		var riser: MeshInstance3D = space.get_node("Riser")
		assert_almost_eq(
			riser.scale.y, top - HexSpace.BASE_Y, 0.0001,
			"depth %d's wall must reach BASE_Y" % depth
		)
		assert_almost_eq(space.get_node("Lid").scale.y, 1.0, 0.0001, "the lid never scales")

## A flat hex has the *tallest* wall, not the shortest: `scale.y` is largest at depth 0.
func test_a_flat_hex_still_has_a_wall_reaching_the_board_base() -> void:
	var riser: MeshInstance3D = _space(Vector2i.ZERO, 0).get_node("Riser")
	assert_almost_eq(riser.scale.y, -HexSpace.BASE_Y, 0.0001)
	assert_gt(riser.scale.y, 0.0, "a wall is never inverted")

func test_the_transforms_do_not_survive_a_save_but_the_meshes_do() -> void:
	var space := _space(Vector2i.ZERO, 3)
	space._clear_generated_state()
	assert_almost_eq(space.position.y, 0.0, 0.0001, "a derived height must not reach disk")
	assert_almost_eq(space.get_node("Riser").scale.y, 1.0, 0.0001, "nor a derived scale")
	assert_not_null(space.get_node("Lid").mesh, "but the lid is authored and stays")
	assert_not_null(space.get_node("Riser").mesh, "and so is the riser")
	assert_null(space.get_node("Lid").material_override, "the materials are generated")
	assert_null(space.get_node("CollisionShape3D").shape)

func test_it_sits_at_its_hex_centre_in_xz_and_at_its_top_face_in_y() -> void:
	var space := _space(Vector2i(2, -1), 2)
	var centre := HexCoordinates.center_of(Vector2i(2, -1))
	assert_almost_eq(space.position.x, centre.x, 0.0001)
	assert_almost_eq(space.position.z, centre.z, 0.0001)
	assert_almost_eq(space.position.y, Elevation.height_for_depth(2), 0.0001)

func test_no_hex_builds_a_mesh_any_more() -> void:
	var space := _space(Vector2i.ZERO, 1)
	assert_false(space.has_method("_build_mesh"), "geometry is authored, not generated")
```

- [ ] **Step 2: Run the tests to verify they fail**

Run: `bash scripts/test.sh realm/test_hex_space.gd`
Expected: FAIL — no `Lid` or `Riser` node exists, so `get_node` returns null.

- [ ] **Step 3: Rebuild `realm/hex_space.tscn`**

Replace the single `MeshInstance3D` with two `MeshInstance3D` children named `Lid` and `Riser`, each `unique_name_in_owner`, each with its `mesh` set to the matching `ExtResource`, both at the identity transform. Keep `CollisionShape3D` and the `collision_layer = 1` / `collision_mask = 0` on the body.

- [ ] **Step 4: Rewrite `realm/hex_space.gd`**

Delete `_build_mesh`, `_add_vertex`, `_dress` and `UV_SCALE`. `set_depth` sets `_top_height`, `position.y`, `_riser.scale.y`, and builds the collision prism exactly as it does today. `_clear_generated_state` clears both `material_override`s and the shape, and resets `position.y` to 0 and `_riser.scale.y` to 1 — it must **not** touch either `mesh`.

Keep the class docstring's account of why generated state is dropped around a save, and extend it: the meshes are authored now, so wiping them would be the opposite bug.

- [ ] **Step 5: Fix `BoardMaterial.LID_UV_SCALE` and the two board tests**

`LID_UV_SCALE` derived from the now-deleted `HexSpace.UV_SCALE`. Set it to the same value with a comment stating the tile spans four world units at 128 px per world unit. Update `test_realm_board.gd`'s `_assert_grouted` and `_arrays_of`, which reach `get_node("MeshInstance3D")`, surface overrides and `ARRAY_TEX_UV2`.

- [ ] **Step 6: Run the whole suite**

Run: `bash scripts/import.sh && bash scripts/test.sh 2>&1 | tail -20`
Expected: PASS, with the UV2 and surface-order tests in `test_hex_space.gd` now deleted rather than failing. `test_the_lid_surface_holds_the_top_face_and_nothing_else` and `test_the_top_face_is_level_so_the_riser_is_vertical` must pass **unchanged** — if either fails, the bake's filter is wrong, not the test.

- [ ] **Step 7: Commit**

```bash
git add realm/hex_space.gd realm/hex_space.tscn realm/board_material.gd test/unit/realm/test_hex_space.gd test/unit/realm/test_realm_board.gd
git commit -m "feat: give a hex two authored faces instead of a built mesh"
```

---

### Task 5: The riser reads its drop from the model matrix

**Files:**
- Modify: `realm/riser_surface.gdshader`
- Test: `test/unit/realm/test_hex_space.gd`

**Interfaces:**
- Consumes: Task 4's node layout — the `Riser` node's origin is its own top face, which is the hex's top face.

- [ ] **Step 1: Write the failing test**

The shader cannot be asserted directly, so the test pins the assumption the shader now rests on.

```gdscript
## `drop` is `MODEL_MATRIX[3].y - world_vertex.y`, so the riser node's origin has to be the
## hex's top face at every depth. UV2 used to carry this per vertex.
func test_the_riser_nodes_origin_is_the_hexs_top_face() -> void:
	for depth in [0, 2, 4]:
		var space := _space(Vector2i(1, -2), depth)
		var riser: MeshInstance3D = space.get_node("Riser")
		assert_almost_eq(
			riser.global_position.y, space.top_height(), 0.0001,
			"depth %d: the lip band would be offset" % depth
		)

func test_the_mesh_carries_no_uv2_for_the_shader_to_read() -> void:
	var arrays: Array = (load("res://assets/realm/hex_riser.res") as ArrayMesh)\
			.surface_get_arrays(0)
	assert_null(arrays[Mesh.ARRAY_TEX_UV2], "the drop comes from the model matrix now")
```

- [ ] **Step 2: Run the tests to verify they fail**

Run: `bash scripts/test.sh realm/test_hex_space.gd`
Expected: the second test FAILs if the bake carried UV2 through; the first passes already if Task 4 is right. A test that passes before the change is a finding about the test — record it and move on only once you know which.

- [ ] **Step 3: Change `realm/riser_surface.gdshader`**

Replace the `drop = UV2.x` assignment in `vertex()` with a derivation from the model matrix, and delete the `UV2` reference. Update the comment above `drop`, which currently explains why the mesh has to carry it — the reason is now the opposite, and the comment should say that the node's origin carries it instead.

- [ ] **Step 4: Run the whole suite and lint**

Run: `bash scripts/test.sh 2>&1 | tail -20 && bash scripts/lint.sh`
Expected: PASS; lint clean.

- [ ] **Step 5: Look at the board**

Open `realm/realm.tscn` and confirm the lip band still sits at the top of each wall, the hex boundary still reads, and raised hexes still grout. The spec's goal 6 is that this change is invisible; nothing but a render can settle that.

- [ ] **Step 6: Commit**

```bash
git add realm/riser_surface.gdshader test/unit/realm/test_hex_space.gd
git commit -m "refactor: read a wall's drop from its own origin, not from UV2"
```

---

### Task 6: Document the pipeline

**Files:**
- Modify: `CONTRIBUTING.md`, `CLAUDE.md`

- [ ] **Step 1: Add the mesh bake to `CONTRIBUTING.md`**

Its baking section names `cobble.ptex` and `ground.ptex`. Add `hex_prism_source.tscn` → `bake-meshes.sh` → the two `.res` files, and say that this bake is re-baked and compared in CI where the texture bakes can only be hashed.

- [ ] **Step 2: Add the authoring scene to `CLAUDE.md`'s `assets/` row**

That row already says art sources live beside their bakes. Add that `hex_prism_source.tscn` is authoring input Godot does load but the game never instances, and that reshaping a hex means editing it and re-baking.

- [ ] **Step 3: Verify and commit**

Run: `bash scripts/lint.sh && bash scripts/test.sh 2>&1 | tail -5`
Expected: lint clean, all tests pass.

```bash
git add CONTRIBUTING.md CLAUDE.md
git commit -m "docs: record the hex prism bake beside the texture bakes"
```

---

## Self-Review

**1. Spec coverage.** Goals 1–5 map to Tasks 1, 2+4, 4, 4, and 2+3. Goal 6 ("identical on the first bake") is Task 5 Step 5, the only step a test cannot replace. The footprint rule is Task 3. The no-hash decision is Task 2's `bake-meshes.sh` plus Task 3's re-bake test. The `.uid` constraint rides in each commit step's `*` globs. **One gap found and left deliberately:** the spec's "Left to the builder" item about keeping the authored polygon derived from `CIRCUMRADIUS` is answered by Task 1 Step 3 writing literals plus Task 3's test, which is the simpler of the two options the spec offers.

**2. Step scan.** Task 2 Step 3 gives a signature and two numeric thresholds, no body. Task 4 Step 4 names what is deleted and what `set_depth` sets, no body — the collision prism is explicitly "exactly as it does today", so nothing is re-specified. Task 5 Step 3 states the substitution in prose rather than GLSL, because the one-line form is determined by it.

**3. Type consistency.** `HexPrismBake.bake(tree: CSGCombiner3D, keep: int) -> ArrayMesh` with `KEEP_UP` / `KEEP_SIDES` is used identically in Tasks 2 and 3. Node names `Lid`, `Riser`, `Shape` are the same in Tasks 1, 2, 3, 4, 5. `HexSpace.BASE_Y` stays public, as Task 4's tests read it.

**4. Review Focus.** All five have owning tests: 1 → Task 3 test 1; 2 → Task 3 test 4; 3 → Task 4 test 3; 4 → Task 4 test 4; 5 → Task 2 test 1.

**5. Proportion.** The plan is about the spec's length. Code blocks are tests with their assertions, which is where the decisions are; no production body appears anywhere.

## Open decisions the spec defers to the maintainer

Two calls were made on the maintainer's behalf and are worth confirming before Task 1, because each would change what gets built:

1. **A reshape cannot put an exactly-horizontal face on a wall.** The bake's filter is what keeps the riser shader's frame well-defined. Bevels, tapers, chamfers and insets are sloped and survive; a terrace or step would lose its tread.
2. **`LID_THICKNESS` is gone and the lid bakes to a flat fan.** The authored lid slab's thickness (0.05) only has to be non-zero for CSG; nothing downstream reads it, so the lid has no rim and the board's silhouette is unchanged.
