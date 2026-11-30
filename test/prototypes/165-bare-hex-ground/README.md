# What does a bare hex's top face want to be?

Built while resolving
[Give the realm board a cobbled, divinely-lit ground](https://github.com/snackpackgames/cosmicparade/issues/165).
The design it settled is
`documentation/plans/2026-11-29-bare-hex-ground-design.md`, and that document is the
authoritative record; this file says what the code does and how to re-run it.

A bare hex — one with no influence on it at all — wore the same cobble on its top face as on
its sides. That made the hex boundary unreadable: the cobble's emission web is a mesh of light
in every gap between stones, a boundary is that web burning harder, and the web's gaps are
already at the brightness ceiling, so the boundary clipped to the same pixels as the stones
beside it and vanished. This prototype answered what the top face should be instead.

## What it builds

A radius-3 flat-top hex plateau, 37 cells, stepped into three heights (depth 2 within one hex
of the origin, depth 1 at two, depth 0 on the rim) so one frame carries every surface the
shader has to answer for: lids at three levels, risers at two heights, and the board's outer
edge.

The lid wears sandy loam with rock outcroppings, scree shed around them and moss on the chunk
crests; the risers keep the committed cobble and its web of divine light. **The camera, the Sun,
the fill light and the whole Environment are copied from `realm/realm.tscn`** — that is the
point of the prototype. A ground that reads at a convenient test camera and not at the game's
is no evidence at all.

## What the renders answered

- `render_stony.png` — 72% rock. `render_mixed.png` — 47%. `render_loamy.png` — 22%.
  The stonier two read as busy and cost the hex read. **About a fifth of the surface is rock**,
  and `render_loamy.png` is the approved one.
- **Taking the emission web off the lid works.** The boundary became readable immediately.
- **But a bare seam floor reads as neon piping** — a solid, even bar tracing each hex, which
  was #165's own anti-goal. What fixed it: occluding the seam where it crosses rock, so the
  light comes up *between* the chunks and the hex line is broken and organic.
- **The tile has to be bigger.** The cobble tiles every two world units, about 1.15 hexes, so
  chunks this large stamped once per hex. The lid tiles over **four** world units at the same
  texel density and the repeat stops.
- **The loam needed its own pass.** At a fifth rock, bare loam between the outcrops read as a
  beach. Loose stone gathered near the outcrops, and soil tone drifting over two scales, is
  what made it ground.
- **Moss by height, not by sun.** The first version mixed moss where the shaped normal faced
  the sun. It speckled each chunk's sunward flank and read as paint. Deciding moss from a baked
  crest caps each outcrop instead, and deletes the whole `sun_direction` mechanism.
- **#165's rim break had to go.** The break eats the **lid** only; the wall beneath keeps its
  full height and its lit top band, and a hex is a hollow prism whose walls are drawn from
  outside only — so a break is a hole you see the sky through with a glowing lip hanging in
  front of it. Proved by toggling the `discard` alone and re-rendering.

`render_loamy.png` is **the bar the real material is matched against**. Material Maker's own
nodes will not reproduce these maps exactly and are not meant to.

## Running it

```bash
source .env   # for $GODOT
"$GODOT" --path test/prototypes/165-bare-hex-ground --resolution 1600x900 main.tscn -- loamy
```

It renders three frames, writes `render_loamy.png` over the committed one and quits. Only the
`loamy` maps are kept here; `stony` and `mixed` left their renders behind as the comparison and
nothing else, so asking for either prints an error and exits.

`gen_ground.py` generated the three map sets with numpy and Pillow
(`python3 gen_ground.py`, writing 512² PNGs beside itself). It is a **description of the
result, not a specification of the graph**: read its `build()` for what each field does and in
what order they combine, and build the real material from
`assets/realm/ground.ptex` in Material Maker.

## Snapshot edits

Per `test/prototypes/README.md` this is a self-contained Godot project, so the game files it
needs are copied in. Three of them are verbatim snapshots — `hex_coordinates.gd`,
`elevation.gd`, `hex_space.tscn` (bar its script path) — and two were edited:

- **`hex_space.gd`**: the `Engine.is_editor_hint()` branch in `_ready` is gone. It configured a
  lone hex through `BoardMaterial`, which this project does not carry; `main.gd` configures
  every space instead.
- **`surface.gdshader`**: the game reads its four samplers through two
  `common/*.gdshaderinc` files so each filter hint is declared in exactly one place. There is no
  `res://common/` here, so those declarations are folded into the shader, hints and all.

`realm_board.gd` is deliberately **not** copied: it reaches `RealmGeometry`, which reaches
`PlacedWing` and `WingShape`. `main.gd` builds the hex list and instances the spaces itself,
which is all the board was doing here.
