# The hex prism becomes art you can open

## Intent

A hex's geometry is written by hand, in GDScript, one triangle at a time. `HexSpace._build_mesh`
walks six corners twice and pushes 54 vertices through two `SurfaceTool`s, setting a normal, a
UV and a UV2 on each. To change the shape of a hex — bevel the lid's rim, inset a wall, taper the
prism so the board reads as floating rock — you edit that code and get the winding right by hand.

The maintainer wants to open the hex, change it, and have the change stick.

Today the editor actively prevents that. `HexSpace._notification` wipes the mesh, the collision
shape and both materials before every editor save and rebuilds them after, so `hex_space.tscn` on
disk holds an empty `MeshInstance3D` by design. You can see a hex in the viewport and you cannot
touch it: any edit is thrown away on save. That is deliberate — a hex's height is derived from the
influence on it (`adr/0014`) and an authored copy could drift from what the runtime makes — but it
throws out the shape along with the height, and only the height needed throwing out.

This replaces the hand-written geometry with two mesh resources baked from a CSG scene the
maintainer can open and reshape, and reduces height to a node transform so the derived rule
survives untouched.

### Why now

The bare-ground work (#165) just gave the lid and the riser their own materials on their own mesh
surfaces. That made the geometry code more intricate, not less — a two-surface commit, a fixed
surface order, and a `_dress` call that has to re-run on every rebuild because surface overrides
are held against surface indices. It is the right moment to stop hand-authoring the thing those
surfaces live on.

### What this is not about

Performance. The worry that prompted this was that hand-building the mesh would become CPU bound;
measurement says it will not. On a full 91-hex board at the concentric ceiling (`adr/0015`):

| | |
|---|---|
| Cold build, all 91 hexes | 4.4 ms, once |
| Rebuild every hex's depth at once | 3.3 ms (~36 µs a hex) |
| `_build_mesh` alone | 20 µs a hex |
| The same shape via `CylinderMesh` | 3 µs a hex |

`set_depth` runs only when a depth changes — furniture placed or moved, or a Swell. There is no
`_process` or `_physics_process` anywhere in `realm/`, `common/` or `ui/`. The worst case that can
be constructed is a fifth of one 60 fps frame, once, on a button press.

This design does make that cost disappear, because nothing builds a mesh any more. That is a
side effect, not the reason.

## Goals

1. **The hex's shape is openable and editable.** The maintainer opens one scene in Godot, changes
   the shape, re-bakes, and the game draws the change.
2. **The geometry stops being code.** `_build_mesh`, `_add_vertex` and the UV2 channel go away.
3. **Height stays derived.** Nothing authored encodes a hex's height; `Elevation.height_for_depth`
   remains the only source, so `adr/0014` is untouched.
4. **The lid and the riser keep their own materials**, as #165 settled.
5. **Winding stops being a hazard.** The bug class behind #150 — 18 triangles wound inside out,
   invisible to 389 green tests — becomes unreachable, because the authoring tool decides winding.
6. **The board looks identical on the first bake.** The change lands provably invisible; reshaping
   is what the maintainer does next, in the editor, not part of this work.

## Non-goals

- Reshaping the hex. The first bake reproduces today's silhouette. Bevels, tapers and insets are
  the point of the work but not inside it.
- Draw calls. The board stays at two per hex, as it is today. `MultiMeshInstance3D` would cut it to
  two for the whole board but costs the per-hex `StaticBody3D` that `HexCursor` raycasts against,
  and nothing has shown a need.
- Furniture. `FurnitureView` builds its own prisms by hand too (`furniture_view.gd:110`, which
  cites `HexSpace._build_mesh` for its winding). Leave it; it is a separate decision with its own
  shape vocabulary, and it should be made after this one has been lived with.
- Authoring the board's materials. Those stay built in code from `HexCoordinates.CIRCUMRADIUS`,
  because `hex_inradius` must follow it and Godot cannot read a shader default back without a
  rendering server.

## Anti-goals

Things that would make this a failure even if it worked:

- **A second source of truth for hex size.** `HexCoordinates.CIRCUMRADIUS` calls itself the single
  source of truth for hex size. An authored mesh puts a radius in a file. If those can drift
  silently, this change has made the project worse.
- **A bright ring at the hex rim.** #165 spent its whole design budget on the hex boundary reading
  as a seam in rock rather than as neon piping. Any authored geometry that lights up at the
  boundary undoes it.
- **Generated state landing in a `.tscn`.** The existing save-wipe exists for a real reason. The new
  design has fewer generated things but they still must not reach disk.
- **A bake that can drift from its source.** A reshaped CSG scene with a stale committed mesh, and
  nothing failing, is the same failure `test_ground_assets` was written to prevent for the textures.

## Constraints

- Godot 4.7.2-stable, Forward+, GDScript. `gdlint` with `max-line-length: 100`.
- **Godot cannot sculpt a mesh.** There are no vertex-editing tools. "Open it and change it"
  resolves to exactly three authoring surfaces: a primitive's parameters, a CSG tree, or a file
  authored in another program. This is the constraint that shaped the approach.
- There are no 3D asset files in the project today; every mesh is procedural. Blender is not
  installed on the maintainer's machine. Whatever lands here is the project's first authored mesh.
- `adr/0014`: a hex's height follows the influence on it. `adr/0015`: the board is generated from
  its radius, never stored.
- `adr/0001`: the pixel-mosaic look sits on 3D geometry; the board floats against the skybox, so
  its underside is in principle visible.
- `.import` and `.uid` sidecars are committed (CLAUDE.md).
- Both board shaders derive their UVs from world position and ignore what the mesh writes —
  verified in `lid_surface.gdshader` and `riser_surface.gdshader`. Mesh UVs are free.

## Approaches

Three authoring surfaces were considered, since that is what the no-sculpting constraint leaves.

### Rejected: `CylinderMesh` with `radial_segments = 6`

The literal reading of "use Godot nodes", and the shape is exactly right — it is what the winding
convention was measured against in the first place. Editable as four inspector sliders with no new
files and no new tools.

Rejected on two counts. `PrimitiveMesh` always produces exactly one surface, so the lid/riser split
from #165 would have to come back as a branch inside one shader — undoing that work. And the whole
vocabulary is radius, height, segments and caps: you can tweak four numbers, not reshape anything.
It does not meet goal 1.

### Rejected: model it in Blender, import glTF

Unlimited reshaping, two material slots are natural, the exporter handles winding and normals, and
`assets/realm/` already holds art sources beside their bakes (`cobble.ptex` → `cobble_*.png`), so a
`.blend` beside a `.gltf` would fit the existing convention exactly.

Rejected because Blender is not installed on the maintainer's machine and this would put a second
tool in the loop for a shape that is six corners and a height. It stays the right answer later, if
the hex ever wants geometry CSG cannot express.

### Chosen: a CSG scene in Godot, baked to committed meshes

The maintainer picked this. It stays in the editor that is already open, and it still ends in a
committed resource rather than runtime boolean work.

What a probe established, running CSG headlessly under GUT (the measurements below are from that
probe, not from documentation):

- `CSGShape3D.bake_static_mesh()` keys surfaces by material: two materials produce two surfaces, in
  child order.
- **Winding comes out correct.** Zero of 20 triangles were inside out, against Godot's actual
  convention — a visible triangle's right-hand normal points away from the side it is seen from.
  Goal 5 is satisfied by the tool, not by a test.
- With `smooth_faces = false` the normals are flat and exact: for a hexagonal prism, 12 vertices up,
  36 horizontal, 12 down.
- The bake is **unindexed**, so `test_hex_space.test_every_face_is_wound_so_it_is_not_culled` keeps
  working as written.
- The hexagon lands with its corners on ±X, which is already `HexCoordinates.corner_offsets()`.
  After the one rotation below, all six top corners match it to within 1e-4.
- `bake_static_mesh()` ignores the baking node's **own** transform and bakes in its local space. A
  rotation must therefore sit on a child under the bake root. Baking a `CSGCombiner3D` does apply
  its children's transforms.
- `CSGPolygon3D` extrudes an XY polygon along **−Z**, so the tree needs a −90° X rotation on the
  polygon to stand the prism up with its top face at local y = 0 and the extrusion running down.
- The baked mesh round-trips through `ResourceSaver.save` to a `.res` and back with its surface
  material null, which is what is wanted: materials stay built in code.

### A boolean union was considered inside the chosen approach, and dropped

The obvious shape is one CSG tree: a prism for the walls, a thin slice unioned on top for the lid,
two materials, two surfaces — mirroring the mesh that exists today.

It does not work. A unioned lid contributes its own **vertical rim band** wearing the lid material —
12 of its 16 triangles. On that band the lid shader's reach is constant at the inradius, so
`step(hex_inradius - grout_width, reach)` is 1 across the whole thing and the band lights up as a
solid ring at the hex rim. That is the anti-goal above, hit directly.

So: **two independent CSG trees, baked to two meshes, drawn by two `MeshInstance3D` nodes.** No
boolean, no weld, no rim band that the shader can't account for. Three further things fall out of it
for free:

- The fragile "surface 0 is the lid, surface 1 is the riser" invariant becomes two named nodes
  visible in the scene tree. `_dress` and the surface-override bookkeeping disappear, and with them
  the bug fixed late in #165, where a `MeshInstance3D` kept its overrides when its mesh was nulled.
- The lid never scales, so authored rim detail is exact at every depth. Only the riser stretches.
- The two shapes are reshaped independently, which is how a maintainer would want to work on them.

## The design

### Where height goes

Both meshes are authored with their **top face at local y = 0**, extending downward. `Lid` and
`Riser` share a parent — the `HexSpace` body itself — so one move on the parent carries both faces,
and the offset between them is authored in the scene rather than recomputed per hex. A hex's height
stops being geometry and becomes two assignments:

- `HexSpace.position.y = top_height`. That is the whole of the elevation: the body, both faces and
  the collision shape rise together.
- `Riser.scale.y` stretches the wall so its base lands on `BASE_Y`. The riser is the only node the
  runtime touches.

**`Lid` is never written to at runtime.** It stays at its authored local y = 0 and `Riser` at its
authored `-LID_THICKNESS`, so the gap between the two faces is a property of the authored geometry
and no thickness appears in GDScript at all.

`top_height` still comes from `Elevation.height_for_depth(depth)` and nothing else, so goal 3 holds:
no authored file contains a height.

This changes what `HexSpace.position` means — its xz is the hex centre as before, and its y is now
the top face — so `test_it_sits_at_its_hex_centre` has to say so. Nothing outside the tests reads
it: `FurnitureView` takes its heights from `Elevation.height_at` directly (`furniture_view.gd:69`),
and `HexCursor` reads `collider.hex`, not a position.

The riser's Y scale is safe. For a scale of (1, s, 1) the normal matrix is (1, 1/s, 1), which maps a
horizontal normal to itself exactly — a vertical face stays vertical. Both shaders rebuild their own
tangent basis anyway. And the wall only stretches **1.7× across the whole depth range** (2.0 units
tall at depth 0, 3.4 at depth 4), so even authored vertical detail on a wall would vary by about a
quarter either side of the mean. The wall's detail is all texture today, derived from world position
in the shader, so nothing visible stretches at all.

### What UV2 was for, and where it goes

The riser shader needs to know how far a fragment falls below **its own hex's** top face, to grout
the lip of a wall. One material serves the whole board, so it cannot be a uniform, and today the
mesh carries it per-vertex in `UV2.x`.

With the riser node's origin **at its own top face**, that number is the model matrix:

```glsl
drop = MODEL_MATRIX[3].y - world_vertex.y;
```

Exact by construction, and UV2 goes away entirely — along with `_add_vertex`, the whole reason it
existed, and the two tests that pin its channels.

### Files

**New, under `assets/realm/`** — art sources live beside their bakes, as `cobble.ptex` does:

- `hex_prism_source.tscn` — authoring only, never instanced by the game. Two `CSGCombiner3D` roots,
  `Lid` and `Riser`, each holding one `CSGPolygon3D` rotated −90° on X with a hexagon polygon
  derived from `HexCoordinates.CIRCUMRADIUS`. This is the file the maintainer opens.
- `hex_lid.res`, `hex_riser.res` — the committed bakes, with their `.uid` sidecars.
- `hex_prism_source.tscn.sha256` — the source's hash, exactly as `ground.ptex.sha256` works.

**New, under `scripts/`:**

- `bake-meshes.sh` — sibling to `bake-materials.sh`. Runs Godot headless on the source, bakes both
  roots, saves both meshes, writes the hash. Re-baking is one command.

**Modified:**

- `realm/hex_space.tscn` — gains `Lid` and `Riser` `MeshInstance3D` children pointing at the two
  baked meshes, with the depth-0 transform as their authored default. Loses the single
  `MeshInstance3D`.
- `realm/hex_space.gd` — `_build_mesh` and `_add_vertex` deleted. `set_depth` sets two transforms
  and rebuilds the collision prism. `_dress` and the surface-override loop deleted; each node takes
  a `material_override`. `_clear_generated_state` keeps the materials and the shape but no longer
  touches the meshes, which are now authored and must survive a save — and additionally resets the
  two transforms to their depth-0 defaults, since a transform is derived state like any other.
- `realm/riser_surface.gdshader` — `drop` from the model matrix instead of `UV2.x`.
- `realm/board_material.gd` — `UV_SCALE`'s doc no longer describes a mesh that applies it.
- `CONTRIBUTING.md` — the baking section names `cobble.ptex` and `ground.ptex`; it gains the mesh
  bake and `bake-meshes.sh`.

Unchanged: `realm_board.gd` (it hands two materials to `configure`, which still takes two),
`lid_surface.gdshader` (the lid is still flat at its node's origin), `hex_coordinates.gd`,
`elevation.gd`, and the collision prism, which stays generated from `corner_offsets()` — a 12-point
convex hull is not something anyone would open and sculpt.

### The lid's thickness

A CSG solid cannot be zero-thickness, so the lid slab has a thickness `LID_THICKNESS`, and its rim
is the one piece of geometry the board does not have today. The first bake sets it as small as is
practical — on the order of 0.005 world units, against a `grout_width` of 0.04 and a hex one unit
across, so it is sub-pixel at the realm camera and goal 6 holds.

This is worth knowing rather than hiding: making that rim visible is a deliberate art choice
available for free afterwards, and a soil layer sitting over cut rock is plausibly something the
board wants. It is not part of this work.

The riser's top cap sits `LID_THICKNESS` below the lid's, so the two are never coplanar and there is
no z-fighting. Both meshes are closed solids, so each carries a bottom cap: the lid's is hidden under
the riser, and the riser's is the board's underside, which `adr/0001` says is in principle visible
and which the board does not have today.

Triangles per hex go from 18 to 40, and the board from 1,638 to 3,640 — against which 91 unique
vertex buffers become 2 shared ones.

## What the tests have to pin

Five things, in rough order of what would hurt most:

1. **The authored hex matches `CIRCUMRADIUS`.** The anti-goal. A test reads the baked lid's top
   corners and compares them against `HexCoordinates.corner_offsets()`, so changing the constant
   without re-baking fails loudly. This is the single most important test in the change.
2. **The bake matches its source.** The `.sha256` pattern from `test_ground_assets`, so a reshaped
   CSG scene with a stale mesh cannot pass.
3. **The authored depth-0 transform matches what the runtime computes.** `hex_space.tscn` now carries
   a position and a scale as authored defaults; if `BASE_Y` or `STEP_RATIO` moved, those would be
   stale on disk while the runtime corrected them on the first `set_depth`. Nothing else would notice.
4. **Nothing derived survives a save.** The existing test generalises: after
   `_clear_generated_state`, both materials and the shape are gone, both transforms are back at
   their depth-0 defaults — and, newly, **both meshes are still there**, because they are authored
   now and wiping them would be the opposite bug.
5. **The lip band still finds the top of a wall.** `drop` changed from a mesh channel to a model
   matrix; a test should put a hex at a non-zero depth and assert the riser node's origin is its own
   top face, since that is the assumption the shader now rests on.

Existing tests that must be rewritten rather than deleted: the two UV2 tests
(`test_uv2_carries_how_far_each_vertex_falls_below_the_top_face`,
`test_uv2_second_channel_carries_nothing`), the surface-order test
(`test_the_lid_is_surface_zero_and_the_walls_are_surface_one` becomes a test about two nodes), and
`test_the_lid_surface_holds_the_top_face_and_nothing_else`, which must now allow the lid's rim.
`test_every_face_is_wound_so_it_is_not_culled` keeps its assertions and changes only where it reads
the mesh from; it is worth keeping even though CSG makes the failure unreachable, because it is the
only guard if the bake pipeline is ever replaced.

## Left to the builder

- Whether `bake-meshes.sh` drives Godot with a runner scene or with `--script`. A `--script`
  `SceneTree` run hung during this investigation with the editor open on the project; a plain
  `--headless <scene>` run is the safer shape. Either way the runner must wait a few frames before
  baking, since CSG computes on notification, and must fail loudly rather than write a hash it has
  not earned — the defect fixed in `bake-materials.sh` at the end of #165.
- The exact `LID_THICKNESS`, within the sub-pixel requirement, and whether it is a constant in
  `hex_space.gd` or read from the baked mesh's AABB. Reading it is more honest and costs a line.
- How the hexagon polygon in the authoring scene is kept derived from `CIRCUMRADIUS`. A `@tool`
  script on the source scene could write it; a plain authored polygon plus test 1 is simpler and
  fails just as loudly. Prefer the simpler one unless the test proves awkward.
- Node names in `hex_space.tscn`. `Lid` and `Riser` match the vocabulary the shaders and
  `BoardMaterial` already use.

## Spec

Issue: #165 is the ground work this follows; this change needs its own issue.
Prior art in the repo: `scripts/bake-materials.sh` and `test/unit/realm/test_ground_assets.gd` are
the pattern for a committed bake with a hash, and should be read before building the mesh one.
