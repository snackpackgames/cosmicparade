# Tile Volume Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Draw a fired `Tile` as a 3D volume: a thick hex slab lying glazed front up, glaze dripping down its sides, a domain rim band, rule glyphs, a lustre wash and the owner's backstamp. Also show it in UI panels as a `SubViewport` thumbnail at any size.

**Architecture:**
- **`TileView`** (`tiles/view/`) is a `Node3D` that owns its mesh and materials and draws itself from a `Tile` (`adr/0019`).
- **One tile shader** of its own, ported from the chosen prototype variant D. It shares only the 32-pixel quantising look with the realm.
- **`TileThumbnail`** (`ui/tile_thumbnail/`) wraps a `TileView` in its own `SubViewport`. The workbench and the cabinet screens use it at 240, 110 and about 40 px.

**Tech Stack:** Godot 4.7.2, GDScript, GUT 9.7.1, Forward+.

**Spec:** this plan has no design document. It implements
[#222](https://github.com/snackpackgames/cosmicparade/issues/222)'s resolution on map
[#214](https://github.com/snackpackgames/cosmicparade/issues/214). The reference implementation is the prototype
`test/prototypes/222-tile-volume/`: its `tile.gd`, `tile.gdshader` (style 3 only) and the 8×8 glyph bitmaps in its `data.gd`.

## Global Constraints

- **Shape** (#222):
  - a hex slab with circumradius `0.46` and thickness `0.3`, lying flat with the glazed front up;
  - the glaze breaks at the rim and drips partway down the sides, leaving a bare clay foot;
  - the back is bare clay.
- **Channels, each with one meaning** (#222):

  | Channel | Shows |
  |---|---|
  | Glaze colour | The face and drips: `tile.variant().colour` |
  | Rim band | `TileColours.domain(...)`. A two-domain clay splits it in two |
  | Bare clay | `clay.body_colour`, marbled with `clay.marble_colour` when its alpha is above 0 |
  | Glyphs | Action glyph plain, event glyph inside a dark badge, on the face showing |
  | Lustre | A gold lustre glyph plus a wash (below) |

- **The lustre wash** is a narrow iridescent diagonal band. It sweeps in `WASH_SWEEP = 3.4` s, once every `WASH_PERIOD = 4.0` s, and is offset per clay, so the base reads clean between bands. A constant all-over sheen was rejected.
- **The backstamp** is the owner's mark pressed into the clay back. M3 has one local player, so the mark is the glyph `&"star"`.
- **Pixel look:** quantise to a 32-pixel grid per face, as `common/surface_sampler.gdshaderinc` does with nearest filtering.
- **No realm types are drawn here**, and nothing here evaluates rules.
- **New `class_name` scripts:** run `bash scripts/import.sh` before running tests. **Hand-written `.tscn`:** run `bash scripts/assign-uids.sh` before committing.

## Review Focus

1. **Many thumbnails at once.** The cabinet shows about 30. Each one must render once (`UPDATE_ONCE`) unless it shows a lustred front, which needs the moving wash (`UPDATE_ALWAYS`). Tested in Task 3 (`test_only_a_lustred_front_keeps_rendering`).
2. **Re-showing a different tile on the same view.** Glyphs, rim and lustre must all follow the new tile, with no leftover gold glyph from a lustred one. Tested in Task 2 (`test_showing_a_plain_tile_after_a_lustred_one_clears_the_lustre`).
3. **A two-domain clay.** The rim splits and the back marbles. Tested in Task 2 (`test_a_two_domain_clay_splits_the_rim`).
4. **The back face.** It shows the clay's glyphs, never the glaze's, and no lustre glyph. Tested in Task 2 (`test_face_down_reads_the_clay_rules`).
5. **An unknown glyph name** (a new vocabulary entry with no bitmap yet) must fall back to a visible placeholder, not crash. Tested in Task 1 (`test_an_unknown_glyph_falls_back`).

---

## Phase 1 — The tile volume

### Task 1: Glyph textures

**Files:**
- Create: `tiles/view/tile_glyphs.gd`
- Test: `test/unit/tiles/view/test_tile_glyphs.gd`

**Interfaces:**
- Consumes the plan for tile data and firing rules (`documentation/plans/2026-12-06-tile-data-and-firing-rules-plan.md`): `TileEffect.glyph_name()` and `TileTrigger.glyph_name()`.
- Produces `class_name TileGlyphs extends RefCounted`:
  - `static func texture(glyph_name: StringName) -> ImageTexture`. It is 8×8, white on transparent, cached per name, and falls back to `&"unknown"` (a hollow square).
  - The names: `flip`, `project`, `root`, `stay`, `manifest`, `placed`, `flips`, `meld`, `burgeon`, `present`, `lustre`, `star` and `unknown`. They are authored as 8-string rows of `#` and `.`.
  - Copy the prototype's bitmaps where one exists (its `count` is `present`). Draw new 8×8 ones for `stay`, `manifest` and `unknown`.

- [ ] **Step 1: Write the failing tests.**
  - `test_every_vocabulary_entry_has_its_own_glyph`: for each of the 10 action and event names, `texture(name)` is 8×8 and differs from `texture(&"unknown")`. Compare `get_image().get_data()`.
  - `test_an_unknown_glyph_falls_back`: `texture(&"no_such")` has the same data as `unknown`.
  - `test_textures_are_cached`: `assert_same(texture(&"flip"), texture(&"flip"))`.
- [ ] **Step 2: Run them and confirm they fail.** Run `bash scripts/import.sh && bash scripts/test.sh tiles/view/test_tile_glyphs.gd`.
- [ ] **Step 3: Implement `TileGlyphs`.**
- [ ] **Step 4: Run the tests and confirm they pass.**
- [ ] **Step 5: Commit.** `git commit -m "feat: add 8x8 glyphs for every tile rule"`

### Task 2: The tile shader and `TileView`

**Files:**
- Create: `tiles/view/tile.gdshader`, `tiles/view/tile_view.gd`, `tiles/view/tile_view.tscn`
- Test: `test/unit/tiles/view/test_tile_view.gd`

**Interfaces:**
- Consumes: `Tile`, `TileColours.domain`, `TileGlyphs.texture`.
- Produces:
  - `class_name TileView extends Node3D`, with:
    - `const CIRCUMRADIUS := 0.46` and `const THICKNESS := 0.3`;
    - `func show_tile(tile: Tile, owner_mark: StringName = &"star") -> void`;
    - `func set_face_up(front: bool) -> void`, which rotates 180° about X with no animation (flipping in play is M5's);
    - `func is_face_up() -> bool`;
    - `func material_for(part: int) -> ShaderMaterial`, for tests.
  - The scene has three `MeshInstance3D` children, `Top`, `Bottom` and `Sides`, each with its own `ShaderMaterial` on `tile.gdshader`. They are built in `_ready` from a generated hex-slab `ArrayMesh`, as the prototype's `_mesh()` does.
  - Shader uniforms, kept from the prototype minus `style`:
    - `part`: 0 top, 1 bottom, 2 sides;
    - colours: `glaze_colour`, `clay_colour`, `clay_colour_b`, `domain_a` and `domain_b`;
    - flags: `two_domain` and `lustred`;
    - `wash_offset`;
    - textures: `glyph_effect`, `glyph_trigger`, `glyph_lustre` and `backstamp`.
- Glyphs per face:
  - the top's are the front effect and front trigger;
  - the bottom's are the back effect and back trigger;
  - `lustred` is true only when `tile.lustre != null`.
- `wash_offset` is `float(absi(hash(tile.clay.resource_path)) % 1000) / 1000.0`.

- [ ] **Step 1: Write the failing tests.** Load the placeholder roster (`TileRoster.PLACEHOLDER_PATH`) and add the view to the tree with `add_child_autofree`.
```gdscript
func test_the_top_carries_the_glaze_colour_and_the_domain_rim() -> void:
	var tile := Tile.create(_clay("Moss loam"), _glaze("Copper"), Atmosphere.Kind.OXIDATION)
	view.show_tile(tile)
	var top := view.material_for(0)
	assert_eq(top.get_shader_parameter("glaze_colour"), tile.variant().colour)
	assert_eq(top.get_shader_parameter("domain_a"), TileColours.domain(Domain.Kind.FOREST))
	assert_false(top.get_shader_parameter("two_domain"))
```
  - `test_a_two_domain_clay_splits_the_rim`: Ashwood clay gives `two_domain` true, `domain_b == TileColours.domain(FLAME)`, and on the bottom `clay_colour_b == marble_colour`.
  - `test_face_down_reads_the_clay_rules`: the bottom's `glyph_effect` is the same texture as `TileGlyphs.texture(tile.back_effect().glyph_name())`, and the bottom's `lustred` is false even for a lustred tile.
  - `test_showing_a_plain_tile_after_a_lustred_one_clears_the_lustre`: show a Sap-glow-lustred tile, then a plain one, and the top's `lustred` is false.
  - `test_set_face_up_false_turns_the_tile_over`: `is_face_up()` is false, and `basis.y` ≈ `Vector3.DOWN`.
- [ ] **Step 2: Run them and confirm they fail.**
- [ ] **Step 3: Port the shader and the slab mesh.** Keep only style 3's branches (thick slab + rim band + drips + wash), and drop the `style` uniform.
- [ ] **Step 4: Run the tests and confirm they pass.** Run `bash scripts/import.sh && bash scripts/test.sh tiles/view`. Then render it by eye once: a scratch scene with one view per placeholder clay, run with `"$GODOT" --path .`. Confirm the drips, the rim and the wash, and that the wash leaves the base readable.
- [ ] **Step 5: Run `bash scripts/assign-uids.sh` and commit.** `git commit -m "feat: draw a tile as a glazed hex slab"`

### Task 3: `TileThumbnail`

**Files:**
- Create: `ui/tile_thumbnail/tile_thumbnail.gd`, `ui/tile_thumbnail/tile_thumbnail.tscn`
- Test: `test/unit/ui/tile_thumbnail/test_tile_thumbnail.gd`

**Interfaces:**
- Consumes: `TileView`.
- Produces `class_name TileThumbnail extends SubViewportContainer`:
  - `@export var edge: int = 110`, which sets the container's minimum size and the `SubViewport` size to `edge × edge`;
  - `func show_tile(tile: Tile, front: bool = true) -> void`;
  - `func view() -> TileView`.
  - The scene holds a `SubViewport` (`own_world_3d = true`, `transparent_bg = true`) with a `Camera3D` looking down at about 55°, a `DirectionalLight3D` and a `TileView`. The container's `mouse_filter` is `MOUSE_FILTER_IGNORE`, so a parent button gets the clicks.
  - The update mode is `UPDATE_ALWAYS` when `front` and `tile.lustre != null`, and `UPDATE_ONCE` otherwise, re-armed on every `show_tile`.
  - Standard sizes, as constants on the class: `WORKBENCH := 240`, `CATALOGUE := 110`, `SHELF := 40`.

- [ ] **Step 1: Write the failing tests.**
  - `test_the_viewport_matches_the_edge`: `edge = 240` gives `SubViewport.size == Vector2i(240, 240)`.
  - `test_only_a_lustred_front_keeps_rendering`: a plain front is `UPDATE_ONCE`, a lustred front `UPDATE_ALWAYS`, and a lustred back `UPDATE_ONCE`.
  - `test_the_back_shows_face_down`: after `show_tile(tile, false)`, `view().is_face_up()` is false.
- [ ] **Step 2: Confirm they fail.** **Step 3: Implement it.** **Step 4: Confirm they pass** with `bash scripts/import.sh && bash scripts/test.sh ui/tile_thumbnail`. Then run the full `bash scripts/test.sh`.
- [ ] **Step 5: Run `bash scripts/assign-uids.sh` and commit.** `git commit -m "feat: show a tile in a UI panel as a rendered thumbnail"`
