# A cobbled, divinely-lit ground for the realm board (design)

## Intent

The realm is a floating rock. The README has said so from the beginning — "your realm is a
cluster of floating rocks against a shifting skybox of cosmic dust and plasma" — and
`adr/0015` grows it by rings and wings, so a wing is a rock too. What the board actually
renders today is a two-tone checker generated in code, which `BoardMaterial`'s own doc calls
"a deliberate placeholder for deferred art".

This replaces that placeholder with the thing the art direction has been describing: a pile
of cobble held together by divine power, floating in space. Every hex is a facet of one
rock, and the only reason the stones are not drifting apart is the light running through the
gaps between them.

Issue #163 put a dark grout band inside every hex's rim so neighbours stop reading as one
surface. That band stays, and changes job: a hex boundary is where the pile is held together
hardest, so the seam becomes the brightest light on the board rather than the darkest line.

## Goals

- The board's surface reads as individual stones, laid, with real relief under the realm's
  lights — not as a textured plane.
- Discrete, bounded tessera colour, per `adr/0001` and the reasoning in `adr/0004`: flat
  deliberate colours, never a gradient.
- Divine power visible in **every** gap between stones, and distinctly brighter along a hex
  boundary, so a player reads both "this is one rock" and "these are its hexes".
- No two hexes look alike — the stone pattern does not restart at a hex edge.
- The material is **art the user can open and change**: a Material Maker graph in the repo,
  not a look that only exists inside a shader someone has to be able to read GLSL to edit.
- The board's outer rim **on its top face** stops being a clean cut and starts looking like a
  rock that ends. The skirt below it stays a flat cut in this effort — see the non-goal.

## Non-goals

- **The bubble of influence.** A transparent shell around the realm is its own mesh with its
  own shader and its own transparency ordering problems. Separate effort.
- **Rocks trailing off the bottom, and with them any break in a riser.** Each hex is a prism
  whose walls stop at `BASE_Y` with **no bottom face at all** and no `cull_disabled`, so
  discarding a fragment of a rim wall does not reveal the stone's interior — it reveals the
  inside of the far wall, which is backfacing and culled, and the player sees the skybox
  straight through the board. Capping the prism to fix that is the same geometry work as
  hanging rubble beneath it, so the wall break travels with the trailing rocks into the next
  effort rather than arriving half-done here. The rim break in this effort is the **lid only**.
- **Per-domain or per-influence colour.** See "The divine colour is one constant" below.
- **Animation.** The light does not pulse, drift or shimmer yet. Nothing here forecloses it.
- **Furniture.** `FurnitureView` keeps `BoardMaterial.create()` and the plain surface shader.
  Its prisms are inset by `PRISM_INSET`, so hex-rim logic would band the middle of a face.
- **Quantized lighting.** See the ruling on `adr/0004` below.
- **A standing render harness.** The spike's `shot.gd` renders the real realm at its own
  camera, which is how #160 and #163 got the before/after images their PRs were judged on.
  Keeping it as project tooling is a good idea and a separate one.

## Anti-goals

Things that would make this a failure even if it technically worked:

- **A photograph of a wall.** If the stones read as photoreal granite rather than laid
  tesserae, the art direction is broken and the work is worse than the checker it replaced.
- **Neon piping.** The first spike pass laid a solid bright bar along every hex rim and the
  board looked like tube lighting. The light must read as *holding stones together*, which
  means it belongs in the gaps the stones leave, not drawn on top of them as an outline.
- **Losing the hex read.** The opposite failure, and just as real: with the gaps lit and the
  seam not raised above them, hex boundaries stop being distinguishable from stone gaps and
  the board stops reading as a grid you place furniture on. #163 exists to prevent that.
- **A per-hex repeat.** If every hex carries an identical stone pattern, 37 of them in one
  view reads as wallpaper. This is why the texture is sampled from world position.
- **Ground you can click but cannot see.** See the ruling on the rim break.

