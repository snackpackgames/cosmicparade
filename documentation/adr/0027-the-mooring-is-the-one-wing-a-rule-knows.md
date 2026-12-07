# The Mooring is the one wing a rule knows about

Amends `adr/0015`. Decided on map [#214](https://github.com/snackpackgames/cosmicparade/issues/214), in
[#225](https://github.com/snackpackgames/cosmicparade/issues/225) and
[#232](https://github.com/snackpackgames/cosmicparade/issues/232).

The **Shipyard Mooring** is a **five-hex T-head pier wing that every realm has from the start**,
outside the four wings Swell grants.

- It is **root-hex-only**: nothing but its root hex joins it to the board, and **no wing attaches
  to it**.
- **Ring Swells push it out** as the core grows.
- It is **kept clear by a fixture piece**, so furniture cannot be built over the pier.
- It **starts on the rim edge facing the default camera**.
- It is **the one wing a rule knows about.** `adr/0015` says no rule knows a space is on a wing;
  this is the single exception, because the parade leaves from it.

## Considered options

- **A Swell-bought wing.** Rejected because parading must work from the first minute.
- **A fixed core space.** Rejected because it would take a space from the board's contested land.
- **An ordinary wing with a rule that finds it.** Rejected because a rule that finds one wing
  among many is the same exception with a worse name.

## Consequences

The board invariant that lifting a wing must leave one patch still holds for the four Swell wings,
and the Mooring is never lifted. Its fixture and screens are built by the Mooring phases.
