# How does a tile read as a 3D volume?

Built while resolving
[Prototype how a tile reads as a 3D volume](https://github.com/snackpackgames/cosmicparade/issues/222).
That ticket's resolution comment is the authoritative record of the decision. This file says what the
code does and how to run it again.

## What it builds

Four tiles on a small patch of placeholder hex spaces. The parade ground's real geometry is still
open (M5). These rules were decided before the prototype was built:

- **Tiles lie flat with the glazed front up.** A flip turns the tile over to show its bare clay back
  (#215).
- **Rules show as glyphs on the tile:**
  - the effect's action glyph, plain;
  - the trigger's event glyph, inside a dark badge;
  - a lustre's glyph, in gold.

  The full `describe()` text appears in the panel beside the board (#216).
- **The clay back carries the owner's backstamp**, a star or a moon.

Four variants of the volume itself. A to C were built first. D was added after you reacted to
them, and it opens by default:

| Variant | Body | Glaze (front) | Clay and domain | Lustre |
|---|---|---|---|---|
| **A: thick slab** | Chunky (0.3) | Glossy; breaks to clay at the rim and drips partway down the sides, leaving the foot bare | The sides' body colour, tinted toward the domain colour | Iridescent sheen bands that move with view and time, plus a gold glyph |
| **B: thin tile, domain rim** | Thin (0.1) | Inset inside a rim | A rim band in the domain colour, split in two for a melded clay | Same |
| **C: tesserae face** | Medium (0.2) | Laid as separate tesserae | Clay-coloured grout between the tesserae | Same |
| **D: the mix** | Chunky (0.3), as A | A's glaze, breaking at the rim and dripping down the sides | B's rim band in the domain colour, split for a melded clay | A wash, below |

In all four variants, the lustre is now a **wash**. A narrow diagonal band of iridescent sheen
sweeps slowly across the face, taking about 3.4 seconds, and the next band follows shortly after.
The base glaze and glyphs read clean everywhere the band isn't, and only the gold lustre glyph stays
in place. Each tile's wash is offset by its clay, so a board of lustred tiles doesn't pulse in
step. The first version was a sheen that stayed on all the time, at 25% strength, and it muddied
the base colours.

The tile shader is `tile.gdshader`, written for this prototype. It keeps the realm's pixel look by
quantising to a 32-pixel grid, as `common/surface_sampler.gdshaderinc` does with its nearest filter.
It shares nothing with the realm's lid-glaze influence effect.

Two thumbnails show the selected tile in their own `SubViewport`s, at the size of a workbench card
and the size of a catalogue card (#221).

Keys:
- `Tab`: select the next tile
- `F`: flip
- `L`: toggle the lustre
- `A`: switch the atmosphere
- `Q`/`E`: orbit the camera
- `W`/`S`: zoom
- `←`/`→`: switch variant

## Running it

```bash
source .env
"$GODOT" --path test/prototypes/222-tile-volume
# or render every variant to a directory outside the repo, then quit:
"$GODOT" --path test/prototypes/222-tile-volume --resolution 1600x900 -- /abs/path/to/out
```

## What it answered

You chose **D**, A's thick slab with B's domain rim. The tile reads by colour, and each colour
always means the same thing:

| Channel | Slot it shows |
|---|---|
| Glaze colour on the face and in the drips down the sides | The glaze and the atmosphere that fired it, so the front face's rules |
| Rim band in the exact domain colour, split in two for a melded clay | The clay's domain. It looks the same on every clay of that domain |
| Bare clay at the foot and on the back | The clay, so the back face's rules |
| Glyph shape, with a dark badge for a trigger | Which effect and which trigger |
| A gold glyph, and a slow sheen that keeps washing across the face | A lustre |

A's own rim was considered and rejected. That rim is the clay showing through thinned glaze, tinted
only partway toward the domain, so it varies between clays and can't show a meld.

The first constant sheen muddied the base, so the lustre became a narrow band that keeps sweeping
across slowly. The base reads clean everywhere the band isn't.

Tiles get **their own shader**. The realm's shared surface shader samples a single texture, and
the lid-glaze influence effect is unrelated. Only the pixel grid is shared, for the look.
