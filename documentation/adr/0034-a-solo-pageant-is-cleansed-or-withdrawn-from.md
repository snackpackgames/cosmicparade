# A solo pageant is cleansed or withdrawn from

Decided on map [#345](https://github.com/snackpackgames/cosmicparade/issues/345), in [#347](https://github.com/snackpackgames/cosmicparade/issues/347), [#348](https://github.com/snackpackgames/cosmicparade/issues/348), [#351](https://github.com/snackpackgames/cosmicparade/issues/351),
[#353](https://github.com/snackpackgames/cosmicparade/issues/353), [#354](https://github.com/snackpackgames/cosmicparade/issues/354) and [#358](https://github.com/snackpackgames/cosmicparade/issues/358). Answers the README's former open questions
*What ends a solo pageant?* and *Viewer demand tuning*.

- **A round:** withdraw is offered, the blight steps (in round 1 too), the player draws 3 tiles,
  places 1 or passes, and the rest go back to the bag. Then rules resolve, the score updates, and the
  cleanse and round-limit checks run. There is no hand between turns. The pageant draws from a copy
  of the chosen bag, so nothing in it edits the bag or cabinet.
- **Success** is reaching the cleanse target, a percentage of the 37 hexes that are blight-free,
  checked after each player turn. **Withdrawal** is reaching the round limit, or choosing to withdraw
  at any time between turns. Withdrawing is never a game over.
- **The blight:** a hex is blighted, open or held. A domain arriving on a blighted hex cleanses it,
  and the blight never enters a held hex, so tiles are never overrun. Each round it takes N open
  hexes next to it, the most-surrounded first, ties broken by hex order. It is deterministic, not
  reactive. The starting blight is authored per ground (the placeholder blights the outer ring of 18
  hexes). A square or triangle shows as blighted only when all its hexes are.
- **Difficulty is ground data**: the spread rate N, the round limit and the cleanse target. There is
  no player-facing difficulty choice in M5, and rewards do not scale with it. The sidebar shows the
  terms before the bag pick.
- **Demands against objectives.** Three viewer demands are drawn from an authored pool and revealed on
  landing. Each pays points every time its structure newly forms, and is never consumed. The player is
  offered three solo objectives and picks one. An objective only adds a reward die and never ends the
  pageant. Both use one six-structure vocabulary (meld, burgeon, meld of three, burgeon stack of
  three, chain of N, cascade) and one checker. Cleansing earns no points. Demands that name a rival's
  tile are dropped.
- **Dice count against dice quality.** Cleansing and the objective govern how many dice: 1 base,
  +2 for the cleanse target, +1 for the objective (which counts on withdrawal too). The final score
  governs how good they are: the ground authors bronze, silver and gold tiers, and every die rolls on
  the highest tier's face table reached. A face pays adherents or a material kind, and a material
  face picks its item weighted by each domain's share of the hexes at the end. The roll draws from
  the pageant's injected RNG. Weighting by effects granted by tiles is deferred.

## Considered options

- **A cleansing threshold, a round limit, an objective draft or pushing the blight fully off the
  board**, from the README's candidates: the first two end the pageant, the objective only adds dice,
  and a full push-off was not chosen.
- **A reactive blight.** Rejected: a deterministic front can be read and walled off.
- **Presets the player picks** (an overlay scaling spread and round limit). Deferred until there is
  balance data or more than one ground.

## Consequences

- The pageant needs an injectable RNG for the draw, the demand and objective picks and the roll.
- Withdrawal pays fewer dice, not a worse table.
- *Should a tile's effect be able to weight the reward roll?* is a new open question in the README
  ([#354](https://github.com/snackpackgames/cosmicparade/issues/354)).
