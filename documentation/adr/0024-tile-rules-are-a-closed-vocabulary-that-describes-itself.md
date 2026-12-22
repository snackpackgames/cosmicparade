# Tile rules are a closed vocabulary that describes itself

Decided on map [#214](https://github.com/snackpackgames/cosmicparade/issues/214), in
[#216](https://github.com/snackpackgames/cosmicparade/issues/216), with the gaps the handoff found
settled in [#232](https://github.com/snackpackgames/cosmicparade/issues/232). Builds on `adr/0022` and
`adr/0023`.

A tile's effects and flip triggers are data, and the pageant (M5) will evaluate them. M3 authors
and describes them and **nothing evaluates them yet**. They are built from a closed vocabulary.

| Part | Entries |
|---|---|
| **Where** | this tile, adjacent, within N steps, anywhere |
| **Whose** | any, own, rival |
| **Domain kinship** | any, shares, differs |
| **Event** | placed, flips, meld forms, burgeon forms, N or more present |
| **Action** | flip, project, root; and the lustre-only **stay** and **manifest** |
| **For each** | an optional tally that scales an action |

- **`describe()` is the only rule text.** No `.tres` authors a sentence, so a tile reads as its
  rules and the wording cannot drift from the data.
- **Places are adjacency-graph places only**, never directions. The parade ground's geometry is
  undecided (`adr/0023`), and a direction would pin it.
- **No action grants points.** Points come from viewer demands alone (`adr/0003`).
- **No target count and no target choice** ([#232](https://github.com/snackpackgames/cosmicparade/issues/232)).
  An effect acts on *each* matching tile, so there is nothing for the player to pick and nothing for
  an opponent to wait on.

## Considered options

- **Authored sentences.** Rejected because the text and the rule would disagree sooner or later.
- **Directional places** (north of, in line with). Rejected because they depend on a board shape
  the design has not chosen.
- **A target count** ("flip up to two"). Rejected because it forces a target choice, and a choice
  needs a UI and an answer to what an opponent's tile does while it waits.

## Consequences

Adding an entry to the vocabulary is a code change with its `describe()` copy, never a data-only
change. Evaluation, and what "adjacent" means on a given ground, belong to the pageant (M5).

## Amendment, 2026-12-22

Amended by [#360](https://github.com/snackpackgames/cosmicparade/issues/360) and [#349](https://github.com/snackpackgames/cosmicparade/issues/349); the original text above stands.

- The lustre-only action **stay** becomes **blessing**.
- The **Event** row gains ***the blight reaches***.
- The pageant now evaluates the rules, as one queue (`adr/0033`), on the ground in `adr/0032`.
