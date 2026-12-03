# Drawing per-hex biome ground and placing feature meshes on the realm board

Research asset for [Research how the hex board can draw per-hex biomes and place feature
meshes](https://github.com/snackpackgames/cosmicparade/issues/184), a ticket on [Map: how fused
biomes and features grow out of the realm's overlaps](https://github.com/snackpackgames/cosmicparade/issues/181).

**This note gathers evidence and decides nothing.** It lays out options for the prototype
([#186](https://github.com/snackpackgames/cosmicparade/issues/186)) and the grilling tickets that
follow it. Where one option looks strongest that is said, but as a reading of the evidence, not a
choice.

Compiled 2026-12-03 against `main` at `72553e1`. Engine pin is **`4.7.2-stable`**. Engine facts
come from the `/en/4.7/` docs and from the `4.7-stable` tag of `godotengine/godot`. The docs'
"stable" alias may point at a later version, so explicit `/en/4.7/` paths are used throughout.
Anything not confirmed in a primary source is marked **unverified**.

## Question

How should the realm board draw a per-hex biome and place feature geometry, given how it is built
today? Three parts: (1) per-hex variation on the lid, (2) feature transforms and ownership,
(3) an animated "glaze" on the lid that keeps the grout bands from #163 and #170.

Decisions this note takes as given: biome ground is the **strict interior** of a clipped region and
gets a **ground cover over the lid** ([#182](https://github.com/snackpackgames/cosmicparade/issues/182)).
A feature occupies **one seam** between an inside hex and an outside neighbour, faces out of the
inside hex, may stand on a riser between two depths, and is rederived on every call
([#183](https://github.com/snackpackgames/cosmicparade/issues/183),
[#185](https://github.com/snackpackgames/cosmicparade/issues/185)). Each visible thing draws itself
(`adr/0019`).

## How the board draws today

- **Renderer is Forward+.** `project.godot` `[rendering]` sets only `msaa_3d=2` and
  `scaling_3d/mode=5` (nearest). It does not set `rendering_method`, so the default
  `"forward_plus"` applies (`notes/godot-rendering-for-pixel-mosaic-3d.md` §7).
- **One `HexSpace` scene per hex.** `RealmBoard._place_space` instances `hex_space.tscn` per hex
  (`realm/board/realm_board.gd:205-218`). That scene is a `StaticBody3D` holding `Lid` and `Riser`
  `MeshInstance3D`s, a `CollisionShape3D`, and a hidden `RefusalMark` (`realm/board/hex_space.tscn:19-40`).
- **One shared mesh per face.** Every `Lid` points at `assets/realm/hex_lid.res` and every `Riser`
  at `hex_riser.res` (`hex_space.tscn:4-5,24-30`).
- **One shared material per face.** `_build_materials` builds a single lid material and a single
  riser material for the whole board (`realm_board.gd:167-172`). `configure` hands them to every
  space as `material_override` (`hex_space.gd:81-89`). The code comment gives the reason: "a
  material per hex would be one draw call per hex per face".
- **Height is a transform, not a uniform.** `set_depth` moves the body to
  `Elevation.height_for_depth(depth)` and sets `Riser.scale.y` (`hex_space.gd:94-98`). The riser
  shader then reads its drop from `MODEL_MATRIX[3].y` so that it needs no per-hex uniform
  (`riser_surface.gdshader:45-61`). **That is the repo's precedent for carrying per-hex data
  through the instance rather than through the material.**
- **Frames.** A space's xz is measured from its group's frame, which is `Vector2i.ZERO` for `Core`
  and the anchor for a `Wing` (`hex_space.gd:75-85`, `wing.gd:54-60`). Its y is absolute.
- **Reconciliation is by diff.** `set_layout` keeps the node for a hex that is still present
  (`realm_board.gd:71-91`). `rebuild(changed_hexes)` re-depths only the hexes it is given
  (`realm_board.gd:119-123`). The realm collects those hexes in `_touched` (`realm/realm.gd:400-427`).
- **Board size.** Up to **119** hexes: a core of 91 plus four wings
  (`README.md:190-196`, `adr/0015`). At that size there are 238 visible `MeshInstance3D`s
  (lid + riser). The refusal mark is usually hidden.

**Draw cost today (engine fact + inference).** Forward+ automatically instances
`MeshInstance3D`s "that use the same mesh and material: no manual setup is required". The material
must be opaque or alpha-tested. This is "only implemented in the Forward+ renderer, not Mobile or
Compatibility" (Optimizing 3D performance). In engine source, consecutive render elements merge
into one instanced draw when `sort_key1`/`sort_key2` match and neither element is a multimesh or
has a `mesh_instance` (`render_forward_clustered.cpp`, `_fill_instance_data`). The sort key packs
`geometry_id`, `surface_index`, `lod_index`, `material_id`, `shader_id` and `priority`, among
other fields (`render_forward_clustered.h`, `GeometryInstanceSurfaceDataCache::sort`). So all 119
lids should be one draw per pass, and all 119 risers one more. **Inference, not profiled.** The
scene tree (Core vs Wing parent) plays no part in the key. The `RefusalMark`'s alpha-blended
`StandardMaterial3D` (`hex_space.tscn:14-17`) is never auto-instanced.

## 1. Per-hex variation on the lid

The engine facts that decide most of this:

- **`instance uniform` does not break auto-instancing.** Each instance writes its own
  `instance_uniforms_ofs`, the "base offset in global buffer for instance variables", into its
  per-instance data. That field is not part of the merge comparison
  (`render_forward_clustered.h` `InstanceData`; `.cpp` `_fill_instance_data`). Per-hex values
  therefore travel alongside the transform within the same instanced draw. This comes from reading
  the source, **not from a profile**.
- **Limits.** "A practical maximum limit of 16 instance uniforms per shader." They support "only
  regular scalar and vector types", with no textures or arrays. The documented workaround is a
  texture array in a regular uniform, indexed by an instance uniform. Set at runtime with
  `GeometryInstance3D.set_instance_shader_parameter`. They are available in `spatial` and
  `canvas_item` shaders, not Fog/Sky/Particles (Shading language; GeometryInstance3D).
  Behaviour under the Compatibility renderer is not stated (**unverified**). This project does not
  use Compatibility.
- **A different material is a different batch.** `material_id` is in the sort key, so each
  distinct material is its own instanced draw. That cost is per biome visible, not per hex.
- **Decals** cannot use custom shaders ("decals cannot use custom shaders"). They are Forward+ and
  Mobile only. Forward+ has a default limit of 512 clustered elements in view, a pool shared with
  the other clustered elements; raise it with Max Clustered Elements. Mobile allows only 8 decals
  per Mesh resource. They project along −Y through their AABB and are filtered by `cull_mask`
  against `VisualInstance3D.layers`. Their textures share an atlas whose filter is one global
  project setting (Using decals; Decal).
- **MultiMesh** draws all its instances "with a single draw call". Every instance "will always
  render" because the whole thing is "spatially indexed as one". Per-instance data reaches the
  shader as `INSTANCE_CUSTOM` when `use_custom_data` is true (MultiMesh). A MultiMesh carries no
  collision of its own.

| Option | Draws at 119 hexes (Forward+) | Fit with the lid shader | Fit with `adr/0019` / `adr/0015` |
|---|---|---|---|
| **A. A material per biome** on `Lid` (shared per effect, never per hex) | 1 instanced draw per distinct lid material in view, so roughly 1 + number of visible biomes | Each is a `ShaderMaterial`, either on `lid_surface.gdshader` with different parameters or on its own shader. Grout and seam code is reused through `hex_seam.gdshaderinc` | Good: the hex swaps its own `material_override`. One trap: an effect's material must be shared, because `adr/0017` notes that set equality breaks if an effect is instanced per hex. A new shader per biome also means a new pipeline to compile (first-use hitch **unverified**) |
| **B. `instance uniform`s** on one lid material (biome index, tint, intensity, interior flag) | Unchanged at 1 lid draw (source reading above) | Add up to 16 scalar/vector instance uniforms. Per-biome textures go in a `sampler2DArray` indexed by an instance uniform. Fits the riser's existing "per-hex data rides the instance" pattern. It also supplies the per-hex data `hex_seam.gdshaderinc:22-25` says the board lacks to tell the rim from the interior | Good: the hex calls `set_instance_shader_parameter` on its own `Lid`. The catch is that one shader has to express every biome, so a ground cover that is real geometry is out |
| **C. `MultiMesh`** for all lids | 1 draw, but no per-instance culling. In Forward+ this saves nothing over auto-instancing (the docs limit auto-instancing to Forward+, so MultiMesh only pays off on Mobile/Compatibility) | `INSTANCE_CUSTOM` replaces instance uniforms. `MODEL_MATRIX`-based tricks such as the riser's drop would need rechecking against multimesh transforms (**unverified**) | Poor: one node draws every hex's lid, which `adr/0019` forbids. It also cuts across Core/Wing frames, and a carried wing's lids would have to leave the buffer |
| **D. A `Decal` per interior hex** (child of `HexSpace`) | Clustered, so no extra mesh draws. Counts against the 512 clustered elements; 119 decals plus lights fit (**inference**) | No custom shader, so no animated glaze except by tweening decal properties. A −Y projection box also catches the riser walls below and any furniture, unless `cull_mask` and the box height exclude them. Decals paint over the grout band unless the decal texture masks the rim | Fits `adr/0019` as a child, but fights the art: cannot be animated, cannot follow the tessera grid, and would not work if the project ever moved off Forward+/Mobile |
| **E. A ground-cover mesh** (`GroundCover` child in `hex_space.tscn`, beside `RefusalMark`) | 1 extra instanced draw per distinct (cover mesh, cover material) in view. Opaque or alpha-scissor stays instanced. Alpha-blend is never instanced | Its own shader, which can carry B's instance uniforms and the glaze in §3. If it is inset inside `lid_inradius() - grout_width` (`board_material.gd:94-96`), the lid's own grout band stays visible around it untouched. Can carry real relief (tufts, crystals), which suits terrain that "grows up out of" the board (`CLAUDE.md`, `adr/0001`) | Best literal fit for #182's "a ground cover over the lid" and for #165's lid/riser split. The hex shows or hides its own child, and the realm only sets its state. Could be an authored `PackedScene` per effect, instanced as a child of the hex |

**What the evidence points at.** E for the *shape* of the cover, and B for the *per-hex values*
on it. Together they keep the board at a handful of instanced draws whatever the biome mix, and
both are a hex dressing its own child. A is the cheap fallback if per-biome art diverges too far
for one shader. C and D each break a project rule (`adr/0019`, or the shader-driven mosaic look)
for no draw-call gain under Forward+.

## 2. Placing a feature on a hex, a seam, or a riser drop

**The math, using the repo's own layout.** `HexCoordinates` is flat-top axial with
`CIRCUMRADIUS = R = 1.0` (`common/hex_coordinates.gd:3-5`).

- Centre: `center_of(q, r) = (1.5·R·q, 0, √3·R·(r + q/2))` (`hex_coordinates.gd:24-29`).
- Neighbour across side *i*: `b = a + DIRECTIONS[i]` (`hex_coordinates.gd:8-15,40-44`). Centres
  are √3·R apart, so the seam midpoint is the plain average of the two centres. It lies at
  √3/2·R = `BoardMaterial.INRADIUS` from each centre (`board_material.gd:29`).
- Outward normal: `n = (center_of(b) - center_of(a)).normalized()`. In `atan2(z, x)` terms,
  `DIRECTIONS[0..5]` sit at 30°, −30°, −90°, −150°, 150° and 90°, so stepping the list forward
  turns the normal by −60°. The seam's two endpoints are the corners at the normal's angle ±30°,
  which are entries of `corner_offsets()` (`hex_coordinates.gd:32-37`, corners at 60°·k). Check for
  *i* = 0: corners (1, 0, 0) and (0.5, 0, 0.866), midpoint (0.75, 0, 0.433) = ½·center_of(1, 0). ✓
- Yaw: for a feature scene authored facing **+Z**, `Basis(Vector3.UP, atan2(n.x, n.z))` turns +Z
  onto `n`. Alternatively, `Basis.looking_at(n, Vector3.UP, true)` treats +Z as the front ("asset
  front"). The default `looking_at` aims **−Z** at the target (Basis docs). Which axis a feature
  scene's front is on is a convention still to be written down.
- Heights: a hex's top is `Elevation.height_for_depth(d) = d · 0.35 · R` (`realm/influence/elevation.gd:6-7,46-47`).
  `drop = height(d_a) − height(d_b)` across the seam. #183's signed drop condition is
  `d_a − d_b ≥ k`. A void seam has no `d_b`. Its natural floor is the board base
  `HexSpace.BASE_Y = −2.0` (`hex_space.gd:27`), or "off the bottom of the rock" if a fall should
  keep going.
- Spanning a riser: the feature's top sits at `height(d_a)` and its length is `|drop|`. Scaling an
  authored nominal-height mesh by `|drop| / NOMINAL` is the same move `set_depth` makes on the
  riser (`hex_space.gd:98`, `RISER_HEIGHT := 1.0`). A feature pinned flush against the wall needs
  a small outward offset along `n`. The riser may be inset or bevelled inside R
  (`assets/realm/README.md`, #170), so the right offset depends on the baked mesh and is
  **unverified** until a prototype measures it.
- On a hex (no seam): `center_of(hex)` and `height(depth)`, the same pose `PrismStack.draw` uses
  (`prism_stack.gd:26-36`). The ticket decisions give features no on-hex footprint today. This
  case only matters for ground-cover props.
- Canonical seam key: an unordered pair. #185 already fixes the facing from depth and then "a fixed
  coordinate order", so a key such as `(lesser hex, direction index)` falls out of the same order.

**Who owns the node, and in which frame.**

| Parent | Frame | Follows a wing move / carry | Follows a depth change | Notes |
|---|---|---|---|---|
| **The inside hex's `HexSpace`** (a `Features` child it owns) | hex-local: position = `n·INRADIUS` in xz, y = 0 at its own top | Free: spaces move with their group (`realm_board.gd:192-196`). They vanish while the wing is held (`realm_board.gd:67-69`), and so would their features | Free for the top. The length still has to be reset when `d_b` changes | The facing hex is well defined by #185, so ownership is unambiguous. The hex holds a child scene and the realm sets its state, the `RefusalMark` pattern (`adr/0019`). A rederivation that moves the winner to the other side moves the node to the other hex |
| **The group (`Core`/`Wing`)** | group-local, offset from the anchor as in `hex_space.gd:83` | Free | Must be repositioned | Matches `adr/0015`'s "a frame for placing meshes, not a coordinate space" exactly. A seam on the Core/Wing boundary belongs to whichever group the inside hex is in |
| **A `Terrain` sibling with `top_level` features** | board coordinates, like `PrismStack` (`prism_stack.gd:15-16`) | Must be redrawn | Must be repositioned | Simplest math. The derivation is already pure, so a redraw is a re-query. But a node then lays out other things' placements, which comes closest to the deleted `FurnitureView` that `adr/0019` names |

**Following a rederivation.** The derivation is pure and stored nowhere (#185). The view has three
choices:

- **Free and reinstance everything** on each change: the simplest code. It loses node identity,
  so a grow-in or fade (#191) has nothing to animate between. `PackedScene.instantiate` cost at a
  few dozen features is **unverified** and not profiled.
- **Diff keyed by seam**: keep the node if the same feature still wins with the same facing,
  re-pose it if only the drop changed, free it if the seam lost its feature, and instance one if
  a seam gained one. This mirrors `set_layout`'s "reconciliation costs the change and not the
  board" (`realm_board.gd:71-73`). It also reuses the `_touched` hex set the realm already
  gathers: a seam needs re-checking when either of its hexes is touched (`realm.gd:400-427`).
  This keeps node identity, which #191's transitions need.
- **Pool by feature type**: only worth it if instancing shows up in a profile. There is no
  evidence either way.

## 3. An animated "glaze" on the lid

**What the lid does now** (`realm/board/lid_surface.gdshader`):

- Texture UV is **world-space**: `world_vertex.xz * uv_scale` (`:46,51,75`). The tile spans 4
  world units (`LID_UV_SCALE`, `board_material.gd:47-48`). `ground_albedo.png` is 512×512, which
  is 128 texels per world unit. Albedo is nearest-filtered through the shared sampler
  (`common/surface_sampler.gdshaderinc:8`).
- Grout is **model-space and analytic**. `reach` is the max of three dot products against the
  flat-top edge axes, and `seam = step(hex_inradius - grout_width, reach)` (`:59-69`). It is a hard
  0/1 mask, deliberately not `smoothstep`.
- The output takes albedo down under the seam, puts emission only on the seam, and breaks that
  emission by the rock mask `orm.b` (`:90-92`). There is no web on the lid, and the seam stays
  under bloom: about 0.3 linear against `glow_hdr_threshold = 0.85`, which
  `test/unit/realm/test_realm_lighting.gd:58` pins (`:17-22`).
- **No project shader reads `TIME` yet** (grep of `*.gdshader*` outside the vendored skill trees).

**Where a glaze slots in.** The 0/1 `seam` mask already exists, so a glaze term can be multiplied by
`(1.0 - seam)` and the grout band stays exactly as it is. The term can go into `ALBEDO` (a tint
that moves) or `EMISSION` (dust that glows), or both. Under biome ground it would belong on the
ground-cover shader (option E), with the lid's grout left showing around an inset cover. Three
details carry the mosaic look:

- **Quantise to the tessera grid.** Evaluate the swirl at `floor(world_vertex.xz * uv_scale * 512.0)`
  (or a coarser multiple), so it steps per tessera rather than sliding smoothly under the
  nearest-filtered texels. Otherwise the motion reads as a gradient, which `adr/0001` and
  `adr/0004` reject.
- **Keep it under bloom, or choose deliberately to cross it.** Additive glaze emission plus the
  seam floor must stay below 0.85 linear, or the lid starts blooming. The lid shader's own header
  argues that bloom belongs on cut faces. Any change there is an art decision against a pinned
  test.
- **Per-hex identity through instance uniforms.** Which pattern, which authored colour, and an
  intensity amplified by depth (`adr/0017`) can all ride instance uniforms on one material (§1 B).
  The field is sampled in world space, so neighbouring hexes with the same values swirl as one
  continuous field across the seam. Where the values differ, the change falls on the seam, which
  is already a grout line.

**Cost.** `TIME` is a built-in, so animating needs no per-frame uniform upload from script and
does not touch batching. The added cost is fragment ALU, plus at most one noise-texture fetch,
on lid pixels the shader shades already. That is cheap in the abstract but **unmeasured** here.
Watch one artefact: `TIME` "repeats after every 3,600 seconds", configurable with
`rendering/limits/time/time_rollover_secs` (Spatial shader reference). A swirl whose period does
not divide the rollover will jump once an hour.

**Verdict on practicality (evidence, not decision).** Practical, and it costs the grout nothing,
because the grout is a separate analytic mask that a glaze term can multiply out. The open
questions are art questions: albedo or emission, how coarse the quantisation, and whether risers
glaze too. Those belong to #186.

## What this means for the open tickets

- **#186 prototype**: can be built as `GroundCover` (E) plus instance uniforms (B), with a
  tessera-quantised `TIME` glaze masked by `1 - seam`. A material per biome (A) is the fallback to
  compare. Measure draws with the in-editor monitor rather than trusting the source reading above.
- **#187 physics bodies**: features are child scenes, so each can carry its own `terrain_feature`
  body in the frame of whatever parent is chosen. The seam math above gives a collision box pose
  directly. A `GroundCover` child sits naturally beside the `realm_space` body it might share.
- **#188 placeholder features**: a riser-spanning feature needs only `|drop|`, the seam midpoint,
  `n` and a +Z front convention. A void feature needs a chosen floor (`BASE_Y` or below).
- **#191 carry preview / transitions**: grow-in or fade needs node identity across rederivations,
  which favours a seam-keyed diff. Previewing a would-be cover can be one instance uniform on the
  hex (for example a ghost amount) without breaking the batch.
- **#192 debug build**: the seam key `(hex, direction)`, the midpoint and `n` are exactly what a
  board-wide seam overlay or a per-hex probe would print or draw. An instance-uniform "debug tint"
  could mark interior hexes with no extra nodes.

## Sources

- [Shading language — per-instance uniforms (4.7)](https://docs.godotengine.org/en/4.7/tutorials/shaders/shader_reference/shading_language.html)
- [Spatial shaders — `TIME`, `INSTANCE_CUSTOM`, `MODEL_MATRIX` (4.7)](https://docs.godotengine.org/en/4.7/tutorials/shaders/shader_reference/spatial_shader.html)
- [Optimizing 3D performance — automatic instancing (4.7)](https://docs.godotengine.org/en/4.7/tutorials/performance/optimizing_3d_performance.html)
- [Optimization using MultiMeshes (4.7)](https://docs.godotengine.org/en/4.7/tutorials/performance/using_multimesh.html) and [MultiMesh (4.7)](https://docs.godotengine.org/en/4.7/classes/class_multimesh.html)
- [Using decals (4.7)](https://docs.godotengine.org/en/4.7/tutorials/3d/using_decals.html) and [Decal (4.7)](https://docs.godotengine.org/en/4.7/classes/class_decal.html)
- [GeometryInstance3D (4.7)](https://docs.godotengine.org/en/4.7/classes/class_geometryinstance3d.html) and [Basis (4.7)](https://docs.godotengine.org/en/4.7/classes/class_basis.html)
- Engine source at `4.7-stable`: [`render_forward_clustered.cpp`](https://github.com/godotengine/godot/blob/4.7-stable/servers/rendering/renderer_rd/forward_clustered/render_forward_clustered.cpp) (`_fill_instance_data`: repeat and merge condition, `instance_uniforms_ofs`) and [`render_forward_clustered.h`](https://github.com/godotengine/godot/blob/4.7-stable/servers/rendering/renderer_rd/forward_clustered/render_forward_clustered.h) (sort-key fields, `InstanceData`, `MAX_REPEATS`)
- Repo: files cited inline. Issues [#163](https://github.com/snackpackgames/cosmicparade/issues/163), [#165](https://github.com/snackpackgames/cosmicparade/issues/165), [#170](https://github.com/snackpackgames/cosmicparade/issues/170), [#182](https://github.com/snackpackgames/cosmicparade/issues/182), [#183](https://github.com/snackpackgames/cosmicparade/issues/183), [#185](https://github.com/snackpackgames/cosmicparade/issues/185)
