# What should the cabinet and bag screens look like?

Built while resolving
[Prototype the cabinet and bag screens](https://github.com/snackpackgames/cosmicparade/issues/230).
That ticket's resolution comment is the authoritative record of the decision. This file says what the
code does and how to run it again.

## What it builds

These screens open from the Shipyard Mooring's **Bags** action (#225). Everything below was settled
before the prototype was built:

- The **cabinet** holds every owned tile as a count per composition. A **bag** is a named loadout that
  lists cabinet tiles (#223).
- A bag holds **12 to 20** tiles, with a **copy cap of 3** that ignores lustre. A bag whose owned tiles
  fall below 12 is **invalid** and can't travel. A **short** bag plays with what you own. A
  **shortlist of 3** bags travels, and one is picked on arrival (#224, #227).
- A tile shows face up as it reads in 3D (#222):
  - its glaze colour in the middle;
  - a rim in its clay's domain colour, split in two for a melded clay;
  - a gold ✦ for a lustre.

The roster is #227's: 3 clays, 3 glazes and 2 atmospheres, with the Moss Warden's lustres. The mock
cabinet starts with three bags:
- **Forest roots** is ready.
- **Ember rush** is short: it lists 3 Cinder · Cobalt Indigo, and the cabinet holds 2.
- **Half-built** is invalid, with 5 tiles.

Four variants. A, B and C were built first; D is the mix chosen after trying them:

| Variant | Layout | Editing |
|---|---|---|
| **A: split editor** | Bags down the left, each with a travel checkbox. In the middle, the cabinet as a grid, with filter chips (All, Forest, Flame, Lustred) and sorting by clay or by glaze. On the right, the open bag's contents with a meter | Click a cabinet tile to add a copy, and press − to remove one. A tile that can't go in is dimmed, with the reason as a tooltip |
| **B: deckboxes, then shelves** | Tabs like the Altar's workbench. **Bags** shows each bag as a box with a fan of its tiles, its status and a travel toggle. **Cabinet** shows shelves, with one row per clay and one column per glaze and atmosphere | Opening a box shows the same shelves, each cell with *listed / owned* and its own + and − |
| **C: controller list** | One bag at a time in a carousel, with every stack as one row showing its cap pips and *in bag / owned* | Up and down move between rows, right adds, left removes. Q/E (or the shoulder buttons) switch bag, T marks it to travel, R renames it and N makes a new bag |
| **D: deckboxes, split editor, shelves** | B's **Bags** tab of deckboxes and B's **Cabinet** tab of shelves, with A's filter chips. Opening a box goes to A's split view: the bag rail on the left, the shelves in the middle, the contents panel on the right | Click a shelf tile to add a copy, and press − in the contents panel to remove one. A filter fades the tiles that don't match rather than hiding them, so the shelves keep their shape |

The right-hand column is not part of any variant. It prints the whole state, and its buttons lustre
one copy from the open bag (so you can watch the bag go short or invalid without being edited), fire
a random tile, or make a new bag.

`[` and `]`, or the bottom bar, switch variant. It opens on D.

## Running it

```bash
source .env
"$GODOT" --path test/prototypes/230-cabinet-bags
# or render every variant to a directory outside the repo, then quit:
"$GODOT" --path test/prototypes/230-cabinet-bags -- /abs/path/to/out
```

## What it answered

**D.** The bag screens take a part from each of A and B:

- **Choosing bags** is B's deckbox overview. Each bag is a box showing a fan of its tiles, its size,
  its status and its travel toggle. The shortlist count sits above the boxes.
- **Editing a bag** is A's split view. The bag rail stays on the left, so you can switch bags and
  mark them to travel without leaving. The open bag's contents, meter, status and missing tiles are
  on the right.
- **The cabinet** is B's shelves everywhere: one row per clay, one column per glaze and atmosphere,
  with lustred stacks listed under their base tile in the same cell. A's filter chips (All, Forest,
  Flame, Lustred) fade the tiles that don't match. The Cabinet tab and the editor's middle pane
  show the same shelves, so the layout is learned once.

C's controller list was not chosen as a layout. Its controls carry over to D instead: the d-pad
moves focus across the shelves, a face button adds a copy and another removes one, the shoulder
buttons switch bag, and a face button marks the bag to travel. The prototype doesn't build this; D
here is mouse-first.

