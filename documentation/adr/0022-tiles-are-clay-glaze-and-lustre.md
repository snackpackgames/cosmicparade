# Tiles are clay, glaze and lustre, fired in an atmosphere

Amends `adr/0006` and `adr/0007`. It keeps 0006's rule that a tile *is* its slots, with no recipe
table, and 0007's rule that an entity's ability comes from a tiered per-entity list gated by bond.
What changes is which slots there are and what they are called. Decided on map
[#214](https://github.com/snackpackgames/cosmicparade/issues/214), in
[#217](https://github.com/snackpackgames/cosmicparade/issues/217).

## The slots

| Slot | Required | What it is | What it contributes |
|---|---|---|---|
| **Clay** | yes | A domain set of **one or two**, and a look | The foundation: the tile's domain, and its intrinsic properties |
| **Glaze** | yes | Made from **minerals**, with **two authored variants**, one per atmosphere | A general specialisation: the tile's effect |
| **Fuel** | yes, consumed | The **atmosphere** it produces | Which of the glaze's two variants comes out |
| **Lustre** | optional | A bonded entity's ability, fired on top as an iridescent sheen | The special ability at the very top |

**Dye leaves tiles.** In ceramics, colour comes from mineral oxides (cobalt, copper, iron,
manganese), not from dye. Flowers stay a realm material and never go into a tile.

**Lustre is the new name for `adr/0007`'s entity ability.** Lustreware is a real overglaze: a
metallic sheen fired over a finished glaze, always the top layer. The word **glaze** now belongs to
the mineral layer, so the entity's ability needed another name. The bond-gated list is unchanged.

## Fuel sets the atmosphere, never strength

There are two atmospheres, **oxidation** and **reduction**. Each fuel produces exactly one, and
every glaze authors a variant for both, so no variant is ever missing. Copper, for example, comes
out green oxidised and red reduced. Fuel therefore varies a tile sideways and never makes it
stronger.

## Domains come from clay alone

A glaze carries no domain. Where a mineral is found, such as cobalt silt below a waterfall, does not
change the domain of a tile glazed with it. A tile is two-domain only when its clay is, and
two-domain clays come only from **melded biomes**. This is how the README's "clays can be combined"
is met: not by marbling two clays at the kiln.

## What a fired tile records

A fired tile records its clay, its glaze, its atmosphere and, if it has one, its lustre. The fuel is
used up and is not referenced. The glaze variant is derived from glaze and atmosphere when needed.
Two tiles that play identically are therefore identical. There is still no per-tile authoring.

- **A glaze's variants differ in look and effect, and the trigger belongs to the glaze**
  ([#227](https://github.com/snackpackgames/cosmicparade/issues/227)). Oxidation or reduction never
  changes what flips the tile's front.

## Considered options

- **Fuel as quality, meaning strength.** Rejected because it brings back the power ladder that
  `adr/0003` turned down.
- **Fuel as durability.** Rejected because it overlaps the flip rules.
- **Fuel as a cost only.** Rejected because fuel's variety would then mean nothing.
- **Marbling two clays at the kiln.** Rejected because it makes any pair of domains free at any
  time, which cheapens melded ground.
- **A glaze that adds a domain.** Rejected because it opens a route to two-domain tiles that
  bypasses melds, and then needs a rule for combining domains.
- **Bisque tiles, with no glaze at all.** Rejected because it would leave clay to supply a whole face
  on its own.

## Consequences

- Progression unlocks new **clays and glazes**, not recipes.
- The intended sources for materials, to be built by later efforts:
  - clay is dug from domain terrain, and two-domain clay from melded biomes;
  - glaze minerals are deposited by terrain features and may drop as pageant rewards.
- Flowers are expected to become **divine gifts** that raise bond, with flower arranging as the
  way to make better gifts. Fruit stays the shrine offering.
- **"Glaze" still has a second, unrelated meaning.** The realm's lid-glaze influence layer
  (`adr/0004`, `adr/0021`, `BoardMaterial.LAYER_GLAZE`) is a visual effect and is not a tile's
  mineral glaze.
