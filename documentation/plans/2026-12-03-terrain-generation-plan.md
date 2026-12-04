# Terrain Generation Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Make influence visible on the realm's 3D terrain through three player-toggled reading layers, grow biome ground covers on region interiors, and spawn three placeholder terrain features on region seams. Everything is derived from the zones on every rebuild and previewed live while a piece is carried.

**Architecture:**
- **Realm side (`realm/`)** learns two things it can draw without knowing terrain exists:
  - per-hex influence colour, driving the shader reading layers;
  - a per-hex ground cover.
- **A new `terrain/` system** does the rest:
  - derives biome ground and feature sites from the board's zones, as pure static functions;
  - a `Terrain` node listens for the board's `rebuilt` signal, sets covers, and diffs feature scenes by seam.
- **Dependency direction:** terrain reads realm and `common/`; realm never reads terrain.

**Tech Stack:** Godot 4.7.2, GDScript, GUT 9.7.1, Forward+.

**Spec:** this plan has no design document. It implements the decisions recorded on map
[#181](https://github.com/snackpackgames/cosmicparade/issues/181), each in its ticket's resolution comment:
[#182](https://github.com/snackpackgames/cosmicparade/issues/182) biome ground,
[#183](https://github.com/snackpackgames/cosmicparade/issues/183) feature and conditions,
[#185](https://github.com/snackpackgames/cosmicparade/issues/185) seams and tie-break,
[#186](https://github.com/snackpackgames/cosmicparade/issues/186) reading rule,
[#187](https://github.com/snackpackgames/cosmicparade/issues/187) physics bodies,
[#188](https://github.com/snackpackgames/cosmicparade/issues/188) placeholder roster,
[#191](https://github.com/snackpackgames/cosmicparade/issues/191) preview and transitions,
[#192](https://github.com/snackpackgames/cosmicparade/issues/192) debug probe,
[#195](https://github.com/snackpackgames/cosmicparade/issues/195) layer toggles, and
[#197](https://github.com/snackpackgames/cosmicparade/issues/197) caching.
Supporting assets:
- `notes/per-hex-biome-and-feature-rendering.md` ([#184](https://github.com/snackpackgames/cosmicparade/issues/184));
- the prototype `test/prototypes/186-influence-reading/`. Its shaders are the reference for Tasks 1 and 3.

## Global Constraints

- **Realm never reads terrain.** Nothing under `realm/` may name a `terrain/` class. Terrain may read `realm/` and `common/`.
- **Derived, stored nowhere.** Biome ground and feature sites are recomputed from `board.zones` on every rebuild. There is no cache (#197).
- **Mechanics read domains and depth, never influence effects** (#182, #183). Effects decide only where region boundaries fall, and which cover and colour a hex shows.
- **Clip to the board first** (#182). Regions, interior and boundary are derived over on-board hexes only. A rim hex is always boundary. An off-board neighbour is *the void*: it has no coverage and no depth.
- **Occupancy is ignored** (`adr/0018`, #182, #185). Nothing in this plan reads `RealmState` occupancy.
- **Each visible thing draws itself** (`adr/0019`):
  - a `HexSpace` draws its own cover;
  - a feature scene owns its own mesh, collision and transitions;
  - `Terrain` only instances and poses scenes, and never builds a mesh or a shape.
- **One shared material per face; per-hex values are `instance uniform`s.** No per-hex material (#184, #186).
- **Physics layers:**
  - `biome_ground` is layer 9 (bit value `256`), added to an interior hex's own `HexSpace` body.
  - `terrain_feature` is layer 10 (bit value `512`), set on each feature scene's `StaticBody3D`.
  - No pick mask changes. `HexCursor.pick_mask` stays `1`.
- **Transitions:** covers and features grow in and fade out over `0.2` s, interruptibly, reversing from where they are. Heights keep popping as they do today (#191).
- **Reading layers are bits:** `1` = glaze (A), `2` = walls (B), `4` = seams (C). The default is all on (`7`), for the session only, and carrying never changes it (#195).
- **Placeholder names** follow the `fused_placeholder` convention: `grove_placeholder`, `fall_placeholder`, `rim_placeholder` (#188).
- **New `class_name` scripts:** run `bash scripts/import.sh` after adding each one, before running tests (CLAUDE.md).
- **Hand-written `.tscn`/`.tres` carry no uid** until the editor re-saves them (CLAUDE.md). Commit them as written, and say in the PR that a maintainer re-save is owed.

## Review Focus

1. **A feature or cover whose hex space was freed.** Lifting a wing frees its `HexSpace`s, and with them any feature attached there. `Terrain` must drop those keys rather than call methods on a freed node. Tested in Task 9 (`test_lifting_a_wing_drops_features_that_stood_on_it`).
2. **A seam judged from both sides.** Two adjacent regions both see the same seam. Exactly one feature may stand there, deduplicated by the canonical seam key, facing out of the higher side. Tested in Task 6 (`test_a_seam_between_two_regions_holds_one_feature`).
3. **A region reachable only through the void.** Two on-board runs joined only by off-board hexes are two regions once clipped. Tested in Task 5 (`test_regions_do_not_join_through_the_void`).
4. **Interruption mid-transition.** An aim sweep that makes a cover appear and then vanish within 0.2 s must not leave it stuck visible, or freed while it is still wanted. Tested in Task 3 (`test_a_cover_cleared_mid_grow_shrinks_from_where_it_was`) and Task 8 (`test_appear_during_vanish_reverses_and_keeps_the_node`).
5. **A layer toggle while carrying.** The toggles must act mid-carry, and the carry must neither eat the input nor reset the mask. Tested in Task 2 (`test_toggling_a_layer_while_carrying_keeps_the_carry`).

---

## Phase 1 — Influence reading layers (realm side)

### Task 1: Per-hex influence on the lid and riser shaders

**Files:**
- Modify: `realm/influence/influence_effect.gd` (add `color`)
- Modify: `data/realm/influence_effect/{forest,grassland,wetland,stone,flame,gale,fused_placeholder,ceiling}.tres` (author `color`)
- Modify: `realm/board/lid_surface.gdshader`, `realm/board/riser_surface.gdshader`
- Modify: `realm/board/hex_space.gd` (add `show_influence`)
- Modify: `realm/board/realm_board.gd` (add `effect_table`, apply influence in `rebuild` and `_place_space`)
- Test: `test/unit/realm/board/test_hex_space.gd`, `test/unit/realm/board/test_realm_board.gd`

**Interfaces:**
- Produces:
  - `InfluenceEffect.color: Color` (export, default `Color.WHITE`);
  - `HexSpace.show_influence(color: Color, strength: float, at_ceiling: bool) -> void`, where `strength` `0.0` means no influence;
  - `RealmBoard.effect_table: InfluenceEffectTable` (null means no influence is drawn);
  - the shader instance uniforms `influence_color` (vec3), `influence_strength` (float) and `at_ceiling` (float, 0 or 1) on both faces.
- Consumes: `Meld.resolve(hex, zones, table) -> MeldResolution`, and its `matches[0].effect` and `matches[0].intensity`.

Placeholder colours to author (linear, from the prototype):
- forest `(0.25, 0.75, 0.3)`;
- grassland `(0.7, 0.9, 0.25)`;
- wetland `(0.2, 0.6, 0.95)`;
- stone `(0.65, 0.55, 1.0)`;
- flame `(1.0, 0.45, 0.15)`;
- gale `(0.85, 0.9, 1.0)`;
- fused_placeholder `(0.95, 0.3, 0.8)`;
- ceiling `(1.0, 0.9, 0.6)`.

- [ ] **Step 1: Write the failing tests**

In `test_hex_space.gd`:
```gdscript
func test_show_influence_sets_both_faces_instance_uniforms() -> void:
	var space := _space(Vector2i.ZERO, 2)
	space.show_influence(Color(0.2, 0.6, 0.95), 0.775, true)
	for face in ["Lid", "Riser"]:
		var mesh := space.get_node(face) as MeshInstance3D
		assert_eq(mesh.get_instance_shader_parameter("influence_color"), Color(0.2, 0.6, 0.95))
		assert_almost_eq(mesh.get_instance_shader_parameter("influence_strength"), 0.775, 0.0001)
		assert_almost_eq(mesh.get_instance_shader_parameter("at_ceiling"), 1.0, 0.0001)

func test_a_bare_hex_shows_no_influence() -> void:
	var space := _space(Vector2i.ZERO, 0)
	space.show_influence(Color.BLACK, 0.0, false)
	var lid := space.get_node("Lid") as MeshInstance3D
	assert_almost_eq(lid.get_instance_shader_parameter("influence_strength"), 0.0, 0.0001)
```

In `test_realm_board.gd`, use the file's `_board(zones)` helper with one Forest zone (`InfluenceZone.project(Domain.Kind.FOREST, [Vector2i.ZERO], 1)`). Then set `board.effect_table` to a table of one-domain entries whose effects have known colours, and call `board.rebuild(CORE_HEXES)`. Assert:
- the lid of `Vector2i.ZERO` has `influence_color == forest_effect.color` and `influence_strength` ≈ `0.55` (depth 0);
- a hex outside the zone, `Vector2i(3, 0)`, has `influence_strength` ≈ `0.0`.

Name it `test_rebuild_colours_each_hex_by_its_first_matched_effect`.

- [ ] **Step 2: Run them to see them fail**

Run: `bash scripts/test.sh realm/board/test_hex_space.gd` and `bash scripts/test.sh realm/board/test_realm_board.gd`
Expected: FAIL. `show_influence` and `effect_table` do not exist.

- [ ] **Step 3: Implement**

- **Shaders:** port the prototype's layer logic from `test/prototypes/186-influence-reading/lid.gdshader` and `riser.gdshader`. Rename its instance uniforms to `influence_color`, `influence_strength` and `at_ceiling`, and its `layers` uniform to `influence_layers` (`uniform int influence_layers = 7;`). Put the shared helpers (`layer_on`, `glaze_swirl`, `sparkle`, `hash21`) in a new `realm/board/influence_glaze.gdshaderinc`, copied from the prototype's `glaze.gdshaderinc`. Keep every existing line of both shaders; the layer terms only add to `ALBEDO` and `EMISSION`.
- **`show_influence`:** set the three instance uniforms on `%Lid` and `%Riser` with `set_instance_shader_parameter`.
- **`RealmBoard`:** add a private `_apply_influence(space: HexSpace, hex: Vector2i)`, called wherever `set_depth` is called today (`rebuild`, `_place_space`). With a null `effect_table`, or a resolution with no matches, it calls `show_influence(Color.BLACK, 0.0, false)`. Otherwise it uses:
  - colour: `matches[0].effect.color`;
  - strength: `0.55 + 0.1125 * matches[0].intensity`;
  - ceiling: `resolution.at_ceiling`.
- **Realm:** `realm.gd` `_ready` sets `board.effect_table = INFLUENCE_EFFECTS` before `_lay_out_board()`.

- [ ] **Step 4: Run them to see them pass, then the realm suite**

Run: `bash scripts/test.sh realm`
Expected: PASS, with no new failures.

- [ ] **Step 5: Commit**

```bash
git add realm/ data/realm/influence_effect/ test/unit/realm/
git commit -m "feat: colour each hex's lid and riser by its influence effect"
```

### Task 2: The three layer toggles

**Files:**
- Modify: `realm/board/board_material.gd` (layer constants)
- Modify: `realm/board/realm_board.gd` (`set_influence_layers`)
- Modify: `realm/realm.gd` (hold the flags, handle the actions)
- Modify: `project.godot` (three input actions)
- Test: `test/unit/realm/board/test_realm_board.gd`, `test/unit/realm/test_realm.gd`, `test/unit/test_project_settings.gd` (add the three names to `EXPECTED_REALM_ACTIONS`)

**Interfaces:**
- Produces:
  - `BoardMaterial.LAYER_GLAZE := 1`, `LAYER_WALLS := 2`, `LAYER_SEAMS := 4`, `LAYERS_ALL := 7`;
  - `RealmBoard.set_influence_layers(mask: int) -> void` and `RealmBoard.influence_layers() -> int`;
  - `Realm.influence_layers: int` (starts at `BoardMaterial.LAYERS_ALL`);
  - input actions `realm_toggle_glaze` (physical key Z, `90`), `realm_toggle_walls` (X, `88`) and `realm_toggle_seams` (C, `67`).
- Consumes: the `influence_layers` shader uniform from Task 1.

- [ ] **Step 1: Write the failing tests**

```gdscript
# test_realm_board.gd
func test_set_influence_layers_reaches_both_shared_materials() -> void:
	var board := _board([] as Array[InfluenceZone])
	board.set_influence_layers(BoardMaterial.LAYER_SEAMS)
	assert_eq(board.influence_layers(), BoardMaterial.LAYER_SEAMS)
	var lid := board.hex_space(Vector2i.ZERO).get_node("Lid") as MeshInstance3D
	assert_eq((lid.material_override as ShaderMaterial).get_shader_parameter("influence_layers"),
			BoardMaterial.LAYER_SEAMS)
	var riser := board.hex_space(Vector2i.ZERO).get_node("Riser") as MeshInstance3D
	assert_eq((riser.material_override as ShaderMaterial).get_shader_parameter("influence_layers"),
			BoardMaterial.LAYER_SEAMS)

# test_realm.gd
func test_all_three_layers_start_on() -> void:
	var realm := await _realm()
	assert_eq(realm.influence_layers, BoardMaterial.LAYERS_ALL)
	assert_eq(realm.board.influence_layers(), BoardMaterial.LAYERS_ALL)

func test_each_toggle_flips_only_its_own_layer() -> void:
	var realm := await _realm()
	realm._unhandled_input(_action("realm_toggle_walls"))
	assert_eq(realm.influence_layers, BoardMaterial.LAYER_GLAZE | BoardMaterial.LAYER_SEAMS)
	realm._unhandled_input(_action("realm_toggle_walls"))
	assert_eq(realm.influence_layers, BoardMaterial.LAYERS_ALL)

func test_toggling_a_layer_while_carrying_keeps_the_carry() -> void:
	var realm := await _bare_realm()
	realm.lift_from_inventory(load("res://data/realm/furniture/mushroom_stool.tres"))
	realm._unhandled_input(_action("realm_toggle_seams"))
	assert_true(realm.carry.is_carrying())
	assert_eq(realm.influence_layers, BoardMaterial.LAYER_GLAZE | BoardMaterial.LAYER_WALLS)
```
`_action(name)` builds an `InputEventAction` with `action = name` and `pressed = true`. Add it to the test file if absent.

- [ ] **Step 2: Run them to see them fail**

Run: `bash scripts/test.sh realm/test_realm.gd`
Expected: FAIL. `influence_layers` does not exist.

- [ ] **Step 3: Implement**

- **`RealmBoard`:** `set_influence_layers` stores the mask and sets `influence_layers` on `_lid_material` and `_riser_material`, building them first if they are null. It also applies to `_cover_material` once Task 3 adds it. `influence_layers()` returns the stored mask.
- **`Realm._unhandled_input`:** check the three toggle actions **first**, before the carry and target branches. Each XORs its bit into `influence_layers`, calls `board.set_influence_layers(influence_layers)`, and returns.
- **`Realm._ready`:** calls `board.set_influence_layers(influence_layers)`.
- **`project.godot`:** add the three actions under `[input]` in the existing format, keyboard only, and add them to `EXPECTED_REALM_ACTIONS` in `test_project_settings.gd`.

- [ ] **Step 4: Run them to see them pass**

Run: `bash scripts/test.sh realm` and `bash scripts/test.sh test_project_settings.gd`
Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add realm/ project.godot test/unit/
git commit -m "feat: toggle the three influence reading layers from the realm"
```

---

## Phase 2 — Ground cover and the board's terrain hooks (realm side)

### Task 3: A hex draws its own ground cover

**Files:**
- Modify: `realm/influence/influence_effect.gd` (add `cover_colors`)
- Modify: the same eight `.tres` (author `cover_colors` on the six domain effects and `fused_placeholder`; leave it empty on `ceiling`)
- Create: `realm/board/ground_cover.gdshader` (from the prototype's `cover.gdshader`; use `influence_glaze.gdshaderinc`)
- Modify: `realm/board/board_material.gd` (`create_cover`)
- Modify: `realm/board/hex_space.tscn` (a `GroundCover` `MeshInstance3D`, `unique_name_in_owner`, mesh `hex_lid.res`, `position.y = 0.004`, `visible = false`)
- Modify: `realm/board/hex_space.gd` (`configure` takes the cover material; `set_cover`, `has_cover`, `attach`)
- Modify: `realm/board/realm_board.gd` (build `_cover_material` in `_build_materials`, pass it at **every** `configure` call site, including the re-frame loop in `_wing_node_for`, and include it in `set_influence_layers`)
- Test: `test/unit/realm/board/test_hex_space.gd`

**Interfaces:**
- Produces:
  - `InfluenceEffect.cover_colors: PackedColorArray`. It holds two colours, or is empty for no cover look.
  - `BoardMaterial.create_cover() -> ShaderMaterial`.
  - `HexSpace.configure(space_hex: Vector2i, lid: Material, riser: Material, frame: Vector2i, cover: Material = null) -> void`.
  - `HexSpace.set_cover(effect: InfluenceEffect) -> void`. Null clears it.
  - `HexSpace.has_cover() -> bool`. True from the moment a cover is set until it is cleared, mid-transition included.
  - `HexSpace.attach(node: Node3D) -> void`. Adds `node` as a child; this is how features ride a hex's frame.
  - `HexSpace.COVER_TRANSITION := 0.2`.
  - `HexSpace.BIOME_GROUND_LAYER := 256`.

Placeholder cover colours (from the prototype):
- forest `[(0.18,0.4,0.2),(0.3,0.55,0.25)]`;
- grassland `[(0.5,0.68,0.22),(0.78,0.8,0.36)]`;
- wetland `[(0.15,0.33,0.42),(0.32,0.58,0.58)]`;
- stone `[(0.45,0.42,0.55),(0.6,0.58,0.7)]`;
- flame `[(0.45,0.12,0.06),(0.85,0.4,0.12)]`;
- gale `[(0.7,0.75,0.85),(0.88,0.9,0.95)]`;
- fused_placeholder `[(0.18,0.4,0.2),(0.8,0.38,0.12)]`.

- [ ] **Step 1: Write the failing tests**

```gdscript
func test_set_cover_shows_the_cover_and_joins_biome_ground() -> void:
	var space := _space(Vector2i.ZERO, 1)
	var effect := InfluenceEffect.new()
	effect.cover_colors = PackedColorArray([Color.RED, Color.BLUE])
	space.set_cover(effect)
	var cover := space.get_node("GroundCover") as MeshInstance3D
	assert_true(cover.visible)
	assert_true(space.has_cover())
	assert_eq(cover.get_instance_shader_parameter("cover_a"), Color.RED)
	assert_eq(cover.get_instance_shader_parameter("cover_b"), Color.BLUE)
	assert_eq(space.collision_layer, 1 | HexSpace.BIOME_GROUND_LAYER)

func test_clearing_the_cover_leaves_biome_ground_and_hides_it_after_the_transition() -> void:
	var space := _space(Vector2i.ZERO, 1)
	space.set_cover(_effect_with_cover())
	space.set_cover(null)
	assert_false(space.has_cover())
	assert_eq(space.collision_layer, 1)
	await wait_seconds(HexSpace.COVER_TRANSITION + 0.1)
	assert_false((space.get_node("GroundCover") as MeshInstance3D).visible)

func test_a_cover_cleared_mid_grow_shrinks_from_where_it_was() -> void:
	var space := _space(Vector2i.ZERO, 1)
	space.set_cover(_effect_with_cover())
	await wait_seconds(HexSpace.COVER_TRANSITION * 0.5)
	var cover := space.get_node("GroundCover") as MeshInstance3D
	var mid := cover.scale.x
	space.set_cover(null)
	await wait_process_frames(1)
	assert_lt(cover.scale.x, mid + 0.0001, "reverses rather than restarting from full size")

func test_attach_parents_a_node_under_the_space() -> void:
	var space := _space(Vector2i(2, -1), 0)
	var node := Node3D.new()
	space.attach(node)
	assert_eq(node.get_parent(), space)
```

- [ ] **Step 2: Run them to see them fail**

Run: `bash scripts/test.sh realm/board/test_hex_space.gd`
Expected: FAIL. `set_cover` does not exist.

- [ ] **Step 3: Implement**

- **Cover shader:** the prototype's `cover.gdshader` with its `variant` checks replaced by `layer_on(...)` on `influence_layers`. Its instance uniforms are `cover_a`/`cover_b` and the Task 1 trio.
- **`create_cover`:** sets `grout_width`, `hex_inradius` (`lid_inradius()`), `seam_color`, `seam_floor` (`LID_SEAM_FLOOR`) and `seam_darkening` from the existing constants.
- **`set_cover(effect)`:**
  - **With a non-null effect that has two colours:** set both cover uniforms, add `BIOME_GROUND_LAYER` to `collision_layer`, make the cover visible, and tween its `scale` in x and z towards `1.0` over the remaining fraction of `COVER_TRANSITION`.
  - **With null, or with an effect whose `cover_colors` is empty:** drop the bit at once, tween the scale towards `0.0`, and hide the cover when the tween completes.
  - **On re-entry:** kill any running tween first, so the new one starts from the current scale.
  - **Unchanged effect:** a no-op.
- **`show_influence`:** also sets the trio on `%GroundCover`.
- **`_clear_generated_state` and `_restore_generated_state`:** also clear and restore the cover's `material_override`, visibility and scale.

- [ ] **Step 4: Run them to see them pass, then the realm suite**

Run: `bash scripts/test.sh realm`
Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add realm/ data/realm/influence_effect/ test/unit/realm/
git commit -m "feat: a hex space draws its own ground cover and joins biome_ground"
```

### Task 4: The board says when it rebuilt, and which hexes it holds

**Files:**
- Modify: `realm/board/realm_board.gd`
- Test: `test/unit/realm/board/test_realm_board.gd`

**Interfaces:**
- Produces:
  - `signal rebuilt`, emitted once at the end of every `rebuild()` and every `set_layout()`;
  - `RealmBoard.hexes() -> Array[Vector2i]`, the board coordinates of every space it holds, in any order.

- [ ] **Step 1: Write the failing tests**

```gdscript
func test_rebuild_and_set_layout_each_emit_rebuilt_once() -> void:
	var board := _board([] as Array[InfluenceZone])
	watch_signals(board)
	board.rebuild([Vector2i.ZERO] as Array[Vector2i])
	assert_signal_emit_count(board, "rebuilt", 1)
	board.set_layout(HexCoordinates.disc(Vector2i.ZERO, 2), [] as Array[PlacedWing], null)
	assert_signal_emit_count(board, "rebuilt", 2)

func test_hexes_lists_every_space_the_board_holds() -> void:
	var board := _board([] as Array[InfluenceZone])
	var hexes := board.hexes()
	hexes.sort()
	var expected := CORE_HEXES.duplicate()
	expected.sort()
	assert_eq(hexes, expected)
```

- [ ] **Step 2: Run them to see them fail**

Run: `bash scripts/test.sh realm/board/test_realm_board.gd`
Expected: FAIL.

- [ ] **Step 3: Implement** the signal and `hexes()` (`_spaces.keys()` assigned into a typed array).

- [ ] **Step 4: Run them to see them pass**

Run: `bash scripts/test.sh realm`
Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add realm/board/realm_board.gd test/unit/realm/board/test_realm_board.gd
git commit -m "feat: the realm board announces each rebuild and lists its hexes"
```

---

## Phase 3 — Terrain derivation (pure)

### Task 5: Regions clipped to the board

**Files:**
- Modify: `realm/influence/meld.gd`
- Test: `test/unit/realm/influence/test_meld.gd`

**Interfaces:**
- Produces: `Meld.regions_on(board: Array[Vector2i], zones: Array[InfluenceZone], table: InfluenceEffectTable) -> Array[MeldRegion]`. It is `regions()` with the flood fill confined to `board`: it neither seeds from nor walks into a hex outside it. Each on-board covered hex lands in exactly one region. `regions()` and `region_at()` are unchanged.

- [ ] **Step 1: Write the failing tests**

```gdscript
func test_regions_on_drops_off_board_hexes_so_the_rim_is_boundary() -> void:
	var board := HexCoordinates.disc(Vector2i.ZERO, 3)
	var zones: Array[InfluenceZone] = [InfluenceZone.project(Domain.Kind.FOREST, [Vector2i(3, 0)], 1)]
	var regions := Meld.regions_on(board, zones, _table())
	assert_eq(regions.size(), 1)
	for hex in regions[0].hexes:
		assert_true(board.has(hex))
	assert_true(regions[0].boundary().has(Vector2i(3, 0)))

func test_regions_do_not_join_through_the_void() -> void:
	# Two on-board hexes whose only connection is off the board.
	var board: Array[Vector2i] = [Vector2i(0, 0), Vector2i(2, 0)]
	var zones: Array[InfluenceZone] = [InfluenceZone.project(Domain.Kind.FOREST, [Vector2i(1, 0)], 1)]
	assert_eq(Meld.regions_on(board, zones, _table()).size(), 2)
```
Use the file's existing `_table()` helper, or add one built like `test_meld_readout.gd`'s.

- [ ] **Step 2: Run them to see them fail**

Run: `bash scripts/test.sh realm/influence/test_meld.gd`
Expected: FAIL.

- [ ] **Step 3: Implement** `regions_on`. Seed from the on-board covered hexes, and flood fill through neighbours that are in the board set **and** agree with the seed (`agrees_with`). Use a `Dictionary` built from `board` for membership.

- [ ] **Step 4: Run them to see them pass**

Run: `bash scripts/test.sh realm/influence`
Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add realm/influence/meld.gd test/unit/realm/influence/test_meld.gd
git commit -m "feat: derive meld regions clipped to the board"
```

### Task 6: Spawn conditions, features, the table, and the derivation

**Files:**
- Create in `terrain/`:
  - `seam_context.gd`;
  - `spawn_condition.gd`;
  - `domain_count_condition.gd`, `drop_condition.gd`, `void_condition.gd`, `region_size_condition.gd`;
  - `terrain_feature.gd`, `terrain_feature_table.gd`;
  - `feature_site.gd`;
  - `terrain_derivation.gd`.
- Test, in `test/unit/terrain/`:
  - `test_spawn_conditions.gd`;
  - `test_terrain_derivation.gd`.

**Interfaces:**
- Consumes:
  - `Meld.regions_on`, `Meld.resolve`;
  - `Elevation.zone_counts`, `Elevation.depth_at`, `Elevation.MAX_DEPTH`;
  - `HexCoordinates.neighbors`, `HexCoordinates.DIRECTIONS`.
- Produces:
  - **`SeamContext`** (`RefCounted`):
    - `inside: Vector2i`, `outside: Vector2i`;
    - `outside_on_board: bool`;
    - `inside_counts: Dictionary`, and `outside_counts: Dictionary`, which is empty on the void;
    - `inside_depth: int`, `outside_depth: int` (0 on the void);
    - `region_interior_size: int`.
  - **`SpawnCondition`** (`Resource`):
    - `holds(seam: SeamContext) -> bool`, true for the base;
    - `describe() -> String`.
  - **`DomainCountCondition`**:
    - `enum Side {INSIDE, OUTSIDE}`;
    - `@export var side: Side`;
    - `@export var domain: Domain.Kind`;
    - `@export var minimum := 1`;
    - `@export var maximum := -1`, where `-1` means no maximum.
  - **`DropCondition`**: `@export var minimum := 1`. Holds when `outside_on_board` and `inside_depth - outside_depth >= minimum`. Fails on the void.
  - **`VoidCondition`**: holds when `not outside_on_board`.
  - **`RegionSizeCondition`**: `@export var minimum := 1`. Holds when `region_interior_size >= minimum`.
  - **`TerrainFeature extends GameData`**:
    - `@export var feature_name := ""`;
    - `@export var conditions: Array[SpawnCondition] = []`;
    - `@export var scene: PackedScene`;
    - `@export var spans_drop := false`;
    - `qualifies(seam: SeamContext) -> bool`, which is AND over `conditions`;
    - `first_failure(seam: SeamContext) -> SpawnCondition`, null when it qualifies.
  - **`TerrainFeatureTable extends GameData`**: `@export var features: Array[TerrainFeature] = []` and `const BOARD_PATH := "res://data/terrain/feature_table/board.tres"`.
  - **`FeatureSite`** (`RefCounted`):
    - `key: Vector4i`, the canonical seam key: the two hexes' coordinates with the lexicographically smaller hex first;
    - `facing: Vector2i`, the inside hex it faces out of;
    - `toward: Vector2i`, the hex across the seam;
    - `feature: TerrainFeature`;
    - `drop: int`, which is `depth(facing) - depth(toward)`, or `depth(facing)` when `toward` is off the board.
  - **`TerrainDerivation`** (static only):
    - `biome_ground(board: Array[Vector2i], zones: Array[InfluenceZone], table: InfluenceEffectTable) -> Dictionary`. It maps each interior hex to its region's `effects[0]`.
    - `seams_from(hex: Vector2i, board, zones, table) -> Array[SeamContext]`. One entry per neighbour of `hex` that lies outside `hex`'s clipped region, the void included. Empty when `hex` is uncovered or off the board.
    - `sites(board, zones, table, features: TerrainFeatureTable) -> Array[FeatureSite]`.
  - `biome_ground` is also #182's plantability hook: "is this hex biome ground" is `biome_ground(...).has(hex)`.

**The `sites` algorithm** (#185):
1. For every clipped region, and every boundary hex `h` of it, take each `SeamContext` from `seams_from(h)`.
2. Group the contexts by canonical key. A seam between two regions collects one context from each side.
3. For each key, walk `features.features` in table order. The first feature that `qualifies` for any of the key's contexts wins.
4. Pick the facing:
   - if the winner qualifies from exactly one context, it faces out of that context's `inside`;
   - if it qualifies from both, it faces out of the context with the greater `inside_depth`;
   - at equal depth, it faces out of the lexicographically smaller `inside` (compare `x`, then `y`).
5. A key where nothing qualifies yields no site.

- [ ] **Step 1: Write the failing tests**

`test_spawn_conditions.gd` builds `SeamContext`s by hand and asserts each condition:
- `DomainCountCondition`:
  - inside Forest `minimum 1` holds on `{FOREST: 1}` and fails on `{}`;
  - outside Flame `maximum 0` holds on an empty void context;
  - outside Stone `minimum 1` fails on the void.
- `DropCondition` (`minimum 1`):
  - holds at depths 1 and 0;
  - fails at 0 and 1, which is the upward case;
  - fails when `outside_on_board` is false.
- `VoidCondition` holds only off the board.
- `RegionSizeCondition` (`minimum 3`) holds at 3 and fails at 2.
- `TerrainFeature.first_failure` returns the second of two conditions when only the first holds.

`test_terrain_derivation.gd` uses the board `HexCoordinates.disc(Vector2i.ZERO, 3)`. Each zone is `InfluenceZone.project(domain, [hex], reach)`: stools are Forest reach 1, and the Standing Stone is Stone reach 2. `EFFECTS` is `load(InfluenceEffectTable.BOARD_PATH)`, which already exists. `FEATURES` is a `TerrainFeatureTable` **built in the test** by a `_placeholders()` helper, with the exact #188 conditions and order in Task 7's table, so this task stands alone. Task 7 then proves the authored data matches it.

```gdscript
func test_a_lone_stool_grows_one_biome_hex() -> void:
	var ground := TerrainDerivation.biome_ground(BOARD, [_stool(Vector2i(-1, 0))], EFFECTS)
	assert_eq(ground.keys(), [Vector2i(-1, 0)])

func test_overlapping_stools_grow_a_fall_down_the_raised_edge() -> void:   # #188 fall fixture
	var sites := TerrainDerivation.sites(BOARD, [_stool(Vector2i(0, 0)), _stool(Vector2i(1, 0))], EFFECTS, FEATURES)
	var site := _site_between(sites, Vector2i(1, -1), Vector2i(1, -2))
	assert_eq(site.feature.feature_name, "fall_placeholder")
	assert_eq(site.facing, Vector2i(1, -1))
	assert_eq(site.drop, 1)

func test_a_standing_stone_on_the_rim_grows_rim_features_facing_the_void() -> void:
	var sites := TerrainDerivation.sites(BOARD, [_stone(Vector2i(3, 0))], EFFECTS, FEATURES)
	var site := _site_between(sites, Vector2i(3, 0), Vector2i(4, 0))
	assert_eq(site.feature.feature_name, "rim_placeholder")
	assert_eq(site.facing, Vector2i(3, 0))

func test_grove_wins_where_grove_and_fall_both_qualify() -> void:   # #188 grove fixture
	var zones: Array[InfluenceZone] = [_stone(Vector2i(3, 0)), _stool(Vector2i(-1, 0)),
			_stool(Vector2i(-2, 1)), _stool(Vector2i(-1, 1))]
	var sites := TerrainDerivation.sites(BOARD, zones, EFFECTS, FEATURES)
	assert_eq(_site_between(sites, Vector2i(0, 1), Vector2i(1, 1)).feature.feature_name, "grove_placeholder")
	var contested := _site_between(sites, Vector2i(0, 0), Vector2i(1, 0))
	assert_eq(contested.feature.feature_name, "grove_placeholder")
	assert_eq(contested.facing, Vector2i(0, 0))

func test_a_seam_between_two_regions_holds_one_feature() -> void:
	var zones: Array[InfluenceZone] = [_stone(Vector2i(3, 0)), _stool(Vector2i(-1, 0)),
			_stool(Vector2i(-2, 1)), _stool(Vector2i(-1, 1))]
	var keys := {}
	for site in TerrainDerivation.sites(BOARD, zones, EFFECTS, FEATURES):
		assert_false(keys.has(site.key), "one site per seam")
		keys[site.key] = true

func test_an_empty_board_grows_nothing() -> void:
	assert_true(TerrainDerivation.sites(BOARD, [] as Array[InfluenceZone], EFFECTS, FEATURES).is_empty())
	assert_true(TerrainDerivation.biome_ground(BOARD, [] as Array[InfluenceZone], EFFECTS).is_empty())
```
- `_site_between(sites, a, b)` returns the site whose key is that pair's canonical key, failing the test if there is none.
- `BOARD`, `EFFECTS` and `FEATURES` are `var`s set in `before_all`, because they are not constants of a `const`-able type.
- Add one equal-depth facing test, `test_a_two_sided_tie_at_equal_depth_faces_out_of_the_smaller_hex`. Use two flat single-domain regions, a Forest stool and a Stone zone whose discs meet. Use a one-feature table whose feature has **no conditions**, so an empty AND holds from both sides. Assert the facing is the lexicographically smaller `inside`.

- [ ] **Step 2: Run them to see them fail**

Run: `bash scripts/import.sh && bash scripts/test.sh terrain`
Expected: FAIL, because the classes do not exist yet.

- [ ] **Step 3: Implement** the classes in the Interfaces block. Build a `SeamContext` in `seams_from`:
  - **On-board outside:** counts via `Elevation.zone_counts`, and depths via `Elevation.depth_at`.
  - **The void:** `outside_counts = {}` and `outside_depth = 0`.
  - **`region_interior_size`:** `interior().size()` of `hex`'s clipped region.

  Each `describe()` returns a short phrase, for example `"outside Stone >= 1"`, `"drop >= 1"`, `"outside is the void"` or `"region interior >= 3"`. Mirror `DomainInfluenceCriterion.describe`.

- [ ] **Step 4: Run** `bash scripts/import.sh && bash scripts/test.sh terrain`
Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add terrain/ test/unit/terrain/
git commit -m "feat: derive biome ground and feature sites from the zones"
```

### Task 7: The three placeholder features and the table

**Files:**
- Create in `data/terrain/feature/`: `grove_placeholder.tres`, `fall_placeholder.tres`, `rim_placeholder.tres`
- Create: `data/terrain/feature_table/board.tres`
- Test: `test/unit/terrain/test_feature_table.gd`

**Interfaces:**
- Consumes: Task 6's classes.
- Produces the authored data (#188). Table order is **grove, fall, rim**.

| Instance | `feature_name` | `conditions` | `spans_drop` |
|---|---|---|---|
| `grove_placeholder` | `grove_placeholder` | inside FOREST min 1 · outside STONE min 1 · region size min 3 | false |
| `fall_placeholder` | `fall_placeholder` | inside FOREST min 1 · drop min 1 | true |
| `rim_placeholder` | `rim_placeholder` | inside STONE min 1 · void | false |

`scene` stays empty here. Task 8 adds the scenes and fills it in.

- [ ] **Step 1: Write the failing test**

```gdscript
func test_the_board_table_orders_grove_then_fall_then_rim() -> void:
	var table: TerrainFeatureTable = load(TerrainFeatureTable.BOARD_PATH)
	var names: Array[String] = []
	for feature in table.features:
		names.append(feature.feature_name)
	assert_eq(names, ["grove_placeholder", "fall_placeholder", "rim_placeholder"] as Array[String])
```

- [ ] **Step 2: Run it to see it fail**

Run: `bash scripts/test.sh terrain/test_feature_table.gd`
Expected: FAIL, because the resource is missing.

- [ ] **Step 3: Author the four `.tres`** with conditions as sub-resources. Follow the shape of `data/realm/influence_effect_table/board.tres`.

Also add `test_the_authored_table_grows_the_same_sites_as_the_specification`. It runs the grove fixture from Task 6 through `TerrainDerivation.sites` once with `load(TerrainFeatureTable.BOARD_PATH)` and once with Task 6's `_placeholders()` table (copy the helper). Assert each site's key, `feature.feature_name` and `facing` agree between the two runs. Compare names and coordinates, **not** `TerrainFeature` objects: the two tables hold different instances.

- [ ] **Step 4: Run the whole terrain suite**

Run: `bash scripts/test.sh terrain`
Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add data/terrain/ test/unit/terrain/
git commit -m "feat: author the three placeholder terrain features and their table"
```

---

## Phase 4 — Terrain on the board

### Task 8: Feature scenes that draw and animate themselves

**Files:**
- Create: `terrain/feature_body.gd` (`class_name FeatureBody extends StaticBody3D`)
- Create, each a `FeatureBody` root:
  - `terrain/grove_placeholder.tscn`;
  - `terrain/fall_placeholder.tscn`;
  - `terrain/rim_placeholder.tscn`.
- Modify: the three feature `.tres` (set `scene`)
- Test: `test/unit/terrain/test_feature_body.gd`

**Interfaces:**
- Produces:
  - `FeatureBody.TRANSITION := 0.2`;
  - `FeatureBody.appear() -> void`;
  - `FeatureBody.vanish() -> void`. It frees itself when the shrink completes.
  - `FeatureBody.is_vanishing() -> bool`.
- Scene contract:
  - root `collision_layer = 512`, `collision_mask = 0`;
  - a `MeshInstance3D` with a placeholder `BoxMesh` or `CylinderMesh`, and a `CollisionShape3D` with a `BoxShape3D` sized to it (#187);
  - **local frame:** the origin is the seam midpoint at the facing hex's top, and **+Z points out of the facing hex**;
  - a `spans_drop` feature's geometry runs from `y = 0` to `y = -1`, so `scale.y` equals the drop height in world units.
- Placeholder looks, each with a distinct flat `StandardMaterial3D` colour:
  - grove: a squat green cylinder;
  - fall: a thin blue slab;
  - rim: a violet shard leaning +Z.

- [ ] **Step 1: Write the failing tests**

```gdscript
func test_every_feature_scene_is_a_terrain_feature_body() -> void:
	for path in ["res://terrain/grove_placeholder.tscn", "res://terrain/fall_placeholder.tscn",
			"res://terrain/rim_placeholder.tscn"]:
		var body: FeatureBody = add_child_autofree(load(path).instantiate())
		assert_eq(body.collision_layer, 512)
		assert_eq(body.collision_mask, 0)
		assert_not_null(body.find_child("*", true, false) as CollisionShape3D)

func test_vanish_frees_the_body_after_the_transition() -> void:
	var body: FeatureBody = add_child(load("res://terrain/rim_placeholder.tscn").instantiate()) as FeatureBody
	body.appear()
	body.vanish()
	await wait_seconds(FeatureBody.TRANSITION + 0.1)
	assert_false(is_instance_valid(body))

func test_appear_during_vanish_reverses_and_keeps_the_node() -> void:
	var body: FeatureBody = add_child_autofree(load("res://terrain/rim_placeholder.tscn").instantiate())
	body.appear()
	await wait_seconds(FeatureBody.TRANSITION + 0.05)
	body.vanish()
	await wait_seconds(FeatureBody.TRANSITION * 0.5)
	body.appear()
	await wait_seconds(FeatureBody.TRANSITION + 0.1)
	assert_true(is_instance_valid(body))
	assert_false(body.is_vanishing())
```
(`add_child`'s return value cannot be cast that way. In the second test, instance into a local, `add_child(body)`, then use it.)

- [ ] **Step 2: Run them to see them fail**

Run: `bash scripts/import.sh && bash scripts/test.sh terrain/test_feature_body.gd`
Expected: FAIL.

- [ ] **Step 3: Implement**

The tween targets the **root's uniform `scale`** in x and z only, so a `scale.y` set for a drop survives. It grows towards 1 and shrinks towards 0. Each call kills the running tween and tweens from the current value over `TRANSITION * remaining_fraction`. Then hand-write the three scenes and set each `.tres`'s `scene`.

- [ ] **Step 4: Run them to see them pass**

Run: `bash scripts/test.sh terrain`
Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add terrain/ data/terrain/ test/unit/terrain/
git commit -m "feat: placeholder feature scenes that grow in and fade out"
```

### Task 9: The Terrain node, in the realm

**Files:**
- Create: `terrain/terrain.gd` (`class_name Terrain extends Node`)
- Modify: `realm/realm.tscn` (add a `Terrain` node and set its `board`)
- Modify: `realm/realm.gd` and `project.godot` (`debug_lift_stone` on physical key 9, `57`, which lifts the Standing Stone; #188)
- Test: `test/unit/terrain/test_terrain.gd`, `test/unit/realm/test_realm.gd` (the debug lift)

**Interfaces:**
- Consumes:
  - `RealmBoard.rebuilt`, `hexes()`, `zones`, `hex_space(hex)` (Task 4);
  - `HexSpace.set_cover`, `has_cover`, `attach`, `top_height` (Task 3);
  - `TerrainDerivation.biome_ground` and `sites` (Task 6);
  - `FeatureBody.appear` and `vanish` (Task 8);
  - `InfluenceEffectTable.BOARD_PATH`, `TerrainFeatureTable.BOARD_PATH`.
- Produces:
  - `Terrain.board: RealmBoard` (`@export`);
  - `Terrain.feature_at(key: Vector4i) -> FeatureBody`, null when nothing stands on that seam;
  - `Terrain.feature_count() -> int`.

**Behaviour:**
- **Wiring.** `_ready` loads both tables and connects `board.rebuilt` to `_rederive`.
- **Covers.** `_rederive` calls `hex_space(hex).set_cover(...)` for every hex in `board.hexes()`: the hex's effect when it is biome ground, `null` otherwise. `set_cover` makes the unchanged case a no-op.
- **Features**, diffed against `Dictionary[Vector4i, FeatureBody]`:
  - **Dead entry:** the stored body is freed (`not is_instance_valid`) or vanishing. Drop it.
  - **Kept:** same key, same `TerrainFeature` (by identity) and same `facing`. Keep the node, and re-pose it, since a drop can change.
  - **Gone:** the key is no longer a site. Call `vanish()` and drop it from the dictionary.
  - **New or changed:** instance `site.feature.scene` and `hex_space(site.facing).attach(body)`, then pose it and call `appear()`. A changed seam vanishes its old body first. Parenting under the facing `HexSpace` is what puts a feature in its Core or Wing frame (`adr/0015`, #191).
- **Pose**, local to the facing `HexSpace`:
  - `position = (center_of(toward) - center_of(facing)) * 0.5` with `y = 0`;
  - `rotation.y = atan2(n.x, n.z)`, where `n` is that offset normalised;
  - for a `spans_drop` feature, `scale.y` is `site.drop * Elevation.STEP_RATIO * HexCoordinates.CIRCUMRADIUS` when `toward` is on the board, and `space.top_height() - HexSpace.BASE_Y` on the void. Otherwise `scale.y` is `1`.
- **No caching** (#197).

- [ ] **Step 1: Write the failing tests**

`test_terrain.gd` boots `realm.tscn`, using `test_realm_pieces.gd`'s `_bare_realm` and `_place` helpers, copied in. It places pieces, then commits with `realm.board.zones = realm.state.zones(); realm.board.rebuild(realm.state.geometry.hexes())`.

```gdscript
func test_the_fall_fixture_grows_a_fall_and_biome_ground_on_the_board() -> void:
	var realm := await _bare_realm()
	_place(realm, _stool(), [Vector2i(0, 0)])
	_place(realm, _stool(), [Vector2i(1, 0)])
	_commit(realm)
	var terrain := realm.get_node("Terrain") as Terrain
	var body := terrain.feature_at(_key(Vector2i(1, -1), Vector2i(1, -2)))
	assert_not_null(body)
	assert_eq(body.get_parent(), realm.board.hex_space(Vector2i(1, -1)))
	assert_almost_eq(body.scale.y, Elevation.STEP_RATIO * HexCoordinates.CIRCUMRADIUS, 0.0001)

func test_a_lone_stool_covers_its_centre_only() -> void:
	var realm := await _bare_realm()
	_place(realm, _stool(), [Vector2i(-1, 0)])
	_commit(realm)
	assert_true(realm.board.hex_space(Vector2i(-1, 0)).has_cover())
	assert_false(realm.board.hex_space(Vector2i(0, 0)).has_cover())

func test_an_unchanged_feature_keeps_its_node_across_a_rebuild() -> void:
	var realm := await _bare_realm()
	_place(realm, _stool(), [Vector2i(0, 0)])
	_place(realm, _stool(), [Vector2i(1, 0)])
	_commit(realm)
	var terrain := realm.get_node("Terrain") as Terrain
	var before := terrain.feature_at(_key(Vector2i(1, -1), Vector2i(1, -2)))
	_commit(realm)
	assert_same(terrain.feature_at(_key(Vector2i(1, -1), Vector2i(1, -2))), before)

func test_removing_the_influence_vanishes_its_features() -> void:
	var realm := await _bare_realm()
	var a := _place(realm, _stool(), [Vector2i(0, 0)])
	_place(realm, _stool(), [Vector2i(1, 0)])
	_commit(realm)
	realm.state.remove(a)
	_commit(realm)
	var terrain := realm.get_node("Terrain") as Terrain
	assert_null(terrain.feature_at(_key(Vector2i(1, -1), Vector2i(1, -2))))

func test_aiming_a_stool_previews_its_cover_and_cancelling_reverts_it() -> void:
	var realm := await _bare_realm()
	realm.lift_from_inventory(_stool())
	realm.carry.aim(Vector2i(-1, 0))
	assert_true(realm.board.hex_space(Vector2i(-1, 0)).has_cover())
	realm.carry.cancel()
	assert_false(realm.board.hex_space(Vector2i(-1, 0)).has_cover())

func test_lifting_a_wing_drops_features_that_stood_on_it() -> void:
	# Reuse test_realm.gd's _wing_on_the_board(). Place a Standing Stone on a wing rim hex and
	# commit, so rim features stand on the wing. Then lift_wing_under_cursor() over the wing and
	# commit, and assert feature_count() equals the count recomputed by TerrainDerivation.sites
	# for the new board, and that no error was pushed.
	pass
```
`assert_same` is GUT's identity assertion, and node identity across a rebuild is exactly what is being tested.

**The sixth self-review check holds here.** `before` is captured before the call. The implementation **keeps** that node rather than replacing it, so the identity assertion matches Step 3.

Replace the `pass` in the last test with that body. `_key(a, b)` builds the canonical `Vector4i` exactly as `FeatureSite.key` does.

Add `"debug_lift_stone": KEY_9` to `EXPECTED_DEBUG_ACTIONS` in `test_project_settings.gd`. In `test_realm.gd`, add `test_debug_lift_stone_lifts_a_standing_stone`:
1. call `_debug_input` with an `InputEventAction` for `debug_lift_stone`;
2. assert `realm.carry.is_carrying()`;
3. assert the held piece's definition is `standing_stone.tres`.

- [ ] **Step 2: Run them to see them fail**

Run: `bash scripts/import.sh && bash scripts/test.sh terrain/test_terrain.gd`
Expected: FAIL.

- [ ] **Step 3: Implement** `Terrain` per the Behaviour block. Add the node to `realm.tscn` as a child of `Realm`, with `board = NodePath("../RealmBoard")`. Add `const STANDING_STONE := preload("res://data/realm/furniture/standing_stone.tres")` and the `debug_lift_stone` branch to `realm.gd`, which calls `lift_from_inventory(STANDING_STONE)`, and add the action to `project.godot`. **`realm.gd` must not name `Terrain`.**

- [ ] **Step 4: Run them to see them pass, then everything**

Run: `bash scripts/test.sh`
Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add terrain/ realm/ project.godot test/unit/
git commit -m "feat: grow biome covers and features on the realm board"
```

### Task 10: The derivation fits in a frame at full size

**Files:**
- Test: `test/unit/terrain/test_terrain_cost.gd`

**Interfaces:** consumes `TerrainDerivation.biome_ground` and `sites`.

- [ ] **Step 1: Write the test**

The board is `HexCoordinates.disc(Vector2i.ZERO, 6)`, 127 hexes. That covers the 119-hex maximum (#197) with room to spare. The zones are as dense as plausible:
- a Forest reach-1 zone on every hex where `(hex.x + 2 * hex.y) % 3 == 0`;
- a Standing Stone reach-2 zone on each of the six rim corners.

Time both calls with `Time.get_ticks_usec()` five times, take the median, and print it.

```gdscript
func test_a_full_board_derives_well_inside_a_frame() -> void:
	# ...build board and zones...
	var timings: Array[int] = []
	for i in 5:
		var start := Time.get_ticks_usec()
		TerrainDerivation.biome_ground(board, zones, effects)
		TerrainDerivation.sites(board, zones, effects, features)
		timings.append(Time.get_ticks_usec() - start)
	timings.sort()
	gut.p("terrain derivation median: %d us" % timings[2])
	assert_lt(timings[2], 16000, "one 60 fps frame; if this fails, file the caching follow-up (#197)")
```

- [ ] **Step 2: Run it**

Run: `bash scripts/test.sh terrain/test_terrain_cost.gd`
Expected: PASS, with the median printed.

**If it fails, do not add caching here.**
- Leave the assertion in place and mark the test `pending()`, with the measured number.
- Open an issue, "Cache terrain derivation", with the measurement.
- Say so in the PR.

- [ ] **Step 3: Commit**

```bash
git add test/unit/terrain/test_terrain_cost.gd
git commit -m "test: time terrain derivation on a full board"
```

---

## Phase 5 — Debug probe

### Task 11: TerrainReadout

**Files:**
- Create: `terrain/terrain_readout.gd` (`class_name TerrainReadout extends CanvasLayer`)
- Modify: `realm/realm.tscn` (add `TerrainReadout`, with `board` and `cursor` set)
- Test: `test/unit/terrain/test_terrain_readout.gd`

**Interfaces:**
- Consumes:
  - `HexCursor.targeted_hex_changed(hex)`;
  - `RealmBoard.rebuilt`, `zones`, `hexes()`;
  - `TerrainDerivation.seams_from`, `biome_ground` and `sites`;
  - `TerrainFeature.first_failure`, and `SpawnCondition.describe`.
- Produces:
  - `@export var board: RealmBoard`;
  - `@export var cursor: HexCursor`;
  - `refresh(hex: Vector2i) -> void`;
  - `text() -> String`.

**Behaviour** (#192):
- **Visibility and layout.** `visible = OS.is_debug_build()` in `_ready`. Use `MeldReadout`'s placeholder layout, offset below it at `MARGIN + HEIGHT + MARGIN`.
- **Refresh.** It refreshes on cursor change and on `board.rebuilt`, and reads `board.zones`: the board as drawn, carry preview included.
- **Lines, in order:**
  1. `hex (q, r)`;
  2. `biome ground: yes|no`;
  3. `region interior: N`, or `region interior: -` when uncovered;
  4. then per seam from `seams_from`:
     - `seam -> (q, r)  drop D|void  outside: <Domain> N, ...`;
     - per feature in table order: `  <name>  WON`, `  <name>  qualifies (lost on order)`, `  <name>  won from the other side`, or `  <name>  fails: <describe()>`.
- **Uncovered hex.** It shows `  nothing covers this hex`, which mirrors `MeldReadout.NOTHING_COVERS`.

- [ ] **Step 1: Write the failing tests**

Using the grove fixture zones on a bare `RealmBoard` (or `realm.tscn`), assert that `text()` for hex `(0, 0)` contains:
- `"biome ground: no"`;
- `"region interior: 3"`;
- `"grove_placeholder  WON"`;
- `"fall_placeholder  qualifies (lost on order)"`.

Assert that hex `(3, 3)`, which is uncovered, contains `"nothing covers this hex"`. Name them:
- `test_a_contested_seam_names_the_winner_and_the_loser`;
- `test_an_uncovered_hex_says_so`;
- `test_a_failing_feature_names_its_first_failed_condition`, which asserts `"rim_placeholder  fails: inside Stone >= 1"` on the same seam.

- [ ] **Step 2: Run them to see them fail**

Run: `bash scripts/import.sh && bash scripts/test.sh terrain/test_terrain_readout.gd`
Expected: FAIL.

- [ ] **Step 3: Implement** the readout. Wire it into `realm.tscn`, with `board = NodePath("../RealmBoard")` and `cursor = NodePath("../HexCursor")`.

- [ ] **Step 4: Run them to see them pass**

Run: `bash scripts/test.sh`
Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add terrain/ realm/realm.tscn test/unit/terrain/
git commit -m "feat: debug probe for terrain under the cursor"
```

---

## Phase 6 — Documentation

### Task 12: Record the terrain decisions

**Files:**
- Create: `documentation/adr/0021-terrain-grows-from-clipped-regions.md`
- Modify: `documentation/adr/0008-*.md` (status line: amended by 0021)
- Modify: `README.md`, in `Terminology → Biome` (line 112) and `Open Design Questions → Communicating domain influence` (line 515)
- Modify: `CLAUDE.md`, in `Architecture` and `3D Physics Layers`

**Interfaces:** none. This phase quotes decisions, not code.

- [ ] **Step 1: Write ADR 0021**, in the house style of `adr/0017`. It records:
  - **Biome ground** (#182): the interior of any region, after clipping to the board; occupancy ignored; derived.
  - **Features and conditions** (#183): the closed AND-only four-type vocabulary on one seam, which reads domains and depth only.
  - **Placement** (#185): one seam per feature, every qualifying seam spawns, table order breaks ties, facing rule, occupancy ignored.
  - **Reading** (#186): covers always shown, and three independent player-toggled layers.
  - **Bodies** (#187): `biome_ground` on the hex's own body; features never picked; shapes authored; seam-keyed diff.
  - **Preview** (#191): live on the board, interruptible 0.2 s transitions, a `Terrain` node listening to `rebuilt`, realm never reading terrain.
  - **No caching** (#197).
  - **Alternatives rejected**, taken from each ticket.
- [ ] **Step 2: Update README.**
  - **Biome:** becomes "The interior of any domain-influence region, clipped to the board. An area."
  - **Communicating domain influence:** gains a line saying the realm half is answered by `adr/0021`, while the parade-tile half stays open.
- [ ] **Step 3: Update CLAUDE.md.**
  - **Architecture:** add "Terrain code lives in `terrain/`; it reads realm types and realm never reads terrain (`adr/0021`)."
  - **Physics table:** `biome_ground`'s "Set on" becomes "an interior hex's own `HexSpace` body, beside `realm_space`", and `terrain_feature`'s becomes "each feature scene's `StaticBody3D` (authored shape)".
- [ ] **Step 4: Lint and commit**

Run: `bash scripts/lint.sh`
Expected: PASS (no `.gd` changed).
```bash
git add documentation/ README.md CLAUDE.md
git commit -m "docs: record how terrain grows from clipped regions"
```
