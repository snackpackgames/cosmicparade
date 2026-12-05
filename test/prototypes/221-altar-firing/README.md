# How should firing a tile at the Altar behave?

Built while resolving
[Prototype firing a tile at the Altar](https://github.com/snackpackgames/cosmicparade/issues/221).
That ticket's resolution comment is the authoritative record of the decision. This file says what the
code does and how to run it again.

## What it builds

A flat 2D mock of the realm: the Altar, the shrines whose influence reaches it, and a right-hand
column that shows the shrine toggles, the material stock, the bag and the raw state. Three
structurally different flows sit on top. Cycle them with the bottom bar or the `←` and `→` keys.

| Variant | Opening the Altar, without colliding with carry | Fire | Lustre |
|---|---|---|---|
| **A: action ring + workbench** | Click raises a ring of verbs; Carry is one of them | One modal with clay, glaze and fuel columns side by side, and both faces previewed | A tab in the same modal |
| **B: press or drag + step by step** | A quick click opens; pressing and dragging carries | A drawer beside the realm that walks clay → glaze → fuel → fire, with one tile you turn over | The same drawer: tile → lustre → confirm |
| **C: select + catalogue** | Click selects the Altar like furniture; a context bar holds its verbs | A catalogue of every tile your stock and shrines allow (clay × glaze × atmosphere); pick a tile, then a fuel | A bag list with lustre buttons on each unlustred row |

All three use the same rules, which were settled before the prototype was built:

- **Firing** (#219): clay + glaze + fuel make one tile, immediately and deterministically, and all
  three are consumed.
- **Lustring** (#218, #219): a separate, free action that puts a permanent lustre on an unlustred bag
  tile. Lustres come from the placeholder Moss Warden at bond tier 1.
- **Shrine locks** (#220): a clay is locked unless a shrine of each of its domains reaches the Altar.
  Toggle the shrines to watch clays lock and unlock.

The material text stands in for `describe()` output (#216) and is not the real placeholder set (#227).

## What it answered

- **Variant A's action ring opens the Altar.** Carry is one verb on the ring beside Summon, Fire and
  Lustre, so opening the Altar never collides with picking it up. A ring of verbs also suits a
  controller.
- **Fire and Lustre share A's workbench**, with Lustre as a tab.
- **The Fire tab offers two views of the same choice:**
  - A's **slot columns**, for experimenting and seeing outcomes.
  - C's **catalogue**, for experienced players. It fires a chosen tile **×N** as N one-tile firings
    in a row.
- **The workbench reopens on the view used last.**

## Running it

```bash
source .env
"$GODOT" --path test/prototypes/221-altar-firing
```
