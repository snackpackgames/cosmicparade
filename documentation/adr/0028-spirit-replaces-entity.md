# Spirit replaces Entity

Decided on map [#249](https://github.com/snackpackgames/cosmicparade/issues/249), in
[#252](https://github.com/snackpackgames/cosmicparade/issues/252).

The creatures you attract, befriend, summon and who lustre your tiles are **spirits**. *Entity* is
retired everywhere, in prose, code and data.

- There is **no separate manifested form.** A summoned spirit is the spirit, present in the realm.
- **Avatar** means only the player's cosmetic look (`adr/0012`).
- **Lesser** means lesser than the player, never a kind of creature.
- *Presence* and *manifest* keep their lustre meaning (`adr/0022`).
- The system directory is `spirits/` (`adr/0013`), physics layer 17 is `spirit`, and
  `SpiritDefinition` replaces M3's stand-in `LustreEntity`.
- `spirits/` reads realm and tile types. Realm reads spirits only from the scene layer, the way
  it already wires tiles. `tiles/` reads a `SpiritDefinition` only for its name.

## Considered options

- **Keep *Entity* and rename the summoned form** (*vessel*, *aspect*, *effigy*, *shade*).
  Rejected because it leaves a generic engineering word as the game's central noun, and the
  second form it names does not exist once a summoned spirit is simply present.

## Consequences

The `entities` area label, directory and layer name give way to `spirits`. ADRs written before
this one keep their original wording as history.
