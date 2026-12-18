# Plain hexes, or a mixed-polygon tiling, for the parade ground?

Built while resolving
[Prototype the parade ground: plain hexes or a mixed-polygon tiling](https://github.com/snackpackgames/cosmicparade/issues/346),
on [Map: the solo pageant](https://github.com/snackpackgames/cosmicparade/issues/345). That ticket's
resolution comment is the authoritative record of the decision. This file says what the code does
and how to run it again.

## What it builds

Three static 3D grounds with the same mock pageant on each: eight tiles in four domains near the
centre, blight over the east, and influence reaching one step. There are no rules, no scoring and no
terrain; the map's scope is overlaps that are computed and tinted.

| Variant | Spaces | Where a meld or burgeon shows |
|---|---|---|
| **A: plain hexes** | The realm's own flat-top hexes (`common/hex_coordinates.gd`) | Tinted onto the main spaces the influence covers, since there is nowhere else |
| **B: octagons + diamonds (4.8.8)** | The README's example. Each octagon has four octagon neighbours across an edge and four more across a diamond | The diamond between the tiles that make it |
| **C: hexes + squares + triangles (3.4.6.4)** | The realm's hexes pushed apart. Hexes **never share an edge**: every pair meets across a square, and every trio at a triangle | The square or triangle between them |

Main spaces are sized to the realm hex's area, so the three grounds compare at the same scale.

Hover a space to see its neighbours: **yellow** spaces share an edge with it, and **blue** main
spaces are one small shape away. The panel lists both counts.

## Run it

```bash
source .env
"$GODOT" --path test/prototypes/346-parade-ground-geometry
```

| Key | Does |
|---|---|
| Left / Right, or the bottom bar | Switch variant |
| Q / E, T, wheel | Rotate, toggle top-down, zoom |
| + / - | Grow or shrink the ground |
| 1 / 2 | Show or hide the tiles, or the blight |
| 3 | Cycle influence: off, fusion on small shapes, tint everything |
| 4 | Cycle the small shapes: flush, sunken, raised |

To render every variant angled, top-down and with a hovered space, then quit:

```bash
"$GODOT" --path test/prototypes/346-parade-ground-geometry -- /abs/path/to/output
```
