# The bare hex's top face: sandy loam with rock outcroppings (design)

**Issue:** https://github.com/snackpackgames/cosmicparade/issues/165 — this finishes
that issue rather than opening a new one. #165 is unmerged, its lid carries the defect
described below, and a lid nobody has seen is not worth shipping and then correcting.
The work continues on `feature/165-cobbled-divinely-lit-ground` and goes out in one
pull request, so what merges is one coherent surface.

## Intent

A bare hex — one with no influence on it at all — should read as ground that nothing
has done anything to yet: **sandy loam, with rock outcroppings pushing up through it,
and moss on the high points of the rock**. Loose stone gathers around the outcrops
where it has been shed from them.

Today a bare hex's top face wears the same cobble as its sides: a tight pavement of
laid stones with divine light in every gap, from
`2026-11-29-cobbled-ground-design.md` (#165). That design is right about what a hex's
*cut sides* are — rock split open, held together by power — and wrong about its top.
The top is the face the weather gets at. It should be soil and outcrop, not pavement.

This also fixes a defect in the shipped-but-unmerged #165 work. The hex boundary is
not readable on a lid: the emission web is a mesh of light in every gap between
stones, and the boundary is that web burning harder — but the web's gaps are already
at the brightness ceiling, so the boundary clips to the same pixels as the stones
beside it and disappears. Measured, not guessed: the brightest gap in
`cobble_emission.png` is `(84, 206, 243)`, linear blue ≈ 0.91, and `seam_energy`
multiplies it to the same clipped white.

Taking the web off the lid removes what the boundary was competing with, and leaves
the hex read to the boundary alone.

## The distinction this rests on

Moss is not grass. Grassland is tall blades moving in wind, which is terrain grown out
of influence and belongs to the biome system (`adr/0008`). Moss on rock is what bare
rock does when nothing is done to it. So this design puts moss on the base ground
without taking anything from the biome system, and the two do not collide.

## Goals

1. A bare hex's top face reads as sandy loam with rock pushing through it, at the
   realm's own camera, without zooming in.
2. The hex boundary is unmistakable on a flat board where every neighbour sits at the
   same height.
3. The board still reads as one continuous ground, not as a grid of stamped tiles.
4. The lid's look can be replaced later without touching the risers — this is the
   seam a biome will grow along.
5. The riser keeps exactly what #165 gave it: the cobble, the web of divine light, the
   corner and lip bands. Nothing about a wall changes.
6. The art stays openable. A person who wants the loam warmer opens a graph in a GUI
   and re-bakes; they do not read GLSL.

## Non-goals

- **Per-hex variation.** Every bare hex wears the same material. Variety comes from
  the texture running across the board, not from per-hex data.
- **Moss that tracks the light.** Considered and dropped (see Approaches).
- **Biome ground.** Grassland, and everything else influence grows, is `adr/0008`'s
  and is not touched here.
- **Displacing the lid geometry.** Outcrops are relief in a normal map, not real
  height. A hex's top face stays flat; furniture stands on a plane.
- **Changing what a riser looks like**, or the elevation or collision rules.
- **A crumbling outer edge.** #165 built one; this removes it (see Approaches). The
  board ends on a clean hexagonal cut.

## Anti-goals — this has failed if

- **The hex read is lost again.** The whole reason for this change is a boundary you
  cannot see. A lid that is prettier and still ungridded is worse than what we have.
- **The boundary reads as neon piping** — a solid, even bar of light tracing each hex.
  That was #165's anti-goal and is easier to hit now that the lid's only light is the
  boundary itself.
- **The ground reads as a desert.** At this proportion the loam is most of what anyone
  looks at. Flat sand with a few rocks on it is a failure even if every rock is good.
- **The tiling is visible.** Large features at the cobble's tile size stamp once per
  hex and the eye catches the repeat immediately.

## Constraints

- Godot 4.7.2-stable, Forward+, GDScript. `gdlint`, `max-line-length: 100`.
- `HexCoordinates.CIRCUMRADIUS` is the single source of truth for hex size; nothing
  holds a second copy of it.
- Every shader uniform is set from GDScript constants, never defaulted in the shader:
  Godot cannot read a shader default back without a rendering server, so a defaulted
  uniform is neither single-sourced nor testable.
- A texture filter hint is declared in exactly one place — an include — because a hint
  written twice is a hint that will eventually disagree with itself.
  `test/unit/common/test_surface_shader.gd` enforces this.
- `.import` and `.uid` sidecars are committed.
- The board does not depend on what stands on it (`adr/0018`).
- Tesserae are flat authored colours; interpolating two invents a third that was never
  in the palette (`adr/0001`). Albedo stays nearest-filtered; normals and ORM are
  quantities and interpolate.
- Material Maker 1.7 at `$MATERIAL_MAKER` is a release export template: no `--script`,
  exports at 2048² regardless of `--size`, and needs the `override.cfg` workaround
  `scripts/bake-materials.sh` already verifies.

## Approaches

Three decisions, each settled in conversation.

### How the lid and riser coexist

- **One material, one mesh, switching per face.** The shader already computes a `top`
  flag; it samples whichever map set that flag selects. No mesh change. Cheapest.
- **Two materials on two mesh surfaces** — the lid fan and the walls committed
  separately, each carrying its own material and its own shader. *(chosen)*

Both keep the two looks completely distinct; that was never what separated them. Two
surfaces costs more — it moves the vertex indices several tests pin, it makes two draw
calls per hex instead of one, and `configure()` has to take two materials. It buys a
real seam: each shader carries only its own job, and when a biome replaces what grows
on a hex it replaces the lid surface's material and leaves the rock walls alone. Goal
4 is why this won.

### Where the lid's maps come from

- **A Material Maker graph**, `assets/realm/ground.ptex`, baked by
  `scripts/bake-materials.sh` exactly as `cobble.ptex` is. *(chosen)*
- Generated in code at load, or committed from a Python generator. Both give up the
  thing baking was for: art that can be opened and changed without reading code.

### How moss decides where it grows

- **Toward the sun.** A texture cannot know where the light is, so this had to be
  decided while shading: a mix driven by the shaped normal against the sun direction,
  masked to the rock. It needed a `sun_direction` uniform and a path from `Realm`'s
  Sun node into the board material.
- **On the high points of the rock.** *(chosen)* Where moss grows is then a fact about
  the rock and nothing else, so it is painted into the albedo in the graph.

Prototyped both (below). The crest version reads better — moss caps each outcrop
instead of speckling its sunward side, and the green registers at playing distance —
and it deletes the whole sun-direction mechanism: no uniform, no plumbing, no
coupling between the board and the scene's lighting.

### Whether the board's outer edge crumbles

#165 eats the lid away along any edge with no neighbour, so the board ends in loose
stones rather than on a clean hexagonal cut (its goal 6). Rendering the new ground
showed what that actually produces: the break takes the **lid only**, the wall beneath
keeps its full height and its lit top band, and a hex is a hollow prism whose walls are
drawn from outside only — so a break is a hole you see the sky through, with a glowing
lip hanging in front of it. A code reviewer had already flagged the same thing on this
branch.

- **Let the walls be seen from inside**, so a break shows the rock's inner face instead
  of sky. Prototyped; it works, and the ragged edge survives. Costs every wall being
  drawn from both sides.
- **Drop the rim break.** *(chosen)* The board's outer edge is a clean hexagonal cut
  again.

This abandons #165's goal 6 deliberately, and it takes a surprising amount with it (see
What this removes). The edge is the least-seen part of the board from the realm's
camera, and the machinery existed only to make it ragged.

