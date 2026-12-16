# What do the Inventory menu and its Storeroom tab look like?

Built while resolving
[Prototype the Inventory menu and its Storeroom tab](https://github.com/snackpackgames/cosmicparade/issues/328).
That ticket's resolution comment is the authoritative record of the decision. This file says what the
code does and how to run it again.

## What it builds

A flat mock of the realm board with the carry verb, under three Inventory shells and a fourth that combines them. Everything below was
settled on map [#324](https://github.com/snackpackgames/cosmicparade/issues/324) before the prototype
was built:

- The **Storeroom** counts unplaced furniture and shrines per definition, with no capacity. Shrines are
  a held count: shrine capacity only limits how many stand at once. The placeholder set is 3 of each
  furniture piece and 2 shrines, and refill resets to it (#325).
- A lift from the Storeroom takes the piece out of the count, and cancel puts it back. **Stow** is a
  third way out of a carry. Displaced pieces return automatically and visibly, and a shrine's offering
  is pulled out on the way in (#326).
- **Inventory** is the unified menu, one tab per store. Only the Storeroom tab is built; Cabinet and
  Pantry show as later tabs (#327).

| Variant | Shell | During a carry | Returns fly to |
|---|---|---|---|
| **A: full-screen menu** | A HUD button opens a modal over a dimmed board: tabs, a grid of cards with counts, and a detail pane with criteria and a Lift button | The menu closes on lift, so the board is clear | The HUD button |
| **B: tray** | A hotbar along the bottom with a vertical tab strip and one slot per piece, each with a count badge. Hovering raises a card with the criteria | The tray stays open. Clicking another slot swaps the held piece | The piece's own slot |
| **C: drawer** | A list down the right, one row per piece, expanding in place to criteria and a Lift button | The drawer folds to a rail naming the held piece, how to end the carry, and every count as a chip | The rail's chip, or the row's count |
| **D: menu that pins** | A, B and C together. A's full menu is the hub, and its **Pin as tray** and **Pin as drawer** buttons set the player's standing shell. The pinned tray or drawer has **Full menu** and **Minimize** buttons; minimizing unpins and leaves A's HUD button | Lifting from the full menu returns to the pinned shell, which behaves as B or C does | Whatever shell is showing |

The board's own controls are the same in every variant: click a piece to lift it, click to place,
right-click or Esc to cancel, R to rotate, X to stow (a placeholder binding), I to open or close the
Inventory. Placement is mocked: footprints can't overlap, the Standing Stone must sit on the edge,
and a shrine needs free capacity.

The right-hand column is not part of any variant. It prints the whole state, and its buttons refill
the Storeroom, Swell, add a spare shrine (to reach "in stock but capacity full"), offer fruit, and
place a wing that displaces the outer pieces.

`[` and `]`, or the bottom bar, switch variant. It opens on D.

## Running it

```bash
source .env
"$GODOT" --path test/prototypes/328-inventory-storeroom
# or render every variant to a directory outside the repo, then quit:
"$GODOT" --path test/prototypes/328-inventory-storeroom -- /abs/path/to/out
```

## What it answered

**D**, with the tray pinned by default. The full menu is the hub. From it the player pins a tray or
a drawer as their standing Inventory, and the pinned shell has Full menu and Minimize buttons.
Minimize unpins, leaving A's HUD button. Closing the full menu, or lifting from it, returns to
whatever is pinned.

- **During a carry**, the full menu closes on lift, the tray stays open, and the drawer folds to a
  rail. Clicking another slot **swaps**: the held piece is cancelled (back to the Storeroom, or to
  where it stood on the board), and the new one is lifted.
- **Shrines** are one more entry beside the furniture, with how many stand against capacity.
- **Edges**: an entry at 0 stays listed, dimmed, with "None left". A shrine blocked by capacity is
  dimmed with the reason and can't be lifted.
- **Returns** arc from the board into the showing shell's slot or count, which pulses. The count
  changes at once.

The resolution comment on the ticket is the record.
