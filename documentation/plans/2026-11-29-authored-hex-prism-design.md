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

### The bake drops every exactly-horizontal face

A CSG solid is closed, so each baked tree arrives with a top cap and a bottom cap. Left in, they
break two things:

- `riser_surface.gdshader` opens with `normalize(vec2(local_normal.x, local_normal.z))`, which on a
  horizontal face is `normalize(vec2(0, 0))` — **NaN**, propagated into the UV, the tangent and the
  normal. The realm camera at `(4.4, 8, 7.5)` never sees the riser's caps, but "offscreen" is not a
  guarantee about rasterisation, and this is a latent divide-by-zero regardless.
- A lid authored as a slab contributes a vertical rim band wearing the lid material, and the lid
  shader's reach is constant at the inradius there, so the band lights up as a ring at the hex rim —
  the anti-goal above.

So **the bake keeps only the faces each mesh is for**: the lid keeps its upward-facing cap, and the
riser keeps every face whose normal is *not* exactly vertical. The threshold matters and is not
"horizontal": a bevel or a chamfer is sloped, and dropping it would defeat the reshape this change
exists for. Only an exactly-vertical normal is degenerate for the riser shader, so only it is
dropped. The filter runs in the bake, which is already a pipeline step that turns an authored source
into what ships — the same standing `bake-materials.sh` has.

Four problems fall away with it. The lid is flat again, so `lid_surface.gdshader` needs no change and
`test_the_lid_surface_holds_the_top_face_and_nothing_else` passes as written. There is no rim band.
There is no NaN. And `LID_THICKNESS` disappears from the design entirely — it existed only to give
the slab a rim, so both nodes now sit at the parent's origin with no offset between them, and
`MODEL_MATRIX[3].y` is exactly the hex's top face.

The cost, and it is the main thing to confirm: **a reshape cannot put an exactly-horizontal face on a
wall.** A terrace or a step would lose its tread. Bevels, tapers, chamfers and insets are all
*sloped*, so they survive the filter untouched — and on a sloped face the riser shader's frame is
well-defined, which is why no shader guard is needed. The filter is what keeps that true, so it is a
contract between the bake and the shader, not an optimisation.

Triangles per hex land at 16 — a 4-triangle lid fan and a 12-triangle wall ring — against today's 18.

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

**`Lid` is never written to at runtime.** Both nodes sit at the parent's origin with no offset — the
lid's fan and the riser's top ring are both at local y = 0, exactly as today's two surfaces are. They
are different geometry rather than overlapping faces, so there is nothing to z-fight.

The authored riser is **1.0 deep**, a nominal unit, so no committed file encodes `BASE_Y`: the scale
is always derived as `top_height - BASE_Y`. Picking 2.0 to make the depth-0 scale exactly 1 would put
the board's base thickness into a mesh, which is the same class of silent second source of truth the
anti-goals name for hex size.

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

**No hash sidecar.** `ground.ptex.sha256` exists because Material Maker is not in CI, so a hash is
the only thing that can notice a stale bake. Godot *is* in CI, and the probe proved CSG bakes
headlessly, so a test here can **re-bake the source and compare against the committed meshes**
directly. That is strictly stronger than a source hash: it catches a hand-edited `.res` and a bake
run against a different Godot build, not just a moved source.

**New, under `scripts/`:**

- `bake-meshes.sh` — sibling to `bake-materials.sh`. Runs Godot headless on the source, bakes both
  roots, saves both meshes, writes the hash. Re-baking is one command.

**Modified:**

- `realm/hex_space.tscn` — gains `Lid` and `Riser` `MeshInstance3D` children pointing at the two
  baked meshes, both at the parent's origin, both authored and final. Loses the single
  `MeshInstance3D`.
- `realm/hex_space.gd` — `_build_mesh` and `_add_vertex` deleted. `set_depth` sets `position.y`,
  sets `Riser.scale.y`, and rebuilds the collision prism. `_dress` and the surface-override loop
  deleted; each node takes a `material_override`. `_clear_generated_state` keeps clearing the two
  materials and the shape, no longer touches the meshes — authored now, and wiping them would be the
  opposite bug — and resets `position.y` and `Riser.scale.y`, the only derived transforms left.
- `realm/riser_surface.gdshader` — `drop` from the model matrix instead of `UV2.x`.
- `realm/board_material.gd` — `UV_SCALE`'s doc no longer describes a mesh that applies it.
- `CONTRIBUTING.md` — the baking section names `cobble.ptex` and `ground.ptex`; it gains the mesh
  bake and `bake-meshes.sh`.