## What the spike settled

A throwaway spike generated the maps in Python and rendered the real board at the
realm's own camera, with the realm's own lights and environment. It answered five
things:

1. **Proportion: soil with a few outcrops.** Three were rendered — 72%, 47% and 22%
   rock. The stonier ones read as busy and cost the hex read. **About a fifth of the
   surface is rock.**
2. **Taking the web off the lid works.** The boundary became readable immediately.
3. **But a bare seam floor is neon piping.** With no web under it, a uniform floor
   draws a solid bar. What fixed it: the light comes up *between* the chunks, so where
   a boundary crosses bare rock it is occluded and the hex line is broken and organic.
4. **The tile has to be bigger.** The cobble tiles every two world units, which is
   1.15 hexes, so chunks this large stamped once per hex. **The lid tiles over four
   world units** at the cobble's texel density, and the repeat stops.
5. **The loam needed its own pass.** At a fifth rock, bare loam between the outcrops
   reads as a beach. Loose stone gathered near the outcrops, and soil tone drifting
   over two scales, is what made it ground.

## Acceptance

The spike's approved output is promoted out of its untracked directory into
`test/prototypes/165-bare-hex-ground/`, which is what that directory is for — "evidence
behind a design decision", not authoritative and never shipped. It holds the three
`loamy_*` maps that were approved and the harness that renders the real board at the
realm's own camera, lights and environment.

