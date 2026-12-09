# Mooring Pier Deck Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Draw the Shipyard Mooring's pier as a wooden plank deck on posts, with each post ending in a cosmic puddle.

**Architecture:**
- A `PierSpace` (a `HexSpace` subclass with its own scene) stands in for the stone hex on pier hexes. It has a thin plank deck whose boards run along the pier.
- `RealmBoard` picks the scene and materials per hex, and swaps a node whose kind changes.
- The `Mooring` node lays one post per unique deck corner not shared with the rock, plus a puddle at each post's foot. It rebuilds them on every layout and rebuild, and fades them with the ship.

**Tech Stack:** Godot 4.7.2, GDScript, GUT 9.7.1, Material Maker 1.7 (`scripts/bake-materials.sh`).

**Spec:** `documentation/plans/2026-12-09-mooring-pier-deck-design.md` · **Issue:** #285

## Global Constraints

- Drawing only: no rule in `RealmGeometry`, `RealmState`, `MooringAttachRule` or `Swell` changes.
- A pier hex is still a `HexSpace` in `RealmBoard._spaces`, on `realm_space` (layer 1), carrying its board `hex` (`adr/0015`).
- `HexSpace` itself gains no pier code. Core and wing hexes are unchanged.
- A hex's height still follows its influence (`adr/0014`). The pier deck rises like any hex.
- Nothing draws outside its own node (`adr/0019`). The board may set the Mooring's state; the Mooring builds its own meshes.
- `DECK_THICKNESS := 0.15`, post radius `0.06`, puddle diameter `0.5`, posts reach `HexSpace.BASE_Y` (`-2.0`).
- The planks are authored in-house in the style of materialmaker.org material 31, never copied from it.
- Boards run along the pier: at `steps = 0` along the stem `(0, 1)` in the shape's frame, i.e. world +Z. `deck_turn = steps * PI / 3`.
- A corner that touches any non-pier board hex gets no post.
- Posts and puddles fade with the ship (`Mooring.SHIP_FADE_SECONDS`).
- Lint: `bash scripts/lint.sh` (100-character lines). New `class_name` → `bash scripts/import.sh`. New `.tscn` → `bash scripts/assign-uids.sh`. Commit `.uid` and `.import` sidecars.

## Review Focus

1. **A ring Swell turns the old pier root into core.** That hex must come back as a stone `HexSpace` with stone materials, not a `PierSpace` wearing planks (Task 4 test).
2. **A wing re-frame re-dresses its spaces.** `_reframe_spaces` must not put stone materials on a pier space, or the reverse (Task 4 test).
3. **Furniture influence raises a pier hex.** The post under it must lengthen on `rebuild`, not wait for the next layout (Task 5 test).
4. **Lifting and setting down the pier quickly.** Posts laid while a fade is in flight must take the current fade, not pop in fully opaque (Task 5 test).
5. **Toggling influence reading layers.** The pier deck must follow the glaze and seam layers like a stone lid (Task 4 test).

---

### Task 1: The plank bake

**Files:**
- Create: `assets/realm/planks.ptex`, `assets/realm/planks.ptex.size` (contents `512`)
- Create (by the bake): `assets/realm/planks_{albedo,normal,orm}.png` with `.import` sidecars, `assets/realm/planks.ptex.sha256`
- Modify: `assets/realm/README.md` (a row in the source table)
- Test: `test/unit/realm/board/test_planks_assets.gd`

**Interfaces:**
- Produces: `res://assets/realm/planks_%s.png` for `albedo`, `normal` and `orm`, 512 square. Boards run along the texture's **V** axis, 8 boards across **U**, tiling seamlessly in both axes. ORM: r = AO, g = roughness, b = gap mask (1 in the gaps between boards).

- [ ] **Step 1: Write the failing test** `test_planks_assets.gd`, modelled on `test_ground_assets.gd`:
  - `test_every_map_the_deck_samples_is_committed_at_its_own_scale`: each of the three maps loads and is 512×512.
  - `test_the_bake_still_matches_the_graph_it_came_from`: the SHA-256 of `planks.ptex` equals `planks.ptex.sha256`.
  - `test_the_deck_carries_no_emission_map`: `res://assets/realm/planks_emission.png` does not exist.
  - `test_the_boards_run_along_v`: along a row (fixed V), the gap mask in ORM.b changes at least 8 times; along a column, at most 4 times. That's boards along V with staggered end joints.
