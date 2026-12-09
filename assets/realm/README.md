# Realm art sources

Sources live here beside their bakes. Nothing in this directory is what the game draws
directly: each source is opened and edited by a person, and a script turns it into what ships.

| Source | Bake | Script |
|---|---|---|
| `cobble.ptex` | `cobble_{albedo,normal,orm,emission}.png` | `scripts/bake-materials.sh` |
| `ground.ptex` | `ground_{albedo,normal,orm}.png` | `scripts/bake-materials.sh` |
| `planks.ptex` | `planks_{albedo,normal,orm}.png` (the Mooring pier's deck) | `scripts/bake-materials.sh` |
| `hex_prism_source.tscn` | `hex_lid.res`, `hex_riser.res` | `scripts/bake-meshes.sh` |
| `ship/source/ship.blend` | `ship/ship.glb` (the Mooring's ship; `source/` is `.gdignore`d so Godot never imports the `.blend` itself) | `scripts/bake-ship.sh` |

## `hex_prism_source.tscn`

**Authoring input. The game never instances it.** It holds two independent CSG trees, `Lid`
and `Riser`, each a hexagonal prism standing on its top face at local y = 0. Open it in Godot,
reshape either tree, then run `bash scripts/bake-meshes.sh` — until you do, the game looks
exactly as it did, and `test/unit/realm/board/test_hex_prism_assets.gd` fails to say so.

The two trees are separate rather than one tree with two materials on purpose: a boolean union
gives the lid a vertical rim band wearing the lid material, and the lid shader's seam band
covers that band entirely, so it lights up as a ring at the hex rim — the one thing
[#165](https://github.com/snackpackgames/cosmicparade/issues/165) was built to avoid.

**What the bake keeps.** The lid keeps its upward-facing cap; the riser keeps every face whose
normal is not exactly vertical. So bevels, tapers, chamfers and insets all survive a reshape,
but **an exactly-horizontal face on a wall does not** — a terrace would lose its tread. That
filter is what keeps `riser_surface.gdshader`'s per-face frame well-defined: it derives the
frame from `normalize(vec2(normal.x, normal.z))`, which is a divide by zero on a horizontal
face and NaN from there on.

**The hex's size is not yours to change here.** `HexCoordinates.CIRCUMRADIUS` is the single
source of truth, and the collision prism and both shaders' bands derive from it. The lid must
span it exactly and the riser may be narrower but never wider, or picking and the seam band
would both sit inside the art.