Unchanged: `realm_board.gd` (it hands two materials to `configure`, which still takes two),
`lid_surface.gdshader` (the lid is still flat at its node's origin), `hex_coordinates.gd`,
`elevation.gd`, and the collision prism, which stays generated from `corner_offsets()` — a 12-point
convex hull is not something anyone would open and sculpt.

### What defines a hex's footprint

One rule settles three questions the builder check raised — the `CIRCUMRADIUS` invariant, whether
collision follows the art, and whether the two faces must share a footprint:

**`CIRCUMRADIUS` defines the hex. The lid must span it exactly; the riser may be equal or narrower,
never wider.** The collision prism and both shaders' bands stay derived from `CIRCUMRADIUS` and never
from the art.

- An inset wall is a legitimate reshape and reads as the lid overhanging cut rock. The reverse — a
  wall proud of the lid — is not, because the collision prism and the seam band would then both sit
  inside the art.
- The collision prism stays generated from `corner_offsets()` and deliberately does **not** follow
  the authored shape. That is exactly what makes an inset wall safe: picking follows the lid, which
  is the face a pointer actually hits on a board seen from above.

## What the tests have to pin

Five things, in rough order of what would hurt most:

1. **The lid spans `CIRCUMRADIUS`, and the riser does not exceed it.** The anti-goal, and the
   footprint rule above. Asserting *exact corner positions* would be the wrong test: every reshape
   the Intent names — a bevelled rim, a taper — moves the top face's corners inward while the
   silhouette still meets the rim, so the test would have to be weakened on the first reshape and
   the guard would go with it. Assert the XZ bounding boxes instead.
2. **The committed meshes are what the source bakes.** Re-bake `hex_prism_source.tscn` inside the
   test and compare vertex arrays against `hex_lid.res` and `hex_riser.res`.
3. **The bake dropped every exactly-horizontal normal from the riser and kept only the upward cap on
   the lid.** This is the contract that keeps the riser shader's frame well-defined. Nothing else
   would notice it breaking, and what it produces is NaN rather than a wrong colour.
4. **Nothing derived survives a save, and both meshes do.** After `_clear_generated_state`: the
   materials and the shape are gone, `position.y` and `Riser.scale.y` are back at their depth-0
   values — and both meshes are still present, because wiping them is now the opposite bug.
5. **The lip band still finds the top of a wall.** `drop` moved from a mesh channel to
   `MODEL_MATRIX[3].y`; assert at a non-zero depth that the riser node's origin is the hex's top face.

Existing tests to rewrite rather than delete: the two UV2 tests, the surface-order test (which
becomes a test about two nodes), and `test_realm_board`'s `_assert_grouted` and `_arrays_of`, which
reach `get_node("MeshInstance3D")`, surface overrides and `ARRAY_TEX_UV2`.

Two pass **unchanged**, which is the filter earning its place:
`test_the_lid_surface_holds_the_top_face_and_nothing_else` and
`test_the_top_face_is_level_so_the_riser_is_vertical`, because the bake leaves the lid flat and the
walls vertical. `test_every_face_is_wound_so_it_is_not_culled` keeps its assertions and changes only
where it reads the mesh from — worth keeping even though CSG makes the failure unreachable, since it
is the only guard if the bake pipeline is ever replaced.

`HexSpace.UV_SCALE` ends up on a class that no longer applies it, with `BoardMaterial.LID_UV_SCALE`
as its only consumer. Moving it is tidying, not part of this.

## Left to the builder

- Whether `bake-meshes.sh` drives Godot with a runner scene or with `--script`. A `--script`
  `SceneTree` run hung during this investigation with the editor open on the project; a plain
  `--headless <scene>` run is the safer shape. Either way it **must `await get_tree().process_frame`
  before baking** — CSG defers its mesh updates to the end of the frame, so baking too early returns
  empty data silently — and must fail loudly rather than write a mesh it has not earned, the defect
  fixed in `bake-materials.sh` at the end of #165.
- How the hexagon polygon in the authoring scene stays derived from `CIRCUMRADIUS`. A `@tool` script
  on the source scene could write it; a plain authored polygon plus test 1 is simpler and fails just
  as loudly. Prefer the simpler one unless the test proves awkward.
- Node names in `hex_space.tscn`. `Lid` and `Riser` match the vocabulary the shaders and
  `BoardMaterial` already use.
- Whether `CSGShape3D.bake_collision_shape()` is worth using. It returns a `ConcavePolygonShape3D`
  where the generated prism is convex and cheaper, and the footprint rule above says collision
  follows `CIRCUMRADIUS` rather than the art. Default: keep generating the convex prism.

## Spec

Issue: #165 is the ground work this follows; this change needs its own issue.
Prior art in the repo: `scripts/bake-materials.sh` and `test/unit/realm/test_ground_assets.gd` are
the pattern for a committed bake and the test that keeps it honest, and should be read before
building the mesh one — noting that this bake re-bakes in CI where that one can only hash.
`.claude/skills/godot-master/scripts/3d_world_building_safe_csg_baking.gd` is where the deferred-CSG
hazard is documented.