That reference is the bar. Material Maker's own nodes will not reproduce those maps
exactly and are not meant to; **every number in My calls below is a target to match by
eye against that render, not a value to reproduce**. Expect a bake → render → adjust →
re-bake loop, and note that re-baking includes a manual save in the Material Maker GUI
— that loop is most of the schedule risk in this work.

Goals 1 to 3 and all five anti-goals are judged from that render. Nothing automated can
decide whether a ground reads as a desert.

## The material

One tile is **512 × 512 over four world units** — the cobble's texel density
(128 px/world unit), twice its span.

**Albedo.** Flat colour per tessera throughout, nearest-filtered.

- *Loam*, about four fifths of the surface: fine tesserae, roughly 0.03 world units.
  Two palettes, dry and damp, chosen by a slow field over two scales so the soil
  drifts rather than blotching.
- *Rock outcroppings*, about a fifth: chunks roughly 0.33 world units across, each a
  few large tesserae from the cobble's cold blue-grey palette, so lid rock and riser
  rock are the same stone.
- *Scree*: single tesserae of rock colour sitting in the loam, thickest near an
  outcropping and thinning away from it. It reads as shed from the rock rather than
  sprinkled over the hex.
- *Moss*: a muted green on the high points of the chunks. Painted here, not shaded.
  It never appears on loam or on scree, because neither has height to be high on.
  **Flat, per tessera, with a hard edge** — not the soft gradient the spike's shader
  produced. A blend between two authored colours invents a third (`adr/0001`), and the
  spike blended because it was deciding moss at shading time; painting it does not have
  to. About fifteen colours total — two four-tone loam ramps, the six stone colours and
  moss — is the palette budget for this material.

**Normal.** From the chunks' own height: a bevel and a dome together, so a chunk reads
as rock pushing up through the loam rather than a plate lying on it; each chunk leaning
its own way; a small facet step per tessera so a chunk is a few planes rather than one.
Written in Godot's convention, which `test/unit/realm/test_surface_basis.gd` measures
rather than assumes.

**ORM.** `r` occlusion — the contact shadow where loam meets a chunk. `g` roughness,
baked rather than set from GDScript, ordered moss (≈0.95) above loam (≈0.93) above rock
(≈0.62); this is how the cobble already works, where the lid reads `cobble_orm.g`
straight. `b` **the rock mask**: 1 on an outcropping or a piece of scree, 0 on loam.
Nothing is metal, so the metal channel carries the mask.

The spike baked a fourth quantity, a "crest" saying how far proud of the loam a
fragment stood, and used it to place moss at shading time. Painting moss into the
albedo retires it: **nothing downstream wants crest**, and the channel goes back to
being roughness.

**The mask is soft.** It rides in the ORM map, whose filter is single-sourced as
`filter_linear_mipmap` in `common/surface_maps.gdshaderinc`, so it interpolates at
chunk boundaries and averages away with distance. The one thing that hangs off it
softens accordingly: a distant hex line breaks less than a near one. **Accepted**,
because that is exactly what the approved
render shows and it read well at the realm's camera. A hard mask would need its own
nearest-filtered sampler declared in the one include that owns filter hints, plus a
change to `test_surface_shader.gd`'s consumer table; that is a structural change, worth
making only if the soft edge disappoints in the real bake.

**No emission map.** The lid has no web. Its only light is its own boundary.

## The two shaders

