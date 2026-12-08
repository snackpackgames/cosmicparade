# Firing and lustring are two actions at the Altar

Decided on map [#214](https://github.com/snackpackgames/cosmicparade/issues/214), in
[#218](https://github.com/snackpackgames/cosmicparade/issues/218),
[#219](https://github.com/snackpackgames/cosmicparade/issues/219),
[#220](https://github.com/snackpackgames/cosmicparade/issues/220) and
[#221](https://github.com/snackpackgames/cosmicparade/issues/221). Amends the Altar's two actions in
the README and builds on `adr/0006` and `adr/0022`.

The Altar has three actions, **Summon**, **Fire** and **Lustre**, raised as an **action ring** with
**Carry** as a fourth verb. Opening and carrying never collide, and a ring suits a controller.

## Fire

- **Deterministic and immediate.** One clay, one glaze and one fuel make one tile. All three are
  consumed and the tile goes to the cabinet at once. The great grail's capacity is 1.
- **Fire ×N is N one-tile firings**, not a bigger firing.
- **Shrines gate clays and never change the tile.** A clay can be fired only if, for each of its
  domains, at least one shrine of that domain reaches the Altar.

## Lustre

- **A separate action** on a finished, unlustred tile, not part of firing.
- **Free in M3**, and **permanent**.
- **At most one lustre per tile.** A tile cannot carry two.
- **Bond-gated through the stand-in entity.** Until entities exist the stand-in's bond tier is
  fixed, with a debug raise.

## Considered options

- **A random firing outcome.** Rejected because the kiln is where plans are executed, not where
  surprises happen (`adr/0022`).
- **A grail that holds several tiles per firing.** Rejected as capacity the economy has no use for.
- **Shrines that raise or lower a tile's strength.** Rejected because it brings back the power
  ladder `adr/0003` turned down.
- **Lustre imparted when the tile is fired.** Rejected because it ties every firing to a summoned
  visit.
- **Two lustres on one tile.** Rejected: it multiplies the combinations a tile's `describe()` has
  to read out, and makes a lustred tile commonplace.

## Consequences

Lustre supply per visit, and the length of the bond ladder, stay open in the README.