## Constraints

- Godot 4.7.2-stable, Forward+. GDScript, GUT, gdlint at 100 columns.
- **No project-wide 3D texture filter exists** (`notes/godot-rendering-for-pixel-mosaic-3d.md`
  §2). Filtering is per material, carried here by hints on the sampler uniforms. The project
  pins that hint in one place, `common/surface_sampler.gdshaderinc`, and
  `test/unit/common/test_surface_shader.gd` fails if a consumer declares its own.
- **Pixel-art textures import lossless with mipmaps** (same note, §6). VRAM compression is
  block-based and destroys hard tessera edges. `.import` sidecars are committed
  (`CLAUDE.md → Common Gotchas`).
- One `ShaderMaterial` serves every space on the board (`RealmBoard._material`), so nothing
  that varies per hex can be a uniform. It has to ride in mesh data. UV2.x already carries
  each vertex's drop below its own top face, for exactly this reason.
- Hex size comes from `HexCoordinates.CIRCUMRADIUS`, which its own doc calls the single
  source of truth. No shader may hold a second copy of it.
- Triangle winding is load-bearing and has broken twice (#150, #161): Godot culls clockwise,
  so a front face's right-hand normal points away from the viewing side.
- `HexSpace.set_depth` builds a **full-hex** `ConvexPolygonShape3D` on `realm_space`, which
  `HexCursor` raycasts and `PlacementRules` places furniture against. Nothing here may make
  drawn ground and pickable ground disagree.
- Material Maker 1.7 is installed at `~/Workspace/material_maker_1_7_linux`. Its command-line
  export needs three workarounds, already written and working — see "The pipeline".

## Approaches

**A — bake in Material Maker, compose in the shader. Chosen.** A committed `.ptex` holds the
graph; the export gives albedo, normal, ORM and emission; those downsample to tessera scale
and get committed; `hex_surface.gdshader` samples them and keeps the jobs a texture cannot do
— the hex seam, and the graded break at the board's rim. Costs the first real assets in the
repo and a re-export for every tweak. Buys Material Maker's whole node library and, the
deciding point, a graph the user can open and change without going through an agent.

**B — Material Maker as a design tool only, procedural shader by hand.** Find the look in the
tool, then reproduce it as Voronoi and quantization written into GLSL. No assets, every knob
live in the inspector, crisp at any zoom. Rejected: the look is capped at what fits in
hand-written shader code, Voronoi runs per-pixel across the whole board where A samples four
textures, and it leaves the user nothing to edit.

**Ruled out — load the `.tres` Material Maker writes.** There is nowhere in an
`ORMMaterial3D` to put the hex seam or the rim break, it bypasses the filter hint the project
pins in `surface_sampler.gdshaderinc`, and Material Maker 1.7 writes Godot 3 syntax
(`ExtResource( 1 )`) under a `format=3` header, so it does not load in 4.7 at all.

## What the spike settled

A throwaway spike baked the material and rendered the real board at the scene's own camera.
It answered the one question prose could not — whether a Material Maker cobble can read as
laid tesserae rather than as a photograph — and found five things that would otherwise have
gone into this document wrong.

**World-`xz` UVs smear down a riser.** `HexSpace._add_vertex` sets
`uv = Vector2(world.x, world.z) * UV_SCALE`. On a vertical wall the top and bottom vertices
share their `xz`, so the UV is constant down the whole face and one row of the texture
streaks from lip to base. A flat checker hid this; a cobble does not. The fix is in the
shader, not the mesh: a wall builds its UV from how far along the wall the fragment sits and
how high it is.

**There are no usable mesh tangents.** `NORMAL_MAP` needs a tangent basis, and
`SurfaceTool.generate_tangents()` derives one from UVs — which on the walls are degenerate,
as above. The basis is rebuilt in the fragment shader from the face instead, and taken to
view space, which is where `NORMAL` lives in `fragment()`. Without this there is no relief,
and relief is most of what makes the surface read as a *pile*.

**`quantize` works per channel.** Quantizing the finished albedo snaps R, G and B
independently and invents hues that were never in the palette: it turned a near-neutral
`(0.46, 0.44, 0.55)` into `(0.40, 0.40, 0.60)` and produced a magenta `(0.40, 0.20, 0.40)`
from nothing. Quantizing the per-cell scalar *before* the palette lookup makes the palette's
own colours the only ones that can reach the texture. Measured after the fix: the six stone
colours plus mortar account for 88% of texels, the rest being edge antialiasing.

**A single random channel, not a greyscale average.** Averaging three random channels is a
bell curve, which starved the darkest and lightest tesserae to 1.2% and ~0% of the texture.
One channel is uniform; all six now land between 6% and 19%.

**`realm.tscn` has no glow, so `EMISSION` never blooms.** Light that does not bloom is flat
additive colour, and the whole premise here is light. Enabling glow on the realm's
`WorldEnvironment` is therefore in scope, and it is a scene-level change that affects
everything else in the realm — the first thing in this project to need it.

Also observed, and only relevant if parallax is ever wanted: Material Maker exports the
heightmap in Godot's depth convention, inverted relative to the graph's own height field
(mortar 0.95, stone 0.38).

## The material

`assets/realm/cobble.ptex`, exported with the Godot 4 ORM target. The graph hangs off one
field: the voronoi node's **Borders** output (port 1), which is near 0 in the mortar and
rises toward the middle of each stone. Call that `B`, and the mortar width `w = 0.075`.

| From | Through | To |
|---|---|---|
| `voronoi:1` | colorize `0→0, w→0.30, w+0.30→1` | `normal_map` → Material:4; also Material:6 |
| `voronoi:1` | colorize `0.55w→0, w→1` (stone mask) | `blend` port 2 (amount) |
| `voronoi:1` | colorize `0→DIVINE, 1.05w→black` | Material:3 |
| `voronoi:1` | colorize `0→0.95, w→0.75, 1→0.55` | Material:2 |
| `voronoi:2` | `decompose`:0 → `quantize` steps 6 → palette colorize | `blend` port 0 (s1) |
| mortar `uniform` | — | `blend` port 1 (s2) |
| `blend` Normal, amount 1 | — | Material:0 |
| `uniform` black | — | Material:1 |

`blend_normal` is `opacity*s1 + (1-opacity)*s2`, so s1 is the stone and s2 the mortar.
Material ports are 0 albedo, 1 metallic, 2 roughness, 3 emission, 4 normal, 5 ao, 6 depth.
`voronoi` is scale 6×6, randomness 1, intensity 1. `normal_map` is amount 0.5, size 11.
The material node's `emission_energy` is 1.6 and its `size` is 11, which is 2048².

**The palette.** These six are the only stone colours that can reach the texture, and the
mortar is the seventh colour:

```
(0.26, 0.25, 0.34)   (0.34, 0.32, 0.42)   (0.32, 0.36, 0.48)
(0.44, 0.42, 0.52)   (0.46, 0.40, 0.42)   (0.58, 0.56, 0.64)
mortar (0.055, 0.045, 0.105)      divine (0.35, 0.85, 1.00)
```

**The palette gradient must not interpolate.** `quantize` emits `floor(x*steps)/steps`, so for
six steps the input can only be `k/6`. Each colour is pinned across its whole band by a pair
of stops — colour `k` at `k/6` and again at `(k+1)/6 - 1e-4` — putting the interpolated
stretch where no input value can land. That makes it correct whatever the gradient's
interpolation mode turns out to mean.

**Stone scale:** six stones across a hex at `UV_SCALE = 0.5`. Chosen from renders against a
ten-across alternative, which read as gravel rather than cobble.

## The shader

`realm/hex_surface.gdshader` keeps its seam maths from #163 unchanged — `reach` against the
three slab axes for the lid, the corner-and-lip test for a riser, the normal gate between
them — and gains:

- Four samplers. Albedo and emission `filter_nearest_mipmap` so tesserae stay hard; normal
  and ORM `filter_linear_mipmap`, since interpolating a normal is correct and interpolating a
  tessera is not. The filter hint stays single-sourced through
  `common/surface_sampler.gdshaderinc`, which will need to grow to cover four samplers rather
  than one; `test_surface_shader.gd` already fails if a consumer declares its own.
- `uv_scale`, fed from `HexSpace.UV_SCALE` so the mesh and the shader cannot disagree.
- Wall UV projection, as above. The lid keeps world `xz`.
- A tangent basis per face, and `NORMAL` written in view space.
- `EMISSION = web * divine_energy * (1 + seam * seam_energy) + seam_color * seam * seam_floor`.
  The seam is the same web burning harder, not a second light. The floor term keeps a
  boundary visible where it happens to cross the middle of a stone and the web is dark there.
- `ALBEDO` darkened under the seam, so the light in the gap is what the eye catches. The
  darkening factor (0.22 in the spike) and the normal map's `relief` strength (1.0) are
  `BoardMaterial` constants with uniforms like every other number here, not literals in the
  shader — #163's rule was that a shader default is neither single-sourced nor testable, and
  these are no different.

**The chosen balance**, from renders of three settings at the realm's own camera:
`divine_energy = 1.0`, `seam_energy = 2.2`, `seam_floor = 0.055`, with glow enabled at
intensity 0.55, bloom 0.1, HDR threshold 0.85. Every gap glows; a hex boundary glows
distinctly brighter. Pulling the seam further up gives tube lighting; pulling it down loses
the hex read. All five numbers are `BoardMaterial` constants or scene properties, so this is
dialled without touching shader code.

## The graded rim

The one piece the spike did not build. Interior hex boundaries hold together — stones part
just enough to show the seam. The board's **outer perimeter** breaks: stones go loose and
ragged into space rather than ending on a clean cut.

The shader cannot know which of a hex's six edges face nothing, so the mesh must say. UV2.x
is taken; **UV2.y is free**, and the lid's triangle fan is already one triangle per edge —
`_build_mesh` emits `(top, corners[i], corners[next])` for edge `i` — so writing an edge's
exposure onto its two corner vertices and 0 onto the centre makes the interpolated varying
its own falloff, with no extra channel and no extra vertices.

The break itself should `discard` against the height field rather than fade alpha: thresholding
on stone height drops whole stones out and leaves a stone-shaped ragged silhouette, where a
fade would dissolve the surface uniformly and read as fog.

An edge is exposed when the hex across it is not in `RealmBoard._spaces` — plain adjacency,
with nothing about rings or wings entering it. `RealmBoard` owns the answer and must refresh
a space's exposure when the extent changes, which is `set_hexes`, not only `build`.

**How deep the break eats: `RIM_BREAK_WIDTH = 0.26`, not `GROUT_WIDTH`.** An earlier draft of
this document clamped the break to the grout band and was wrong by about 8×: the band is 0.04
world units and a stone is `2.0 / 6 = 0.333`, so no whole stone fits inside it. Clamping there
would have produced a straight cut with 0.04-deep notches — and #163 measured that band at
1–4 px at the realm's own camera, so the entire ragged silhouette would have landed inside a
few pixels. "Drop whole stones" and "clamp to the grout band" cannot both hold.

The number that does work is **not invented**: `FurnitureView.PRISM_INSET` is 0.7, so a
furniture prism reaches 0.606 of the way out at an edge midpoint against the hex's inradius of
0.866. That leaves **0.26** of every hex's lid with no furniture geometry on it, ever. A break
bounded by 0.26 is a little under one stone deep, which is exactly the depth at which stones
straddling the boundary get dropped whole and the edge reads as ragged stone rather than as a
cut — and it cannot remove lid area a placed piece stands on, which is what the anti-goal
"ground you can click but cannot see" is protecting.

That derivation is a relationship between two constants in different systems, so it is pinned
by a test rather than by a comment: `BoardMaterial.RIM_BREAK_WIDTH` fails its test if
`PRISM_INSET` moves and nobody notices. `BoardMaterial` does not reference `FurnitureView`
directly — the board does not depend on what stands on it (`adr/0018`).

The same bound answers `adr/0015`'s wing tips. A wing may attach by as little as one edge, so
a wing hex can be exposed on five of six; bounded at 0.26, even that hex keeps its whole
placeable lid. Collision does not change, in any case.

**Corners are sharp, not blended.** `SurfaceTool` emits unindexed vertices, so the corner
between an exposed edge and an interior one carries 1 in one triangle and 0 in the next. That
discontinuity is kept: a rock that ends should end on a definite line, and softening it would
need the two fan triangles to share a vertex they deliberately do not.

## The pipeline

Material Maker 1.7's command-line export has three defects, each already worked around in a
script that lives outside version control and should be vendored into `scripts/`:

- it crashes on a null rendering device without an autoload installed via `override.cfg`
  (upstream #1506);
- it never exits after a successful export, so the script watches its output for the
  completion marker and stops it (upstream #1373);
- despite documenting wildcards, it exports only the first input, so it is invoked per file.

It also parses `--size` and ignores it: output is always 2048², and `Done` alone is not proof
of success, since it also prints after a target it could not resolve.

So: export at 2048², downsample to **256²** with a box filter, commit the four PNGs under
`assets/realm/` with lossless compression and mipmaps on. 256 was chosen because one texture
tile spans two world units at `UV_SCALE = 0.5`, which is about one hex.

The script finds Material Maker through a new `.env` key beside `GODOT`, documented in
`.env.example` and `CONTRIBUTING.md`. It **verifies** the two workaround files and tells the
maintainer how to add them; it does not install them. Writing an autoload into third-party
software the repo does not own is not something `scripts/` should start doing, and that
autoload would then be live in the maintainer's ordinary GUI sessions too. The downsample
needs an image tool the repo does not yet have; Pillow or ImageMagick, named in
`CONTRIBUTING.md` as a maintainer dependency.

The `.tres` the export writes is discarded.

**Nothing otherwise keeps the bakes in step with the graph.** Approach A exists so the user
can edit `cobble.ptex` in Material Maker — and if they do, the game looks identical until
someone remembers to re-bake, with the repo carrying textures that no longer match their
declared source and nothing saying so. So the `.ptex`'s hash is committed beside it and a test
compares them. It fails exactly when the graph has moved and the textures have not, which is
the only moment anyone needs telling.

A `.ptex` is also a new kind of file for `assets/`, which `CLAUDE.md`'s structural table
describes as imported assets with `.import` sidecars — this is an authoring source Godot never
imports. That table gains a line in the same change saying art sources live beside their bakes.

## My calls

Decisions I made rather than asking, each reversible, each with what it costs if wrong:

- **The divine colour is one constant, not per-hex.** The README is explicit that an avatar
  sets the skybox "and nothing else", and `adr/0004` forbids computing a fused influence look
  — so domain colour in the stones would have to come from an authored effect table that does
  not exist yet. This material is the base those authored effects will later sit on. *Cost:
  the board does not yet show influence; it was never going to in this effort.*
- **The `.ptex` is the committed source of truth, hand-editable.** The spike generated it from
  a Python script; that script does not ship. Two sources would mean the user's edits in
  Material Maker get overwritten by the next generator run, which defeats the point of
  choosing approach A. *Cost: re-deriving the graph from scratch means re-typing numbers,
  which is why they are all written down above.*
- **The texture tile stays at two world units.** Halving `UV_SCALE` only doubles stone size
  into boulders; decoupling tile period from stone size needs a twelve-stone bake at 512².
  Neither was visibly repeating in renders, so it is not worth 4× the texture memory. *Cost:
  repetition shows once the board grows past radius 3 — fixed by a re-bake, no code change.*
- **`grout_color` becomes `seam_color`.** #164 is merged, so no in-flight PR is disturbed.
  #163's seam *maths* is untouched; its colour *treatment* changes, and
  `BoardMaterial.GROUT_COLOR` becomes `SEAM_COLOR` along with its test. *Cost: a reviewer of
  #164 sees a constant they just approved renamed a day later.*
- **The pipeline is a maintainer convenience, not CI.** Baking in CI would mean installing
  Material Maker there, for assets that are committed anyway. *Cost: a contributor without
  Material Maker cannot regenerate the textures, only use them.*
- **`ROUGHNESS` only from the ORM map**; its AO and metallic channels go unused. *Cost: a
  little contact shading between stones that the normal map mostly supplies anyway.*
- **`adr/0004` does not forbid lit relief.** Its text is about authored fusion colour versus
  arithmetic blending, not about shading, so flat albedo under real lights is within it. This
  is not secretly a quantized-lighting project, which would need a `light()` function and a
  much larger shader. *Cost: if the mosaic read suffers under lighting, that is a separate
  and much bigger effort.*
- **The glowing placement ghost is accepted.** Glow at threshold 0.85 will bloom
  `FurnitureView.ALLOWED_TINT` (0.4, 1.0, 0.5) and `REFUSED_TINT` (1.0, 0.35, 0.35), and
  `RefusalDisplay.MARK_COLOR` with them. All three are placeholder art this effort fences off,
  and a glowing ghost is not obviously wrong in a realm lit by divine power. The three glow
  numbers get pinned in `test_realm_lighting.gd`, which already pins the two lights and the
  ambient energy. *Cost if wrong: retuning three colour constants, no structural change.*
- **The `.ptex` is opened and re-saved in the Material Maker GUI before anything is built on
  it.** The graph is hand-written JSON that has only ever been fed to the CLI exporter, and
  the entire case for approach A is that the user can open it. Its structure matches
  Material Maker's own GUI-authored examples exactly — same top-level keys, same per-node
  keys, same connection keys — but a structural match is not a load, so the plan's first step
  is to open it, save it, commit what the GUI writes, and bake from that. *Cost if skipped: the
  user's first save produces a thousand-line diff, or the file does not open at all.*
- **UV2.y carries exposure**, rather than a vertex colour or a third UV channel.
- **Branch from `main`**, which now contains #164.
- **Furniture is untouched**, and the spike is deleted once its graph and bakes graduate.

## What's left to the builder

- The exposure plumbing end to end: `RealmBoard` deciding which edges face nothing,
  `HexSpace` carrying it into UV2.y, the shader breaking against it — including the
  `set_hexes` path, not just `build`.
- Confirming 256² against a render, and the `discard` path's interaction with the depth
  prepass.
- Growing `surface_sampler.gdshaderinc` from one sampler to four without weakening the test
  that stops a consumer declaring its own filter hint.
- Where the Godot 4 ORM target is named: recorded inside the `.ptex`'s export settings, or
  passed on the `mm-export.sh` command line. Either works; pick one and write it down.
- Tests. At minimum: every uniform the material sets exists and is sourced from
  `HexCoordinates.CIRCUMRADIUS` or a `BoardMaterial` constant; `RIM_BREAK_WIDTH` still equals
  the furniture-free margin `PRISM_INSET` leaves; the bake matches the committed `.ptex` hash;
  the mesh invariants the shader leans on (the normal gate, UV2.x's drop, UV2.y's exposure);
  that an interior edge and an exposed edge produce different exposure, and that a hex exposed
  on five edges still keeps its placeable lid; that the winding invariant of #150/#161
  survives a mesh that now writes a second UV2 component.
