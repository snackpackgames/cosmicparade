# Terrain grows from clipped regions

Amends `adr/0008`. It keeps 0008's split, biomes as areas and features as events, and records
the shape the build takes. Decided on map
[#181](https://github.com/snackpackgames/cosmicparade/issues/181).

## Biome ground

Biome ground is a role, not a type. It is the strict interior (all six neighbours in the region) of
**any** region, single-domain included, so a lone Forest zone grows it too
([#182](https://github.com/snackpackgames/cosmicparade/issues/182)). There is no `Biome` Resource.
Regions are clipped to the board first, so a rim hex is always boundary and biome ground never
touches the void. Occupancy is ignored (`adr/0018`). It is derived on every call and stored nowhere.
Plantable means biome ground plus a plant's domains checked against the hex's zones, never its
effects; terrain ships only the "is this hex biome ground" query.

## Features and their conditions

A `TerrainFeature` (`GameData`: name, conditions, scene) is judged on one boundary edge, an inside
hex paired with an outside neighbour ([#183](https://github.com/snackpackgames/cosmicparade/issues/183)).
Conditions are a closed, AND-only vocabulary in the shape of `adr/0016`: domain count on a side,
signed drop across the edge (fails on the void), outside is the void, and the inside region's
interior size. They read domains and depth only, never effects, so `adr/0017`'s art table does not
become balance data.

## Placement

A feature occupies one seam and faces out of its inside hex. Every qualifying seam spawns; there is
no density and no randomness, so the same arrangement always grows the same terrain. One feature
per seam, and a `TerrainFeatureTable` order breaks ties, as in `adr/0017`. A feature qualifying from
both sides faces out of the higher one, and at equal depth a fixed coordinate order decides.
Occupancy is ignored and a feature never gates placement
([#185](https://github.com/snackpackgames/cosmicparade/issues/185)).

## Reading

Covers are always shown. Influence reads through three independent, player-toggled layers: lid
glaze, an effect-coloured riser web and coloured seams. Each carries its own ceiling cue, and
occlusion is accepted ([#186](https://github.com/snackpackgames/cosmicparade/issues/186)).

## Bodies

An interior hex adds `biome_ground` to its own `HexSpace` body; no second body, as in `adr/0014`.
Features are never picked. Each feature scene authors its own `StaticBody3D` shape on
`terrain_feature`, and terrain code only poses it. Rederivation diffs feature nodes keyed by seam
([#187](https://github.com/snackpackgames/cosmicparade/issues/187)).

## Preview and ownership

Terrain previews live on the real board, as heights do. Covers and features grow and fade in about
0.2 s, interruptibly, for aims and commits alike. A `Terrain` node listens to the board's `rebuilt`
signal, derives and diffs. The hex shows its own cover through a realm-side API, and features animate
themselves (`adr/0019`). Terrain reads realm types; realm never reads terrain
([#191](https://github.com/snackpackgames/cosmicparade/issues/191)).

## No caching

Terrain is rederived on every call, aim changes included. A full-board timing test decides whether a
follow-up cache is needed ([#197](https://github.com/snackpackgames/cosmicparade/issues/197)).

## Alternatives rejected

A `Biome` Resource and second table: biome ground is a role, and a table would make the art
mechanical. Biome only on meld regions: one rule needs no "is this a meld?" test. Conditions reading
effects: re-authoring art would change balance. OR conditions or scripted predicates: the closed
vocabulary is the point. Density, spacing or seeded randomness: a long riser becoming a run of
features is wanted, and thinning would be a vocabulary change. Features that yield to furniture or
gate placement: `adr/0018` and a sixth gate type in `adr/0016`. A second body per biome hex. A
separate terrain ghost for the preview, and rebuilding feature nodes on every rederivation, which
would lose node identity for the transitions. Caching up front: a second source of truth beside
zones.

## Consequences

Thin melds with no interior grow no fused ground, which is deliberate: it takes clustering. Reordering
the feature table is a gameplay change. Placeholder meshes may overlap a piece. A real roster and final
art are content work still deferred, as are plant requirements and the parade-tile half of
*Communicating domain influence*.
