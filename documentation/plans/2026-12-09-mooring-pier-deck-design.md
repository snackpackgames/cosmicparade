# Mooring pier deck — design

**Status:** draft for approval · **Date:** 2026-12-09 · **Area:** realm

## Intent

The Shipyard Mooring's five pier hexes are drawn today exactly like every other board hex: a
cobbled lid on a stone riser that drops to the realm's base. It reads as more rock, not as a pier.
The maintainer wants the pier to be its own kind of hex: **a wooden plank deck standing on posts,
each post ending in a cosmic-like puddle**, so the Mooring reads at a glance as the place ships
tie up.

## Goals

- Pier hexes draw as a **thin wooden plank deck** with open space beneath, in the style of
  Material Maker's "wooden planks" (materialmaker.org material 31).
- **Boards run along the pier** and turn with it: whichever way the pier points, its boards run
  from root to tip, as on a real pier.
- **Posts at every deck corner** of the pier, one post per unique corner: a corner shared by two
  or three pier hexes gets one post, not two or three. **A corner the pier shares with the rock**
  (any non-pier board hex) **gets no post**: the rock holds that edge up already.
- **Each post ends in a cosmic puddle**: a small, flat, glowing pool of drifting nebula colour at
  the post's foot.
- Everything the pier does today keeps working unchanged: picking, the action ring, Move (carry),
  rotation in hand, ring Swells pushing it out, the ship fade, and the fixture keeping it clear.

## Non-goals

- No change to any rule: where the pier may stand, what may stand on it, and how Swell moves it
  are untouched. This is drawing only.
- No new ghost for the carry. While the pier is in hand, the ghost stays the existing prism ghost.
- No change to how other hexes, wings or the Altar look.
- The ship stays the placeholder box.

## Anti-goals

- The pier must not stop being board. It still holds `HexSpace` nodes keyed in `RealmBoard`'s
  `_spaces`, with the `realm_space` collider and `hex` property, so `HexCursor`, `adr/0015` and
  everything downstream cannot tell the difference.
- No pier knowledge in `HexSpace` itself: core and wing hexes must not grow a "pier mode".
- No art that cannot be regenerated: the planks come from a committed Material Maker graph, the
  same as cobble and ground.

## Approaches considered