`realm/hex_surface.gdshader` becomes two, and each gets smaller than the one it came
from, because neither carries the `top` branch any more.

### `realm/riser_surface.gdshader`

What the current shader does on a wall, with nothing else in it: the cobble's four
maps, the UV projected along the wall, the basis rebuilt per face, the corner and lip
bands, the emission web burning harder at a boundary. Unchanged behaviour, unchanged
numbers.

### `realm/lid_surface.gdshader`

- Samples the three ground maps at the lid's own UV scale (half the riser's, since the
  tile spans twice as far).
- The hex-boundary band, from `reach` against the inradius, as now.
- **The seam's light, broken by the rock.** `seam_color * seam * lid_seam_floor *
  (1 - seam_rock_occlusion * rock_mask)`. This is the only emission on a lid.
- **Occlusion multiplied into albedo**, which is what makes the contact shadow at a
  chunk's base read. The riser deliberately does not do this and still ignores its
  AO channel; the two faces differ here on purpose.
- `seam_darkening` still takes the surface down under the boundary band, so the light
  in the gap is what the eye catches rather than the loam beside it.
- `RELIEF = 1.0` is shared with the riser. The lid's normal map comes from a different
  graph at half the UV scale, so this is a shared name rather than a shared
  measurement, and it is a target to check in the render like any other number.
- No emission sampler, no `drop`, no `exposure`, no `discard`, no wall branch. The
  rock mask is read for one thing only: breaking the seam.

**The lid's boundary does not bloom, and that is intended.** `seam_color` at
`LID_SEAM_FLOOR` lands near 0.3 linear, well under the `glow_hdr_threshold = 0.85` that
`test_realm_lighting.gd` pins as "a decision and not a tweak", so the hex line is flat
additive tint while the risers' web still blooms hard. That is the reading of the
approved render and it is the right division: bloom belongs where the power is actually
exposed, which is a cut face. A crisp, unbloomed line reads as a seam in the rock.
Nothing here touches the pinned glow numbers.

Both need the same hex geometry, seam colour and UV scale. Those uniforms go in one
include, `realm/hex_seam.gdshaderinc`, for the reason `common/surface_maps.gdshaderinc`
exists: a uniform declared twice is one that will eventually disagree with itself.

## The mesh and the materials

`HexSpace._build_mesh` commits **two surfaces** into one `ArrayMesh`: surface 0 the
lid's six-triangle fan, surface 1 the twelve wall triangles. Winding, normals and UVs
are exactly what they are now; only the split is new.

Because a `material_override` covers a whole mesh, the two materials are set with
`set_surface_override_material(0, lid)` and `(1, riser)`. `configure()` takes both, and
`_clear_generated_state` / `_restore_generated_state` drop and restore both.

`BoardMaterial.create_ground()` becomes `create_lid()` and `create_riser()`.
`RealmBoard` holds both and passes both.

UV2 now carries one number, `drop`, and only the riser reads it. The lid needs no UV2
at all — **my call**: `_add_vertex` keeps writing it for both surfaces rather than
growing a second vertex function for two unread floats.

The lid's fan stays six triangles from the centre. It was one-triangle-per-edge so an
edge's exposure could ride on its own two corners; with exposure gone that reason goes,
but a flat hex wants the fan anyway.

This moves vertex indices. A lid vertex is now at `3i`, `3i+1`, `3i+2` for edge `i`,
not `9i`, `9i+1`, `9i+2`. That renumbering is expected, not a surprise — though with
the exposure tests deleted, far less now depends on it.

## What this removes

Dropping the rim break deletes a pipeline that exists only to feed it. All of it goes:

- `BoardMaterial.RIM_BREAK_WIDTH` and `FURNITURE_FREE_MARGIN`, and the `rim_break_width`
  uniform. **This is the only place the board held a number belonging to what stands on
  it**; `adr/0018`'s one awkward exception disappears with it, along with
  `test_the_rim_break_never_eats_ground_a_piece_can_stand_on`.
- `HexSpace._exposure` and `HexSpace.set_exposure`, and the `exposure` argument to
  `_add_vertex`.
- `RealmBoard._refresh_exposure` and both of its call sites, including the comment
  about edge `i` facing `DIRECTIONS[(6 - i) % 6]` — a mapping nothing else needs.
- UV2's second channel.
- The exposure tests in `test_realm_board.gd` and `test_hex_space.gd`, including
  `test_a_neighbour_off_the_mapping_s_fixed_points_pins_which_edge_faces_it`.

This is a revert of #165's own `Break the board's outer lid into loose stones`, on the
branch that commit lives on and before either has shipped. Whether the plan reverts it
or writes the removal forward is the builder's call; the end state is what matters.

