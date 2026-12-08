# Shrine Offerings Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** The player makes an offering. Selecting a shrine opens an action ring with **Offer**, **Pull out** and **Carry**. Offer opens a fruit picker. The fruit shows on the shrine, and the ring's caption reads what it holds.

**Architecture:**
- **The shrine joins M3's action ring.** `plain_shrine.tres` gains an `ActionRingSpec`. Because a piece with a ring opens it instead of lifting, the shrine's direct lift moves onto **Carry** with no new rule.
- **The realm registers the verbs** and reads the shrine only through its `vessel()` capability (`adr/0018`).
- **The vessel draws its own fruit** (`adr/0019`). `BoardPiece.redraw` only tells it where the shrine's top is.

**Tech Stack:** Godot 4.7.2, GDScript, GUT 9.7.1.

**Spec:** decisions on map [#249](https://github.com/snackpackgames/cosmicparade/issues/249):
[#258](https://github.com/snackpackgames/cosmicparade/issues/258) making and pulling an offering, and
[#251](https://github.com/snackpackgames/cosmicparade/issues/251) part-used fruit.
It builds on `documentation/plans/2026-12-08-spirits-and-the-parade-plan.md`, Tasks 3 and 5 (`FruitStock`, `Vessel.parades_left`, and `Realm.fruit_stock` and `pass_parade()`).

## Global Constraints

- **The shrine's ring** is `[&"offer", &"pull_out", &"carry"]`, labelled "Offer", "Pull out" and "Carry".
- **Pull out** is refused with `"Empty"` when the vessel holds nothing.
- **The ring's caption** reads `"<fruit_name> · N parades left"`, or `"… · 1 parade left"` for one, or `"Empty"`. A piece with no vessel has no caption.
- **The fruit picker:**
  - its title is `"Offer to the shrine"`;
  - there is one row per `Realm.FRUITS`, reading `"%s ×%d"` (name and whole count), plus `" · +%d parades"` when spare parades are held;
  - a row with nothing to offer is disabled with the tooltip `"None in stock"`;
  - the picker closes on choose, `ui_cancel` or `realm_cancel`.
- **Offering:**
  - it takes a whole fruit when one is held, otherwise the spare parades (`FruitStock.take_for_offer`);
  - **a full shrine swaps**, so the old offering goes back with its parades left (`give_back`);
  - the offering takes effect on the next parade tick, so nothing is judged at once.
- **Pull out** gives the offering back with its parades left and empties the vessel.
- **Redrawing after an offer:** after an offer, a swap or a pull out, `board.zones = state.zones()`, every board hex is rebuilt, and `_refresh_view()` runs. Spirits move only on a tick.
- **The fruit on the shrine:**
  - a `SphereMesh` of radius 0.18, in `TileColours.domain(fruit.domain)`, sitting 0.2 above the top of the shrine's prism;
  - it is visible exactly while the vessel holds an offering.
- **While the picker is open, the realm ignores its own input.**
- `debug_empty_vessel` (`8`) is unchanged.

## Review Focus

1. **Swapping in the same fruit a shrine already holds.** It still swaps: the part-used fruit returns and merges, and a whole one goes in. Tested by `test_offering_the_same_fruit_again_swaps_and_merges`.
2. **Offering with only spare parades left.** A part-used offering goes in, and the caption shows its parades. Tested by `test_an_offer_with_no_whole_fruit_uses_the_spare_parades`.
3. **Pulling out an empty shrine through the ring.** The verb is disabled, so nothing happens. Tested by `test_pull_out_is_disabled_on_an_empty_shrine`.
4. **A visitor's shrine is pulled out.** The visitor leaves on the next tick. Tested by `test_pulling_out_sends_the_visitor_away_on_the_next_parade`.
5. **Tests that lifted a shrine by pressing `realm_lift_or_place`.** That press now opens the ring, so they move to `lift_under_cursor()` or **Carry**. Covered by running the full suite in Step 4.

---

## Phase 1: Offer and pull out at a shrine

### Task 6: The shrine's ring, the fruit picker and the fruit on the shrine

**Files:**
- Create: `ui/fruit_picker/fruit_picker.gd`, `ui/fruit_picker/fruit_picker.tscn`
- Modify:
  - `ui/action_ring/action_ring.gd` (caption);
  - `data/realm/shrine/plain_shrine.tres` (`actions`);
  - `realm/influence/vessel.gd` (it becomes a `Node3D` that draws its fruit);
  - `realm/board/board_piece.gd` (`redraw` places the vessel), and `realm/board/prism_stack.gd`, but only if it lacks a top-height read;
  - `realm/realm.gd` and `realm/realm.tscn` (`%FruitPicker` under `HUD`).
- Test: create `test/unit/ui/fruit_picker/test_fruit_picker.gd` and `test/unit/realm/test_shrine_offering.gd`, and modify `test/unit/ui/action_ring/test_action_ring.gd`.

**Interfaces:**
- Consumes: `FruitStock`, `Vessel.accept_offering(fruit, parades)` and `parades_left`, and `Realm.fruit_stock`, `Realm.FRUITS` and `Realm.pass_parade()`, all from the sibling plan.
- Produces:
  - `ActionRing.open(at: Vector2, entries: Array[ActionRingEntry], caption: String = "")`. A non-empty caption shows in a `Label` centred above the ring, and `func caption() -> String` returns it.
  - **Refusals take the piece.** A `refusal` callable passed to `Realm.register_ring_action` now takes the piece, `func(piece: BoardPiece) -> String`. Update the existing Summon and Parade registrations to `func(_piece: BoardPiece) -> String`.
  - `class_name FruitPicker extends Control`, with `signal chosen(fruit: Fruit)`, `signal closed`, `func open(stock: FruitStock, fruits: Array[Fruit]) -> void`, `func close()`, `func is_open() -> bool` and `func row_for(fruit: Fruit) -> Button`.
  - `Vessel extends Node3D`, with `func place_at(top: Vector3) -> void` and `func fruit_mesh() -> MeshInstance3D`.
  - On `Realm`: `func offer(piece: BoardPiece, fruit: Fruit) -> void` and `func pull_out_offering(piece: BoardPiece) -> void`. `is_modal_open()` also covers the picker.

- [ ] **Step 1: Write the failing tests.** These are realm-level unless noted; aim the cursor at a shrine placed at `(-2,0)`.
  - `test_a_shrine_opens_offer_pull_out_and_carry` (the labels in order).
  - `test_an_empty_shrine_reads_empty`: `action_ring.caption() == "Empty"`.
  - `test_pull_out_is_disabled_on_an_empty_shrine`: the button is disabled, and its tooltip is `"Empty"`.
  - `test_offer_opens_the_picker_and_a_choice_fills_the_shrine`:
    - choose Offer, then emit `chosen(moss_plum)`;
    - the vessel holds a Moss Plum with `parades_left == 3`, and `fruit_stock.whole(moss_plum) == 3`;
    - reopening the ring shows `"Moss Plum · 3 parades left"`.
  - `test_a_full_shrine_swaps_and_returns_the_old_fruit_part_used`:
    - offer a Moss Plum, call `pass_parade()`, then offer an Ember Fig;
    - the vessel holds the Ember Fig, and `fruit_stock.spare(moss_plum) == 2`.
  - `test_offering_the_same_fruit_again_swaps_and_merges`: offer a Moss Plum, pass, then offer a Moss Plum again. `whole == 2`, `spare == 2`, and `parades_left == 3`.
  - `test_an_offer_with_no_whole_fruit_uses_the_spare_parades`: set whole to 0 by offering, then `give_back(plum, 2)`. The next offer gives `parades_left == 2`.
  - `test_pull_out_returns_the_fruit`: `spare == 3` merges, so `whole` is back to 4, and the vessel is empty.
  - `test_pulling_out_sends_the_visitor_away_on_the_next_parade`: offer and pass, and the Warden is `VISITING`. Pull out and pass, and it is `AWAY`.
  - `test_carry_lifts_the_shrine` and `test_lift_or_place_over_a_shrine_opens_its_ring`.
  - `test_the_fruit_shows_only_while_held`: `vessel().fruit_mesh().visible` follows offer and pull out.
  - In `test_fruit_picker.gd`:
    - rows read `"Moss Plum ×4"`;
    - with spare parades the row reads `"Moss Plum ×4 · +2 parades"`;
    - a row with nothing is disabled with `"None in stock"`;
    - `ui_cancel` closes it.
  - In `test_action_ring.gd`: `test_a_caption_shows_above_the_ring`.
- [ ] **Step 2: Confirm they fail.**
- [ ] **Step 3: Implement.**
  - The picker follows `Workbench`'s modal shape: a backdrop, a centred panel, and focus on the first enabled row.
  - `open_ring_under_cursor` passes `_ring_caption(occupant)`, which reads `occupant.vessel()` and never the piece's type.
- [ ] **Step 4: Confirm they pass**, with `bash scripts/import.sh`, then `bash scripts/test.sh realm` and `bash scripts/test.sh ui`. Then run the full suite, and move any older test that lifted a shrine by pressing `realm_lift_or_place` to `lift_under_cursor()` (Review Focus 5). Run `bash scripts/lint.sh` and `bash scripts/assign-uids.sh`.
- [ ] **Step 5: Commit.** `git commit -m "feat: offer fruit at a shrine from its ring"`
