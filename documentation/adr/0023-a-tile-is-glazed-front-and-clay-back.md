# A tile is glazed on the front and bare clay on the back

Answers the README's former open question *The second face*, using the slots in `adr/0022`. Decided
on map [#214](https://github.com/snackpackgames/cosmicparade/issues/214), in
[#215](https://github.com/snackpackgames/cosmicparade/issues/215).

A real glazed tile is glazed on one face only. Its back is bare fired clay, left unglazed so mortar
can grip and the tile does not fuse to the kiln shelf. A tile in this game works the same way.

| Face | Comes from | Effect | Trigger (flips it over) | Lustre |
|---|---|---|---|---|
| **Front** (glazed) | Glaze, in its atmosphere variant | The glaze's effect | Authored by the glaze | Acts here only |
| **Back** (bare clay) | Clay body | The clay's intrinsic effect | Authored by the clay | Hidden |

- **Every clay authors an intrinsic effect.** Clay's intrinsic properties act on the board through
  the back face. Mountain clay that is hard and dark, like ironstone, is the example.
- **Each face carries its own trigger.** The face that is showing always states its own effect and
  its own trigger, so a tile reads in full without being turned over. This meets the pageant rule
  that every tile "states plainly what effect it has on the board and the trigger state that flips
  it".
- **A lustre acts only while the glazed face is up**, because it sits on the glaze. Flipping a
  rival's lustred tile hides its ability.
- **A lustre adds abilities and never touches a trigger.** Triggers belong to glaze and clay alone.
- **The tile counts as its clay's domain on both faces.** A flip changes effect and trigger, never
  what the tile counts as for melds and burgeons.

## The return after two flips

A tile is placed glazed side up. Its glaze trigger turns it clay side up, and its clay trigger turns
it back. After that second flip it returns to its owner's bag.

**Only a lustre can break this cycle.** A lustre may let the tile **stay**: it stays glazed side up,
where the lustre is active again, and can **manifest** its entity's presence as a lasting zone of
influence on the parade ground. This is the README's solo idea that "summoned entities act as
seeds", carried by a tile. The lustre is never spent, and the tile returns to the bag intact after
the pageant. Clay and glaze tiles always return.

## Considered options

- **The glaze carries both faces as a paired effect.** Rejected: clay's intrinsic properties would
  have nowhere to act, and no real tile works this way.
- **The reverse is derived from the front by a fixed rule.** Rejected because every back would
  feel the same.
- **One trigger for both flips, from the clay or from the glaze.** Rejected because the face that is
  showing could not state its own trigger without the hidden one.
- **A lustre that is spent when its tile stays.** Rejected because it punishes the player for bond
  they earned, which works against the cozy framing.

## Consequences

The parade ground's geometry is still open, so where a manifested zone reaches, and what
"neighbouring" means to a trigger, belong to the pageant (M5). The tile data states *that* a lustre
manifests, never *where*.

## Amendment, 2026-12-22

Amended by [#360](https://github.com/snackpackgames/cosmicparade/issues/360). **Every tile returns to the bag after two flips, and no lustre makes a
tile stay.** The paragraph above stands as the original decision. Where a lustre would have kept a
tile on the board, the tier-2 lustres leave a *blessing* on the hex instead (`adr/0033`).
