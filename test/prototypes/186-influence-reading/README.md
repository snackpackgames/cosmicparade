# How do influence and biome ground read on the raised realm terrain?

Built while resolving
[Prototype how influence and biome ground read on the raised realm terrain](https://github.com/snackpackgames/cosmicparade/issues/186).
The decision lives in that ticket's resolution comment, which is the authoritative record; this file
says what the code does and how to re-run it.

## What it builds

A radius-4 board under the realm's own camera, Sun, fill light and Environment, copied from
`realm/realm.tscn`. It is hand-laid with four regions:

- **Ember grove** (pink): a fused forest and flame region of 12 hexes. Its three interior hexes stand
  at depths 2, 1 and 1, so the biome spans several riser heights. It sits behind…
- **Stone** (violet): a burgeon stack in the foreground whose centre is at the depth-4 ceiling. The
  ceiling hex is its own region (`adr/0017`), so the stack has no interior.
- **Grassland** (lime): single-domain, 12 hexes, with two interior hexes at depths 1 and 0.
- **Wetland** (blue): one flat zone of 7 hexes, with one interior hex.

Interior hexes are the strict interior clipped to the board, as
[#182](https://github.com/snackpackgames/cosmicparade/issues/182) decided. They wear a placeholder
mosaic **ground cover**, a second mesh laid over the lid. The board is drawn the way the research note
`notes/per-hex-biome-and-feature-rendering.md` recommends: one shared material per face, with each
hex's values carried by `instance uniform`.

There are three **reading layers**, each toggled independently:

| Key | Layer | What it draws |
|---|---|---|
| `1` | **A, lid glaze** | Tints the lid's tesserae in the effect's authored colour, with a slow space-dust swirl over them, kept off the grout. The cover gets a fainter swirl. |
| `2` | **B, walls** | The divine web in the riser cobble burns in the effect's colour, brighter with depth. |
| `3` | **C, seams** | The hex seam takes the effect's colour. |

Each layer carries its own ceiling cue: A twinkles, B brightens the riser lip to gold, and C draws a
gold outline. `C` hides the covers, `←` and `→` orbit 30° at a time, and `R` resets the camera.

## What it answered

- **All three layers, as independent player toggles.** The player can turn them all on for visibility
  while placing, or all off for a cinematic view. All on reads coherently: each layer has a different
  job.
- **Covers are always shown.** They are what grew, not a readout, so with every layer off the board is
  covers plus terrain height.
- **Occlusion is accepted.** At the fixed realm camera, a depth-4 stack hides only the low ring of the
  biome behind it, and the raised interior still shows over the top. Seeing round stacks is camera
  work.
- **The ceiling cue rides on the layers.** With every layer off, the ceiling reads by height alone.

## Running it

```bash
source .env   # for $GODOT
"$GODOT" --path test/prototypes/186-influence-reading                      # live
"$GODOT" --path test/prototypes/186-influence-reading --resolution 1600x900 main.tscn -- render /abs/out/dir
```

`render` writes `layers_<none|A|B|C|ABC>_yaw<0|180>.png` and quits. Renders are not committed.

## Snapshot edits

The game files are copied in as a snapshot: `hex_coordinates.gd`, the ground and cobble maps, and
`hex_lid.res` / `hex_riser.res`. `lid.gdshader` and `riser.gdshader` are `realm/board/`'s shaders with
their includes folded in, plus the reading layers. `glaze.gdshaderinc` and `cover.gdshader` are new.
`HexSpace` and `BoardMaterial` are not copied: `main.gd` builds each hex as a plain `Node3D` with
`Lid`, `Riser` and `GroundCover` children and sets the game's material numbers itself.
