# The cabinet holds tiles, and bags are loadouts

Amends `adr/0002`. Decided on map [#214](https://github.com/snackpackgames/cosmicparade/issues/214), in
[#223](https://github.com/snackpackgames/cosmicparade/issues/223),
[#224](https://github.com/snackpackgames/cosmicparade/issues/224) and
[#232](https://github.com/snackpackgames/cosmicparade/issues/232).

- The **cabinet** holds every tile you own as **counts per tile key**, with **no capacity**. A
  lustred tile and a plain one are different stacks.
- A **bag** is a **named loadout** that lists cabinet tiles. It never moves them. **"Deck" is
  retired** as a word.
- Bag size is **at least 12 and at most 20**, with a **copy cap of 3 per base tile** that ignores
  lustre, and a **shortlist of 3**. All of it is authored in `data/tiles/bag_rules/default.tres`.
- A bag **below the minimum**, counting owned copies, is **invalid** and cannot be newly marked to
  travel. A **short** bag at or above the minimum plays with what you own.
- **Each bag is judged against the whole cabinet alone**, so two bags may list the same copies.
- **Bags are never edited automatically.** Lustring the last copy a bag lists changes its status,
  not its entries. A travelling bag that turns invalid keeps its mark and its slot, and is left out of
  the snapshot a parade receives.
- Bags can be **deleted**; the screen owns the confirm. A new bag takes the lowest unused default
  number.
- The `Cabinet` is **owned by the realm**. There is no autoload (`CLAUDE.md`).

## Considered options

- **A bag that is everything you own, with decks drawn from it.** Rejected because the second
  container adds a step with no extra choice.
- **Bags that move tiles out of the cabinet.** Rejected because one tile could then only ever be in
  one loadout.
- **Editing a bag when a listed copy is lustred or lost.** Rejected as a surprise the player did
  not ask for.
- **A cabinet capacity.** Rejected because the pressure belongs to bag limits, not storage.

## Consequences

"Mosaic deckbuilding" stays the genre label, but no `Deck` type exists. A bag screen and a cabinet
screen are separate UI. Persistence is `area:save`'s concern, not this ADR's.