| | Approach | Trade-off |
|---|---|---|
| **A (chosen)** | A `PierSpace` scene of its own for pier hexes; posts and puddles drawn by the `Mooring` node; planks baked from a new `planks.ptex` | Matches how the board is built (one scene per kind of thing, baked art, the Mooring owns what is the pier's). More files. |
| B | One `HexSpace` with a pier switch, each hex drawing its own corner posts | Fewer files, but shared corners get doubled posts unless a hex learns its neighbours, and every board hex carries pier code. |
| C | Planks drawn procedurally in a shader, no Material Maker | Quicker, but cruder wood than the cobbles and off the project's art pipeline. |

The maintainer picked **A**.

## Design

### 1. The plank material (`assets/realm/planks.ptex`)

- A new Material Maker graph, authored in this repo **in the style of** material 31. Material 31 is
  not copied: its page states no licence, and the fetch found no graph to download.
- Long boards with visible gaps, end joints staggered between rows, and wood grain. The texture
  tiles seamlessly in both directions, with the boards running along its V axis, in a weathered, slightly cool palette that sits with the stone's blue-violet mood. It is
  quantized to the tessera look the same way cobble is: a per-board scalar is quantized before a
  palette is applied.
- Baked by the existing `scripts/bake-materials.sh` to `planks_{albedo,normal,orm}.png`, with no
  emission. A `planks.ptex.size` beside it sets the size at the lid's texel density, matching
  `ground.ptex.size` (512).
- `planks.ptex.sha256` is recorded by the bake. A new `test_planks_assets.gd` pins the maps' sizes
  and the graph hash, like `test_ground_assets.gd`.
- `assets/realm/README.md`'s source table gets a row for it.

### 2. The pier hex (`realm/board/pier_space.tscn` + `pier_space.gd`)

- `class_name PierSpace extends HexSpace`. It keeps the same public surface (`configure`,
  `set_depth`, `top_height`, `show_influence`, `set_cover`, `show_refusal`, `attach`), so
  `RealmBoard` and every caller treat it as a `HexSpace`.
- **The deck:** the shared `hex_lid.res` cap wears the plank lid material. The shared
  `hex_riser.res` wall is scaled to a fixed **deck thickness** (`DECK_THICKNESS`, about 0.15)
  instead of reaching `BASE_Y`, and wears a plank-edge material.
- **The collider** is the deck slab: the hex prism from the top face down by `DECK_THICKNESS`, on
  `realm_space`, so picking still lands on the deck top.
- `set_depth` keeps the rule that a hex's height follows its influence (`adr/0014`): the deck rises
  with depth like any hex, and only the wall and collider differ.
- Influence glaze, seams, ground cover and the refusal mark behave as on any hex.
- **The deck has its own shader, `pier_deck.gdshader`.** It is the lid shader's structure: it
  includes the same `hex_seam.gdshaderinc` and `influence_glaze.gdshaderinc` and declares the same
  influence instance uniforms, so `show_influence` means the same thing. Its UVs are turned to run
  along the pier. A per-instance uniform `deck_turn`, in radians, is set by
  `PierSpace.configure_deck(steps)` from the pier's `steps`. The shader rotates the world-xz UV and
  the normal-map tangent basis by that angle, so the boards and their lighting both follow the pier.
  At `steps = 0` the boards run along the pier's stem direction, `(0, 1)` in the shape's frame. The
  stone lid shader is untouched.
- **Materials reach pier spaces at both points where the board dresses a space.** `_place_space`
  and `_reframe_spaces` both hand materials to children today. Each picks the pier materials for a
  `PierSpace` and the stone ones otherwise.

### 3. Which hexes are pier hexes (`RealmBoard`)

- `_place_space` takes the scene to build. Mooring hexes get `PIER_SPACE`; core and wing hexes get
  `HEX_SPACE`.
- **A hex that changes kind gets a new node.** Today a hex that changes group keeps its node: after
  a ring Swell, the old pier root becomes core. If the existing node's kind does not match the
  wanted scene, it is freed and the right one is built. A hex that changes group without changing
  kind still keeps its node, as today.
- The board builds the pier's materials once, beside the lid, riser and cover materials, with
  `create_pier_deck()` and `create_pier_edge()` on `BoardMaterial`. The influence-layers uniform is
  applied to them too.

### 4. Posts and puddles (`Mooring`)

- The `Mooring` node draws a `Posts` child. It holds one post per unique corner of the pier's hexes
  (about 16 for the five-hex pier) and a puddle at each post's foot. This follows `adr/0019`: the
  Mooring draws what is the pier's own, and no parent builds meshes for its children.
- **Laid by the board:** `RealmBoard` calls `Mooring.lay_posts(deck_tops, board_hexes)` at the end
  of `set_layout` **and** of `rebuild`. `rebuild` changes pier depths without reconfiguring the
  Mooring, since pier hexes can sit inside nearby furniture's influence. `deck_tops` is
  `Dictionary[Vector2i, float]`, each pier hex's `top_height()`. `board_hexes` is every board hex,
  so the Mooring can tell which neighbours are rock. Setting a child's state this way is within
  `adr/0019`, and the Mooring still builds its own meshes.
- **Corners:** for each pier hex, take its six corner positions (`HexCoordinates.corner_offsets()`)
  in board space and de-duplicate them by rounding to a fixed precision. A corner is the meeting point
  of up to three hexes. **Skip it if any of those hexes is a board hex that is not pier.**
- **Post:** a slim wooden column (a 6- or 8-sided cylinder, about 0.12 across) in the plank-edge
  material. It reaches from the underside of the highest deck touching that corner down to
  `HexSpace.BASE_Y`, so the pier's underside lines up with the bottom of the realm's rock.
- **Puddle:** a flat disc, about 0.5 across, just below the post's foot at `BASE_Y`. It wears
  `cosmic_puddle.gdshader`, an unshaded, additive or alpha-blended spatial shader with drifting
  layered noise in nebula colours (deep violet to cyan to magenta), a few twinkling glints, a soft
  edge falloff, and a faint bright ring where the post meets it. It is animated by `TIME`. It casts
  no shadow and has no collision, so it never takes the cursor's ray.
- **Rebuilt on every `lay_posts`:** posts and puddles are rebuilt from the pier's current hexes and
  heights each time, which covers Move, Swell and influence changes. They sit in pier-local space
  like the ship.
- **Fade with the ship:** while the pier is in hand its hexes are gone. Posts and puddles fade out
  and back in alongside the ship, using the existing `_fade_ship` timing (`SHIP_FADE_SECONDS`).

### 5. Tests (GUT)

- `test_pier_space.gd` (also: `configure_deck(steps)` sets `deck_turn` to `steps * PI / 3`):
  - a `PierSpace` is a `HexSpace` on `realm_space` with its `hex`;
  - its wall is `DECK_THICKNESS` tall at any depth;
  - its collider top sits at `top_height()`;
  - `show_influence` reaches its faces.
- `test_realm_board.gd`:
  - mooring hexes are `PierSpace` and core hexes are not;
  - a pier space wears the pier deck material and a core space the stone lid, including after a
    wing re-frame;
  - after a ring Swell, the old pier root is a plain `HexSpace` and the new pier hexes are
    `PierSpace`;
  - the space count is unchanged.
- `test_mooring.gd`:
  - with no other board hexes, post count equals the number of unique corners of the pier's hexes
    (computed independently in the test);
  - with the core around it, no post stands on a corner touching a non-pier board hex;
  - a post's top follows a raised deck after a `rebuild`;
  - no two posts share a position;
  - every post reaches `BASE_Y`;
  - one puddle per post, at its foot;
  - posts follow a Move, with the count unchanged and positions at the new site;
  - posts are hidden while the pier is in hand and visible after placement.
- `test_planks_assets.gd`: the maps are committed at the expected size, and the hash matches the
  graph.

## Calls made in this design (the maintainer can overrule)

- The planks are authored in-house in material 31's style, not copied from it (licence unknown).
  The agent authors and bakes `planks.ptex` locally, where Material Maker is set up, and shows the
  maintainer the baked maps for approval **before** the hash test pins them. The rest is built
  first against the bake.
- The deck is about 0.15 thick. Posts are about 0.12 across and reach the realm's base, `BASE_Y`.
  Puddles are about 0.5 across and sit at the posts' feet, floating in open space under the pier.
- The deck still rises and falls with influence like any hex (`adr/0014`), and posts stretch to
  match.
- Posts and puddles fade with the ship while the pier is carried.
- The carry ghost stays the generic prism ghost.

## Left to the builder

- Exact plank count per hex, palette values, and the puddle shader's colour stops and speeds,
  within the look described above.
- Whether the plank-edge material is its own small bake or the plank maps at a different UV scale.
- The corner de-duplication precision.