## The pipeline

`scripts/bake-materials.sh` already exports a `.ptex` through Material Maker, downsamples
from the 2048² it insists on producing, writes a `.sha256` of the graph it came from, and
reimports. Two changes:

1. **Per-graph output size.** The cobble downsamples to 256; the ground needs 512. The
   script reads the target from an optional `<name>.ptex.size` file beside the graph,
   defaulting to 256 — data beside the art rather than a table inside the script.
2. **A graph with no emission output** must bake without one rather than failing.

`assets/realm/ground.ptex`, its `.size`, its `.sha256`, and
`ground_{albedo,normal,orm}.png` with their `.import` sidecars are committed.
`cobble.ptex` and its four maps stay exactly as they are, serving the risers.

## My calls

Decisions the conversation did not settle, made here so a builder does not have to
guess. All are numbers or placements, and all are visible in one render:

- **Rock coverage ≈ 22%**, as the chosen prototype. Chunks ≈ 0.33 world units.
- **Scree ≈ 6% of the surface**, clustered by proximity to an outcropping.
- **Moss is quiet** — a muted green capping the highest part of a chunk only.
- **`LID_SEAM_FLOOR` ≈ 0.30, `SEAM_ROCK_OCCLUSION` ≈ 0.85.** The riser keeps
  `SEAM_FLOOR = 0.055`. These differ by design: the riser's floor is small because it
  is added on top of a bright web, and the lid's is the whole of its light.
  `test_board_material.gd` currently asserts `seam_floor < 0.1` with the reason "a
  solid bar along the rim reads as neon piping". That test must be **rewritten, not
  relaxed**: what keeps the lid from being a bar is the rock occlusion, so the test
  should pin that the break exists and that the riser's floor stays small.
- **`LID_UV_SCALE = HexSpace.UV_SCALE * 0.5`**, derived from it rather than written
  out, so the two cannot drift.
- The furniture material (`BoardMaterial.create()`) is untouched.

## What's left to the builder

- The graph itself. The spike's Python generator is a description of the result, not a
  specification of the nodes; Material Maker's own noise, tiling and colouring nodes
  will not reproduce it exactly and do not need to.
- How the two surfaces are committed — two `SurfaceTool`s, or one with
  `commit_to_arrays` — as long as the lid is surface 0.
- Whether `riser_surface.gdshader` is a rename of `hex_surface.gdshader` or a new file
  with the old one deleted.
- Test structure: which existing tests move to a lid file and which to a riser file.
- The spike currently lives in an untracked `zz_spike/` at the repo root, outside the
  documented structural directories, and a `git clean -fdx` would take it. Moving it to
  `test/prototypes/165-bare-hex-ground/` is the first thing the plan should do, before
  anything depends on it as the reference.

## Review focus

Inputs the spike did not exercise:

1. **A hex with no neighbours at all**, and a wing joined to the core by a single edge.
   Nothing about the board now varies with what is beside a hex, which is the claim
   worth testing rather than assuming.
2. **The editor preview**, which builds spaces under `@tool` and saves the scene.
   `_clear_generated_state` now has two materials to drop; a missed one writes
   generated state into `hex_space.tscn`.
3. **`hex_space.tscn` opened on its own**, where `_ready` configures a lone hex.
4. **A depth-0 board**, where every hex still has risers down to `BASE_Y` — a lid is
   never the only surface, so surface 1 is never empty.
5. **The lip, where a lid meets its own riser.** Lid rock is a 512² map over four world
   units; riser rock is a 256² map over two. The same six colours at the same texel
   density, but from two graphs — if the stone disagrees anywhere, it disagrees in the
   one place both are visible at once, along the top edge of every wall.
