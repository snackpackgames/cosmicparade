# How does a spirit roam the realm, and what does interacting offer?

Built while resolving
[Prototype how a spirit roams the realm and what interacting offers](https://github.com/snackpackgames/cosmicparade/issues/256).
That ticket's resolution comment is the authoritative record of the decision. This file says what the
code does and how to run it again.

## What it builds

A mock radius-3 realm with domain patches and heights: Forest steps up, Flame stands tallest, Wetland
and Grassland stay low. It has a west shrine, an east shrine and the Altar, plus three placeholder
spirits:

- **Moss Warden**, visiting, drawn by the west shrine, at bond tier II;
- **Ember Kit**, summoned with 2 parades left, at tier I;
- **Reed Heron**, an unmet **outline** at the east shrine.

These rules were decided before the prototype was built
([#250](https://github.com/snackpackgames/cosmicparade/issues/250),
[#254](https://github.com/snackpackgames/cosmicparade/issues/254),
[#255](https://github.com/snackpackgames/cosmicparade/issues/255)):

- **Presence:** visiting and summoned spirits behave the same, and gifting and lustring need the spirit present.
- **Gifts:** one gift per spirit per parade, and a taste is revealed the first time that gift is given.
- **Bond:** tiers at 0, 100 and 300 points, with gifts worth +10, +25 or +50 by taste.
- **Lustre supply:** a spirit lustres up to its tier per parade.

Three variants. Each pairs a way of moving with a way of interacting and a way of reading state:

| Variant | Movement | Interaction | State | Outline |
|---|---|---|---|---|
| **A: hex hops + action ring** | Hops hex to hex in an arc, weighted to its liked domain. A visitor stays within 3 hexes of its shrine | A ring around the spirit: **Gift ▸** opens a second ring of gifts, and **Bond** opens a popover | A ground disc: green for visiting, gold for summoned | A still ghost beside its shrine |
| **B: free glide + docked card** | Glides continuously to points on liked-domain hexes, riding the ground's height, and pauses | A card docked on the left with everything: bond, lustres left, every taste or ???, and a Give button per gift | An icon over the head: ◌ for visiting, ✦ for summoned with parades left | Waits beyond the board's edge, past its shrine |
| **C: tethered + bubble + drag** | Drifts within 2 hexes of the shrine that drew it and returns to it every third move. A summoned spirit attends the Altar | A speech bubble over the spirit. **Gifts are dragged** from the hotbar onto a spirit | A thread to its shrine for a visitor, a gold halo for a summoned spirit | Flickers beside its shrine |

**The right column:**
- passes a parade (or press `P`): gifts and lustre supply reset, and the summon counts down;
- toggles the east shrine's Wetland burgeon, which makes the outline arrive on the next parade;
- mocks the Altar's Lustre tab, to show the per-parade supply;
- prints the full state.

## Run it

```bash
source .env
"$GODOT" --path test/prototypes/256-spirit-roaming
```

Left and right arrows, or the bottom bar, switch variants.

To render each variant with Moss Warden selected, pass an output directory:

```bash
"$GODOT" --path test/prototypes/256-spirit-roaming --resolution 1600x900 -- /abs/out/dir
```

## What it answered

**Variant B was chosen whole:**
- **Movement:** spirits glide continuously over the ground, not hex to hex. Each walks to a point on a
  hex of the domain it likes, rides the ground's height, pauses, and picks again. A summoned spirit
  roams anywhere.
- **Interaction:** selecting a spirit docks one card holding everything: name, state, bond tier,
  a progress bar and "% to the next tier", lustres left this parade, every gift's discovered taste
  (or ???), and a Give button per gift, disabled once the spirit has had its gift this parade. This
  departs from the action ring that pieces use.
- **State readability:** an icon and name float over each head: ◌ for visiting, ✦ for summoned with
  its parades left. The selected spirit gets a ring at its feet.
- **The outline:** an unmet spirit waits **beyond the board's edge**, past the shrine whose fruit
  draws it, marked "?". Selecting it docks a short hint card, not its condition.

A was rejected: hex hops and a ring of verbs. So was C: shrine tethers, a speech bubble and dragged
gifts.