- [ ] **Step 2: Run it.** `bash scripts/test.sh realm/board/test_planks_assets.gd`. Expected: FAIL, the maps are missing.
- [ ] **Step 3: Author `planks.ptex`** on the structure of `ground.ptex`:
  - a `shader` node computes, per UV, the board index (`floor(u * 8)`), a per-board staggered joint offset along V, the gap mask, and grain (stretched noise along V) as a height;
  - `quantize` the per-board scalar, then `colorize` it with a weathered, slightly cool wood palette of 5 tones (greyed browns leaning toward the stone's blue-violet);
  - `normal_map` from the height;
  - a `material` node with albedo, ORM and normal wired, and emission left unwired.

  Look at the baked albedo (Read the PNG) and iterate until the boards, gaps and grain read at 512. Seamless tiling is required: everything periodic in U and V.
- [ ] **Step 4: Bake.** `bash scripts/bake-materials.sh assets/realm/planks.ptex`, then `bash scripts/import.sh`. Expected: the three PNGs and `planks.ptex.sha256` are written.
- [ ] **Step 5: Run the test.** Expected: PASS.
- [ ] **Step 6: Show the maintainer** `planks_albedo.png` with SendUserFile and say the look can still change. A later change is a re-bake only; nothing downstream depends on the pixels.
- [ ] **Step 7: Commit** the graph, `.size`, `.sha256`, the PNGs, their `.import` files, README and the test, with `feat: bake the Mooring pier's planks`.

### Task 2: Pier materials and the deck shader

**Files:**
- Create: `realm/board/pier_deck.gdshader`
- Modify: `realm/board/board_material.gd`
- Test: `test/unit/realm/board/test_board_material.gd`

**Interfaces:**
- Consumes: the Task 1 maps.
- Produces:
  - `BoardMaterial.PLANKS := "res://assets/realm/planks_%s.png"`;
  - `static func create_pier_deck() -> ShaderMaterial`, on `pier_deck.gdshader` via `_board_material(..., PLANKS, LID_UV_SCALE)`, plus `grout_width`, `hex_inradius` (= `lid_inradius()`) and `seam_floor` (= `LID_SEAM_FLOOR`);
  - `static func create_pier_edge() -> StandardMaterial3D`: albedo is `planks_albedo.png`, `uv1_triplanar = true`, `texture_filter = TEXTURE_FILTER_NEAREST`, roughness 0.9. It is worn by the deck's edge wall and by the posts.
  - The shader declares `instance uniform float deck_turn = 0.0;`.

- [ ] **Step 1: Write the failing tests:**
  - `test_the_pier_deck_wears_the_plank_bake_on_its_own_shader`: the shader's `resource_path` is `res://realm/board/pier_deck.gdshader`, and `albedo_texture.resource_path` ends in `planks_albedo.png`; likewise the normal and ORM maps.
  - `test_the_pier_deck_tiles_like_a_lid`: `uv_scale == LID_UV_SCALE` and `hex_inradius == lid_inradius()`.
  - `test_the_pier_deck_turns_per_instance`: `RenderingServer.get_shader_parameter_list`, or the shader's `get_shader_uniform_list(true)`, lists `deck_turn`, `influence_color`, `influence_strength` and `at_ceiling`.
  - `test_the_pier_edge_is_the_planks_laid_triplanar`: the albedo texture path ends in `planks_albedo.png` and `uv1_triplanar` is true.
- [ ] **Step 2: Run** `bash scripts/test.sh realm/board/test_board_material.gd`. Expected: FAIL, nonexistent function `create_pier_deck`.
- [ ] **Step 3: Write `pier_deck.gdshader`** as a copy of `lid_surface.gdshader`'s structure: the same includes, seam band, glaze and seam layers, and `seam_rock_occlusion` replaced by the gap mask (seam light shows in the gaps, `orm.b`). The difference is the UV and normal basis:
  ```glsl
  vec2 turned = mat2(vec2(cos(deck_turn), sin(deck_turn)), vec2(-sin(deck_turn), cos(deck_turn))) * world_vertex.xz;
  vec2 uv = turned * uv_scale;
  // world directions of +U and +V: the inverse turn
  vec2 u_dir = vec2(cos(deck_turn), -sin(deck_turn));
  vec2 v_dir = vec2(sin(deck_turn), cos(deck_turn));
  vec3 tangent = vec3(u_dir.x, 0.0, u_dir.y);
  vec3 binormal = -vec3(v_dir.x, 0.0, v_dir.y);
  ```
  The `mat2` here is a counter-clockwise turn of (x, z) by `deck_turn`, the same convention as `Vector2.rotated`.
- [ ] **Step 4: Implement** `create_pier_deck()` and `create_pier_edge()` in `board_material.gd`. Run the tests. Expected: PASS.
- [ ] **Step 5: Commit** with `feat: give the Mooring pier a plank deck material`.

### Task 3: The pier hex

**Files:**
- Create: `realm/board/pier_space.gd`, `realm/board/pier_space.tscn`
- Test: `test/unit/realm/board/test_pier_space.gd`

**Interfaces:**
- Consumes: `create_pier_deck()` and `create_pier_edge()` from Task 2, and `HexSpace` (`configure`, `set_depth`, `top_height`, `show_influence`, `BASE_Y`, `RISER_HEIGHT`, `_riser`, `_collision_shape`, `_top_height`, `_depth`).
- Produces:
  - `@tool class_name PierSpace extends HexSpace`;
  - `const DECK_THICKNESS := 0.15`;
  - `static func deck_turn_for(steps: int) -> float`, which returns `steps * PI / 3.0`;
  - `func configure_deck(steps: int) -> void`, which sets the Lid's instance parameter `deck_turn`;
  - `set_depth(depth: int)` overridden: the top follows `Elevation.height_for_depth` as in `HexSpace`, `_riser.scale.y = DECK_THICKNESS / RISER_HEIGHT`, and the collider is the prism from local 0 down to `-DECK_THICKNESS`.
  - `pier_space.tscn` has the same node names as `hex_space.tscn` (`Lid`, `GroundCover`, `Riser`, `CollisionShape3D`, `RefusalMark`) and the same meshes, with the script `pier_space.gd`.

- [ ] **Step 1: Write the failing tests** (use the `_space` helper pattern of `test_hex_space.gd`, with `PierSpace` built from `pier_space.tscn` and configured with the pier materials):
  - `test_a_pier_space_is_a_hex_space_on_realm_space`: `space is HexSpace`, `collision_layer & 1`, and `space.hex == Vector2i(4, -2)`.
  - `test_its_wall_is_the_deck_thickness_at_any_depth`: for depths 0, 1 and 3, `%Riser.scale.y * HexSpace.RISER_HEIGHT` ≈ `DECK_THICKNESS`.
  - `test_its_deck_rises_with_depth_like_any_hex`: `top_height()` equals `Elevation.height_for_depth(2)` at depth 2.
  - `test_its_collider_is_the_deck_slab`: the collision shape's points have y in `{0, -DECK_THICKNESS}` and nothing below.
  - `test_a_deck_turns_one_sixth_per_step`: for steps 0–5, `Vector2(stem.x, stem.z).rotated(PierSpace.deck_turn_for(steps))` points along +Y (≈ `Vector2(0, len)`), where `stem = HexCoordinates.center_of(HexCoordinates.rotate(Vector2i(0, 1), steps))`.
  - `test_configure_deck_sets_the_lids_turn`: `%Lid.get_instance_shader_parameter("deck_turn") == deck_turn_for(2)`.
  - `test_influence_reaches_the_deck_without_errors`: `show_influence(Color.RED, 0.8, true)`, with no unexpected engine errors (GUT fails on them).
- [ ] **Step 2: Run** `bash scripts/test.sh realm/board/test_pier_space.gd`. Expected: FAIL, the scene does not exist.
- [ ] **Step 3: Implement** `pier_space.gd` and write `pier_space.tscn` by hand (copy `hex_space.tscn`, swap the script). Then run `bash scripts/import.sh` and `bash scripts/assign-uids.sh`.
- [ ] **Step 4: Run the tests.** Expected: PASS. Also run `realm/board/test_hex_space.gd`: still PASS.
- [ ] **Step 5: Commit** the scene, script, `.uid`s and test with `feat: add the pier hex, a plank deck instead of a stone prism`.

### Task 4: The board lays pier hexes

**Files:**
- Modify: `realm/board/realm_board.gd` (`_place_space`, `_reframe_spaces`, `set_layout`, `_build_materials`, `set_influence_layers`)
- Test: `test/unit/realm/board/test_realm_board.gd`

**Interfaces:**
- Consumes: `PierSpace`, `configure_deck` and the Task 2 materials.
- Produces:
  - `const PIER_SPACE := preload("res://realm/board/pier_space.tscn")`;
  - `_place_space(hex: Vector2i, group: Node3D, frame: Vector2i, pier := false) -> void`, which frees and rebuilds a space whose kind (`space is PierSpace`) differs from `pier`;
  - `func _dress(space: HexSpace, frame: Vector2i) -> void`, the one place that picks deck/edge materials for a `PierSpace` and lid/riser materials otherwise, used by both `_place_space` and `_reframe_spaces`;
  - `set_layout` calls `configure_deck(mooring.steps)` on every pier space;
  - `_pier_deck_material` gets `influence_layers` in `_build_materials` and `set_influence_layers`.

- [ ] **Step 1: Write the failing tests** (a board laid with the core disc of radius 3 and `PlacedWing.new(PIER, RealmGeometry.MOORING_START_STEPS, RealmGeometry.MOORING_START_ANCHOR)` as the mooring):
  - `test_pier_hexes_are_pier_spaces_and_the_core_is_stone`: every mooring hex `is PierSpace`, and `Vector2i.ZERO` is not.
  - `test_a_pier_space_wears_the_deck_and_a_core_space_the_lid`: the pier Lid's `material_override.shader.resource_path` ends in `pier_deck.gdshader`, and the core's ends in `lid_surface.gdshader`.
  - `test_the_deck_is_turned_to_the_pier`: the pier Lid's `deck_turn` equals `PierSpace.deck_turn_for(MOORING_START_STEPS)`.
  - `test_a_swelled_pier_leaves_stone_behind`: lay again with the radius-4 core and the pier anchor moved one step out. The old root `is HexSpace and not PierSpace`, wears the lid shader, and `space_count()` is 61 + 5.
  - `test_a_moved_pier_keeps_its_planks_after_a_reframe`: lay with the pier at a new anchor (so `_reframe_spaces` runs). Every pier space still wears the deck shader.
  - `test_the_deck_follows_the_reading_layers`: `set_influence_layers(BoardMaterial.LAYER_GLAZE)`, then the pier deck material's `influence_layers` == `LAYER_GLAZE`.
- [ ] **Step 2: Run** `bash scripts/test.sh realm/board/test_realm_board.gd`. Expected: the new tests FAIL.
- [ ] **Step 3: Implement** as in the Interfaces above.
- [ ] **Step 4: Run** `realm/board/test_realm_board.gd`, `realm/test_realm_mooring.gd` and `realm/test_swell.gd`. Expected: PASS.
- [ ] **Step 5: Commit** with `feat: lay the Mooring's hexes as pier decks`.

### Task 5: Posts and cosmic puddles

**Files:**
- Create: `realm/board/cosmic_puddle.gdshader`
- Modify: `realm/board/mooring.gd`, `realm/board/mooring.tscn` (an empty `Posts` Node3D), `realm/board/realm_board.gd` (`set_layout` and `rebuild` call `_lay_pier_posts()`)
- Test: `test/unit/realm/board/test_mooring.gd`, `test/unit/realm/board/test_realm_board.gd`, `test/unit/realm/test_realm_mooring.gd`

**Interfaces:**
- Consumes: `PierSpace.DECK_THICKNESS`, `HexSpace.BASE_Y`, `create_pier_edge()`.
- Produces:
  - in `Mooring`: `const POST_RADIUS := 0.06`, `const PUDDLE_DIAMETER := 0.5`;
  - `func lay_posts(deck_tops: Dictionary[Vector2i, float], board_hexes: Array[Vector2i]) -> void`;
  - `func posts() -> Array[MeshInstance3D]` and `func puddles() -> Array[MeshInstance3D]`, for tests;
  - `static func post_corners(pier: Array[Vector2i], board_hexes: Array[Vector2i]) -> Array[Vector3]`: unique corners in board space (y = 0), keyed by `Vector2i(roundi(x * 1000), roundi(z * 1000))`, excluding any corner of a board hex that is not in `pier`;
  - in `RealmBoard`: `func _lay_pier_posts() -> void`, which builds `deck_tops` from the `PierSpace`s in `_spaces` and calls `_mooring_node.lay_posts(deck_tops, hexes())` when the mooring node exists and the pier has spaces.
- **Post:** a `CylinderMesh`, 6 radial segments, radius `POST_RADIUS`. Its top is `max(top_height of the decks touching the corner) - DECK_THICKNESS` and its bottom is `HexSpace.BASE_Y`. It wears `create_pier_edge()` and casts shadows.
- **Puddle:** a `PlaneMesh` of `PUDDLE_DIAMETER` square at `BASE_Y - 0.01`, on `cosmic_puddle.gdshader`. The shader is `render_mode unshaded, blend_add, cull_disabled, shadows_disabled`. It makes a radial falloff to a soft circle; two scrolling noise layers driven by `TIME`, mixed over a violet `(0.35, 0.1, 0.6)`, cyan `(0.2, 0.8, 1.0)` and magenta `(0.9, 0.3, 0.8)` ramp; sparse twinkling glints; and a brighter ring at radius `POST_RADIUS * 1.5 / (PUDDLE_DIAMETER / 2)` in UV. It has `cast_shadow = OFF` and no collision.
- **Fade:** replace `_fade_ship`'s single-property tween with `tween_method(_set_shown, from, to, SHIP_FADE_SECONDS)` over `var _shown := 1.0`. `_set_shown(amount)` sets `transparency = 1 - amount` and `visible = amount > 0` on the ship, every post and every puddle. `lay_posts` applies `_shown` to the meshes it builds.

- [ ] **Step 1: Write the failing tests:**
  - in `test_mooring.gd`, with `PIER` at the start site and `deck_tops` all 0.0:
    - `test_a_lone_pier_has_a_post_on_every_unique_corner`: with `board_hexes` = the pier's hexes only, the post count equals the test's own count of unique rounded corners, and no two posts share an xz position.
    - `test_no_post_stands_against_the_rock`: with `board_hexes` = the radius-3 disc plus the pier, no post's xz is within 0.001 of a corner of any disc hex.
    - `test_every_post_reaches_the_board_base`: each post's global bottom y ≈ `BASE_Y`, and its top ≈ `-DECK_THICKNESS`.
    - `test_a_post_meets_the_highest_deck_at_its_corner`: raise one hex's top to 0.5, and that hex's posts' tops ≈ `0.5 - DECK_THICKNESS`.
    - `test_every_post_stands_in_a_puddle`: `puddles().size() == posts().size()`, and each puddle's xz matches a post's, at y ≈ `BASE_Y - 0.01`.
    - `test_laying_again_replaces_the_posts`: call `lay_posts` twice; the count stays the same and old posts are freed.
  - in `test_realm_board.gd`: `test_a_raised_pier_hex_lengthens_its_posts_on_rebuild`. Lay the board with the pier, give a pier hex depth through a zone (or by calling `rebuild` after putting a zone whose `Elevation.depth_at` is > 0 on it), then call `rebuild([hex])`. The posts at that hex's corners now top out at `space.top_height() - DECK_THICKNESS`.
  - in `test_realm_mooring.gd`:
    - `test_the_posts_follow_a_move`: after the existing west move, the post count is > 0, every post's global xz is a corner of a `WEST` pier hex, and none is at a `START_HEXES` corner.
    - `test_posts_fade_with_the_ship`: after the lift, wait `_settle()`, and every post is `visible == false`. After the place, wait `_settle()`, and every post is visible with `transparency` ≈ 0.
    - `test_posts_laid_mid_fade_take_the_fade`: lift, place at once (no wait), and every post's `transparency` > 0.5.
- [ ] **Step 2: Run** the three files. Expected: the new tests FAIL.
- [ ] **Step 3: Implement** the shader, `Posts` node, `lay_posts`, `post_corners`, the fade change, and `_lay_pier_posts` (called at the end of `set_layout` and `rebuild`).
- [ ] **Step 4: Run** the three files plus `realm/test_realm_camera.gd`. Expected: PASS. Then run the whole suite with `bash scripts/test.sh`, and lint with `bash scripts/lint.sh`. Expected: all pass, lint passed.
- [ ] **Step 5: Look at it.** Render the realm once (an F6 run by the maintainer, or a headless screenshot if available) and share it.
- [ ] **Step 6: Commit** with `feat: stand the Mooring pier on posts in cosmic puddles`.
