# Tile rules resolve as one queue

Decided on map [#345](https://github.com/snackpackgames/cosmicparade/issues/345), in [#349](https://github.com/snackpackgames/cosmicparade/issues/349), with the gaps the handoff found settled in
[#360](https://github.com/snackpackgames/cosmicparade/issues/360). Builds on `adr/0024`, which left evaluation to the pageant.

- **Events go into one first-in, first-out queue.** Each event is checked against every face-up
  trigger, in hex order on the lattice (by `q`, then `r`). The flips it causes add events to the back.
- **A tile flips at most once per cascade**, so every cascade ends. A tile on its second flip
  returns to the bag when the cascade ends. **No lustre keeps a tile on the board.**
- **Action timings are instant, standing or persistent.** Flip is instant. Project and root are
  standing: they hold while their face is up and vanish when it turns. **Manifest** is the first
  persistent action: a zone of the lustre's spirit's own domain within 1 step, from placement, that
  outlives the tile.
- **A hex carries a set of domains**: its tile's clay domain on both faces, every projected domain,
  and any manifested zone. A square or triangle **burgeons in D** when D is on every hex, and
  **melds** when every hex carries a domain and together they carry two or more distinct ones.
  Empty hexes never fuse. The overlap computation is new, over the ground's small shapes.
- **Root is a standing guard.** Each root is one shield charge, and a flip caused by another tile's
  effect spends a charge instead. Charges last while the *rooting* tile's face is up. A matching tile
  that arrives later gets its charges on arrival, and a spent charge is not renewed.
- **Tallied projections** extend the projection by 1 step per match, with no cap, counted once when
  the face comes up.
- **A tile never counts itself.** "Within N" and "anywhere" mean other tiles only.
- **Whose, in solo:** own matches every tile and rival matches nothing. The blight has no owner.
- **The vocabulary gains an event, *the blight reaches***: it fires when a hex within the trigger's
  place becomes blighted during the blight's step. The blight's step can therefore start a cascade.
- **Blessing replaces *stay*.** When a tile returns after its second flip, the tier-2 lustres (Deep
  roots, Kindling, Still stone) leave a counter on its hex. The next tile placed there uses it up,
  and all its effects reach 1 step further until it returns: this tile becomes this tile and adjacent,
  adjacent becomes within 2, within N becomes N + 1, anywhere is unchanged, and a manifest zone
  reaches 2 steps. A hex holds at most one counter. A blessing is not a domain, so it neither
  cleanses nor wards, and it strengthens effects but never triggers them. It is named *blessing*
  because `Gift` already names what the player gives a spirit.

## Considered options

The tickets record no rejected alternatives for the queue itself. For tallied projections the ticket
weighed extending the reach against changing the tile's rule, and chose to extend the reach.

## Consequences

Adding an action, event or blessing kind is a code change with its `describe()` copy, as before.
*N or more present* is level-triggered, so a held condition cycles a tile out quickly under the
once-per-cascade cap.
