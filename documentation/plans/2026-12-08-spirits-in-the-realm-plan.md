# Spirits in the Realm Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** The player sees and uses spirits:
- spirits glide over the realm, and an unmet one waits as an outline past its shrine;
- selecting one docks a card with its bond and gifts;
- Summon at the Altar calls a met spirit, and only a summoned spirit lustres tiles at the workbench;
- a roster screen lists every spirit, met or not.

**Architecture:**
- **A `Spirit` node is built from a `SpiritRecord`'s definition** (`adr/0020`). The recipe is `SpiritDefinition`, and the node stands in the scene.
- **One `SpiritLayer` node under the realm keeps the nodes in step with the circle** after a tick or a summon. It never moves a spirit between states; `SpiritCircle` does that.
- **Roaming is cosmetic realm-time motion**, never on the parade clock (`adr/0009`). It reads the board through a small `SpiritGround` adapter, so `spirits/` reads realm types and realm reads spirits only from the scene layer (`adr/0028`).
- **The card, the summon picker and the roster screen are modal**, as M3's workbench and cabinet screens are. They close on `ui_cancel` and `realm_cancel`, and block realm input while open.

**Tech Stack:** Godot 4.7.2, GDScript, GUT 9.7.1.

**Spec:** decisions on map [#249](https://github.com/snackpackgames/cosmicparade/issues/249):
- [#256](https://github.com/snackpackgames/cosmicparade/issues/256), roaming and the docked card. Its prototype is `test/prototypes/256-spirit-roaming/` (variant B), on the branch `research/256-spirit-roaming-prototype`.
- [#257](https://github.com/snackpackgames/cosmicparade/issues/257), Summon and the Lustre tab.
- [#255](https://github.com/snackpackgames/cosmicparade/issues/255), bond and gifts.
- [#262](https://github.com/snackpackgames/cosmicparade/issues/262), the roster screen.
- [#252](https://github.com/snackpackgames/cosmicparade/issues/252), layer 17.

It builds on `documentation/plans/2026-12-08-spirits-and-the-parade-plan.md`, in particular `SpiritCircle`, `SpiritRecord`, `SpiritStock`, `SpiritRules`, `SpiritRoster`, `Realm.circle` and `Realm.pass_parade()`.

## Global Constraints

- **Physics:** layer 17 is named `spirit` (`3d_physics/layer_17="spirit"`). A spirit's pick body uses `collision_layer = 1 << 16` and `collision_mask = 0`.
- **Roaming** (from variant B):
  - speed is 0.9 units per second, with a pause of 0.8 to 2.5 s at each target;
  - a target is a random point within 0.5 of the centre of a random hex whose `Elevation.zone_counts` includes the spirit's domain. With no such hex, any board hex is used, and a summoned spirit picks from any board hex;
  - height eases toward the target hex's `HexSpace.top_height()` at a rate of `delta * 8`.
- **Where a spirit appears:**
  - a visitor appears on its shrine's first hex, and a summoned spirit on the Altar's first hex;
  - an **outline** stands at height 0 on the first hex off the board, walking out from its shrine along the hex direction nearest the vector from the origin to the shrine.
- **The tag** is a billboarded `Label3D` 1.0 above the spirit. It reads `"◌ %s"` for a visitor, `"✦ %s · %d"` for a summoned spirit with its parades left, and `"?"` for an outline. Its colour is `Color(0.45, 0.9, 0.6)`, `Color(1.0, 0.8, 0.35)` or `Color(0.8, 0.85, 1.0)` respectively. An outline's body has alpha 0.35.
- **The selection ring** is a `TorusMesh` at the spirit's feet, with inner radius 0.38 and outer radius 0.46.
- **The card's copy, exact:**
  - **State:** `"Visiting"`, `"Summoned · %d parades left"` (or `"… · 1 parade left"`) or `"Away"`.
  - **Bond:** `"Bond  %s"` (Roman numerals), with a `ProgressBar` from 0 to 1. Under it, `"%d%% of the way to tier %s"`, or `"Highest tier reached"`.
  - **Lustres** (summoned only): `"✦ Lustres this parade: %d of %d (at the Altar)"`.
  - **Gifts:** a header `"Gifts"`. Each gift's row shows:
    - a mark and its name: `"♥ "` loved, `"♡ "` liked, `"· "` neutral, or `"?  "` unknown;
    - the taste word: `"Loved"`, `"Liked"`, `"Neutral"` or `"???"`;
    - a `"Give (%d)"` button, disabled with `SpiritCircle.gift_refusal` as its tooltip.

    Once gifted, `"Gifted this parade ✓"` shows.
  - **An outline:** the title `"An outline at the realm's edge"` and the hint `"Something waits past the %s shrine. Its fruit is right; the ground around the shrine isn't, yet."`. The compass word names the hex direction nearest the vector from the origin to the shrine's centre, the same direction `beyond_edge` walks. Measured by the angle of `(x, -z)`, the six directions sit at 30°, 90°, 150°, 210°, 270° and 330°, named `north-east`, `north`, `north-west`, `south-west`, `south` and `south-east`.
- **Selecting a spirit:**
  - `realm_lift_or_place` over a spirit selects it before any ring or lift, as long as the player isn't carrying;
  - **with the mouse**, a ray on the spirit layer finds it;
  - **otherwise**, the spirit standing on the cursor's targeted hex is chosen, nearest to the hex centre.
- **`debug_raise_bond` (`-`)** raises the selected, met spirit's bond to the next tier's threshold, and does nothing at the top tier.
- **Summon at the Altar:**
  - the ring's refusal is `"No spirits met yet"` when none is met, then `"No flower arrangement"` when none is held;
  - the picker's header reads `"Summon burns 1 flower arrangement · %d held"`;
  - each met spirit gets a row `"%s · %s · Bond %s"` (name, state word, tier) with a **Summon** button, disabled with `summon_refusal` as its tooltip.
- **The Lustre tab:**
  - left: `"Summoned spirits"`, one button per summoned spirit reading `"%s · %d left"`, each disabled with `"No lustres left this parade"` when spent;
  - then the selected spirit's lustres, each disabled with `SpiritCircle.lustre_refusal`;
  - then the cabinet stacks;
  - with none summoned, the tab reads `"No summoned spirit. Summon one at the Altar."`.
  - **Refusals:** `"Only a summoned spirit lustres"`, `"Needs bond tier %s"`, `"No lustres left this parade"`.
- **The roster screen:**
  - **Opening:** `realm_roster` on `KEY_J` and `JOY_BUTTON_START`, and a HUD button `"Spirits"`.
  - **Counter:** `"%d of %d met"`.
  - **List rows:** a met spirit reads `"%s · %s · %s"` (name, state word, tier). An unmet spirit reads `"?"`, or `"? · Waiting at a shrine"` while it is an outline.
  - **Detail of a met spirit:** the card, with its Give buttons only while present, then:
    - `"Comes for: %s"`, using `AttractionCondition.describe()`;
    - `"Lustres"`, with one line per lustre: `"%s  %s"` (Roman tier and name), plus `" · locked"` above its tier;
    - `"Boon: projects %s"`;
    - `"Summon at the Altar · 1 arrangement"`.
  - **Detail of an unmet spirit:** `"Not yet met"`, or the outline hint.
- **New `class_name` scripts:** run `bash scripts/import.sh`. **Hand-written scenes:** run `bash scripts/assign-uids.sh`.

## Review Focus

1. **A selected spirit leaves on a tick.** The card closes, and nothing reads the freed node. Tested in Task 8 (`test_a_selected_spirit_that_leaves_closes_its_card`).
2. **Summoning a visitor.** Its node is kept, not rebuilt: it walks on with a new tag and a summoned boon. Tested in Task 9 (`test_summoning_a_visitor_keeps_its_node`).
3. **A spent summoned spirit at the Lustre tab.** Its button is disabled with its reason, and lustring with it is refused. Tested in Task 9 (`test_a_spent_spirit_cannot_lustre`).
4. **A spirit standing on the Altar's hex.** Selecting picks the spirit and the Altar ring stays shut. Once the spirit moves off, the ring opens as before. Tested in Task 8 (`test_a_spirit_on_a_piece_is_selected_first`).
5. **The roster key mid-carry.** It does nothing while carrying, as no screen opens mid-carry. Tested in Task 10 (`test_the_roster_never_opens_mid_carry`).

---

## Phase 1: Spirits roam the realm

### Task 7: `Spirit`, `SpiritGround`, `SpiritLayer`, and layer 17

**Files:**
- Create: `spirits/spirit.gd`, `spirits/spirit.tscn`, `spirits/spirit_ground.gd`, `spirits/spirit_layer.gd`
- Modify:
  - `common/hex_coordinates.gd` (`hex_at`);
  - `project.godot` (layer 17 name) and `test/unit/test_project_settings.gd` (`17: "spirit"`);
  - `realm/realm.gd` and `realm/realm.tscn` (a `%Spirits` node using `spirit_layer.gd`).
- Test: create `test/unit/spirits/test_spirit.gd`, `test/unit/spirits/test_spirit_ground.gd` and `test/unit/realm/test_realm_spirits.gd`, and modify `test/unit/common/test_hex_coordinates.gd`.

**Interfaces:**
- Consumes: `SpiritRecord`, `SpiritCircle` and `Realm.pass_parade()` / `parade_passed` from the sibling plan.
- Produces:
  - `HexCoordinates.hex_at(point: Vector3) -> Vector2i`, the inverse of `center_of`, using cube rounding.
  - `class_name SpiritGround extends RefCounted`:
    - `_init(board: RealmBoard, state: RealmState)`;
    - `func hexes_of(domain: Domain.Kind) -> Array[Vector2i]` and `func all_hexes() -> Array[Vector2i]`;
    - `func height_at(hex: Vector2i) -> float`, which is 0 off the board;
    - `func beyond_edge(shrine_hex: Vector2i) -> Vector2i` and `func compass(shrine_hex: Vector2i) -> String`.
  - `class_name Spirit extends Node3D`:
    - `const SPEED := 0.9`;
    - `var record: SpiritRecord`, `var outline: bool` and `var rng := RandomNumberGenerator.new()`;
    - `func configure(new_record: SpiritRecord, ground: SpiritGround, as_outline: bool) -> void`;
    - `func refresh() -> void`, which reads the record again for the tag;
    - `func roam(delta: float) -> void`, called from `_process` and from tests;
    - `func hex() -> Vector2i`, `func tag_text() -> String` and `func set_selected(on: bool) -> void`.
  - `class_name SpiritLayer extends Node3D`:
    - `func sync(circle: SpiritCircle, ground: SpiritGround, altar_hexes: Array[Vector2i]) -> void`. It keeps a node per present record and one per record with an `outline_shrine`, **keeping existing nodes**. A node whose role changed (outline to present, or back) is replaced. It frees the rest, and positions only the new ones;
    - `func spirit_for(record: SpiritRecord) -> Spirit` and `func spirits() -> Array[Spirit]`;
    - `func spirit_on_hex(hex: Vector2i) -> Spirit` and `func spirit_under_pointer(camera: Camera3D, point: Vector2) -> Spirit`.
  - `Realm` calls `spirit_layer.sync(...)` at the end of `pass_parade()`, and has `var spirit_ground: SpiritGround`.

- [ ] **Step 1: Write the failing tests.**
  - `test_hex_at_inverts_center_of`, over `HexCoordinates.disc(Vector2i.ZERO, 6)`.
  - `test_tags`: check the three tag texts and colours from *Global Constraints*.
  - `test_roaming_moves_toward_the_target_at_speed`: with a seeded `rng`, `roam(0.5)` moves at most 0.45 on the flat.
  - `test_roaming_eases_to_the_ground_height`.
  - `test_ground_hexes_of_a_domain` and `test_beyond_edge_is_the_first_hex_off_the_board`: from `(-2,0)` on the radius-3 board, it is `(-4,0)`.
  - `test_compass`: `(-2,0)` is `"north-west"` and `(2,0)` is `"south-east"`.
  - At realm level:
    - `test_a_tick_brings_the_warden_onto_its_shrine`: after a fed tick, `spirit_layer.spirit_for(warden)` exists and stands on `(-2,0)`;
    - `test_an_outline_waits_beyond_the_board`: the Cairn Owl's node has `outline == true` and stands on a hex the board lacks;
    - `test_a_departed_spirit_is_freed`;
    - `test_a_spirit_is_on_the_spirit_layer`.
  - In `test_project_settings.gd`, the expected layer 17 is `"spirit"`.
- [ ] **Step 2: Confirm they fail. Step 3: Implement.** The body is a `CapsuleMesh` (radius 0.18, height 0.6) in the definition's colour, and its pick shape is a matching `CapsuleShape3D`. **Step 4:** run `bash scripts/import.sh`, then `bash scripts/test.sh spirits`, `bash scripts/test.sh realm` and the full suite. **Step 5: Commit.** `git commit -m "feat: spirits roam the realm and outlines wait at its edge"`

---

## Phase 2: Select a spirit and give it gifts

### Task 8: The docked card, selection, gifts, and the bond debug key

**Files:**
- Create: `ui/spirit_card/spirit_card.gd`, `ui/spirit_card/spirit_card.tscn`
- Modify: `realm/realm.gd` (selection, `raise_bond()`), `realm/realm.tscn` (`%SpiritCard` under `HUD`, docked left), `spirits/spirit.gd` (selection ring)
- Test: create `test/unit/ui/spirit_card/test_spirit_card.gd` and `test/unit/realm/test_realm_spirit_selection.gd`, and modify `test/unit/ui/workbench/test_workbench_lustre.gd`.

**Interfaces:**
- Consumes: Task 7 (`Spirit`, `SpiritLayer`), plus `SpiritCircle.give`, `gift_refusal`, `add_bond`, `tier_of` and `lustres_left`, and `SpiritRules.progress`.
- Produces:
  - `class_name SpiritCard extends PanelContainer`:
    - `signal give_requested(gift: Gift)` and `signal closed`;
    - `func show_record(record: SpiritRecord, circle: SpiritCircle, stock: SpiritStock, roster: SpiritRoster, with_gifts: bool = true) -> void` and `func show_outline(hint: String) -> void`;
    - `func close() -> void` and `func is_open() -> bool`;
    - `func lines() -> PackedStringArray` (every label's text, in order) and `func give_button(gift: Gift) -> Button`.
  - On `Realm`:
    - `func select_spirit(spirit: Spirit) -> void`, `func selected_spirit() -> Spirit`, `func deselect_spirit() -> void` and `func select_spirit_at_cursor() -> bool`;
    - `func outline_hint(record: SpiritRecord) -> String`;
    - `raise_bond()` now acts on the selected spirit (*Global Constraints*), and `is_modal_open()` covers the card.

- [ ] **Step 1: Write the failing tests.**
  - `test_a_visitor_card`: the lines include `"Moss Warden"`, `"Visiting"`, `"Bond  I"` and `"0% of the way to tier II"`, but no lustre line.
  - `test_a_summoned_card_shows_lustres`: `"✦ Lustres this parade: 1 of 1 (at the Altar)"`.
  - `test_unknown_tastes_read_question_marks_until_given`: before giving, `"?  Sun Daisy"` and `"???"`. After giving, `"♥ Sun Daisy"` and `"Loved"`.
  - `test_give_once_per_parade`: after one gift, every Give button is disabled with `"Gifted this parade"`, and `"Gifted this parade ✓"` shows.
  - `test_an_outline_card`: the hint for a shrine at `(-2,0)` is `"Something waits past the north-west shrine. Its fruit is right; the ground around the shrine isn't, yet."`.
  - At realm level:
    - `test_lift_or_place_over_a_spirit_selects_it`;
    - `test_a_spirit_on_a_piece_is_selected_first`;
    - `test_a_selected_spirit_that_leaves_closes_its_card`: empty its shrine and pass a parade;
    - `test_cancel_closes_the_card`;
    - `test_debug_bond_raises_the_selected_spirit_one_tier`.
  - In `test_workbench_lustre.gd`, replace the assertion that `-` raises `realm.kiln.bond_tier` with `test_debug_bond_needs_a_selected_spirit`: with nothing selected, `-` changes no record.
- [ ] **Step 2: Confirm they fail. Step 3: Implement.** The card docks at the left edge (`position = Vector2(16, 60)`, `custom_minimum_size.x = 350`) and puts focus on its first enabled Give button. **Step 4:** run `bash scripts/import.sh`, then `bash scripts/test.sh ui`, `bash scripts/test.sh realm` and the full suite. **Step 5: Commit.** `git commit -m "feat: select a spirit and give it gifts"`

---

## Phase 3: Summon at the Altar and lustre with a summoned spirit

### Task 9: The summon picker, per-spirit lustring, and retiring M3's bond stand-in

**Files:**
- Create: `ui/summon_picker/summon_picker.gd`, `ui/summon_picker/summon_picker.tscn`
- Modify:
  - spirits and tiles: `spirits/spirit_circle.gd` (lustring), `tiles/kiln.gd`, `tiles/tile_roster.gd` and `data/tiles/tile_roster/placeholder.tres`;
  - the workbench: `ui/workbench/lustre_bench.gd` and `ui/workbench/workbench.gd`;
  - the realm: `realm/realm.gd` and `realm/realm.tscn` (`%SummonPicker`);
  - every test that reads `TileRoster.lustre_list` or `Kiln.bond_tier`.
- Test: create `test/unit/ui/summon_picker/test_summon_picker.gd` and `test/unit/realm/test_realm_summon.gd`, and modify `test/unit/spirits/test_spirit_circle.gd`, `test/unit/tiles/test_kiln.gd`, `test/unit/tiles/test_placeholder_roster.gd` and `test/unit/ui/workbench/test_workbench_lustre.gd`.

**Interfaces:**
- Consumes: Task 8 (`SpiritCard`, selection), `SpiritCircle.summon` and `summon_refusal`, and `Realm.refresh_boons()`.
- Produces:
  - `SpiritCircle`:
    - `func lustre_refusal(record: SpiritRecord, lustre: Lustre) -> String`, with the copy from *Global Constraints*. A lustre from another spirit's list is refused as `"Only a summoned spirit lustres"`;
    - `func lustre(record: SpiritRecord, kiln: Kiln, tile: Tile, chosen: Lustre) -> Tile`, which is null when refused and otherwise increments `lustres_used`.
  - `Kiln`:
    - `lustre(tile, chosen)` keeps only the unlustred and in-cabinet checks;
    - `bond_tier`, `raise_bond()`, `lustre_refusal()` and `ROMAN` are removed. Readers of `Kiln.ROMAN` switch to `SpiritRules.ROMAN`, which the sibling plan's Task 2 adds.
  - `TileRoster`: `lustre_list` and `starting_bond_tier` are removed. Tests read `load(SpiritRoster.PLACEHOLDER_PATH).lustre_lists[0]` instead, which is the Moss Warden's list.
  - `class_name SummonPicker extends Control`, with `signal chosen(record: SpiritRecord)`, `signal closed`, `func open(circle: SpiritCircle, stock: SpiritStock) -> void`, `func is_open() -> bool` and `func summon_button(record: SpiritRecord) -> Button`.
  - `Workbench.open(kiln: Kiln, reading: AltarReading, tab: StringName, circle: SpiritCircle)`, and `LustreBench.setup(kiln: Kiln, circle: SpiritCircle)` with `func spirit_button(record: SpiritRecord) -> Button`.
  - On `Realm`:
    - the `&"summon"` handler opens the picker, with the refusal from *Global Constraints*;
    - `func summon(record: SpiritRecord) -> void` calls `circle.summon`, then `refresh_boons()`, then `spirit_layer.sync(...)`, then refreshes the workbench.

- [ ] **Step 1: Write the failing tests.**
  - `test_summon_on_the_ring_is_refused_until_a_spirit_is_met`: `"No spirits met yet"`. After meeting with 0 arrangements, `"No flower arrangement"`.
  - `test_summoning_calls_the_spirit_to_the_altar`: the picker chooses the Warden. It is `SUMMONED`, its node stands on an Altar hex, and arrangements go 2 → 1.
  - `test_a_summoned_spirit_projects_from_the_altar_at_reach_2`: `realm.state.boon_zones[0].coordinates()` equals `InfluenceZone.project(FOREST, realm.state.altar_hexes(), 2).coordinates()`, a freshly derived value.
  - `test_summoning_a_visitor_keeps_its_node`.
  - `test_an_already_summoned_spirit_is_shown_but_refused`.
  - At the Lustre tab:
    - `test_the_lustre_tab_lists_summoned_spirits_first`;
    - `test_a_tier_two_lustre_needs_bond_tier_two`;
    - `test_a_spent_spirit_cannot_lustre`: after `tier` lustres, `spirit_button` is disabled with `"No lustres left this parade"`, and `circle.lustre(...)` returns null;
    - `test_a_new_parade_restores_the_lustres`;
    - `test_with_none_summoned_the_tab_says_so`.
  - `test_kiln.gd`: delete the bond-tier tests. Keep the cabinet-move, already-lustred and not-in-cabinet tests, calling `kiln.lustre(tile, chosen)`.
  - `test_placeholder_roster.gd`: the lustre loops read the spirit roster's lists.
- [ ] **Step 2: Confirm they fail. Step 3: Implement. Step 4:** run `bash scripts/import.sh`, then the full `bash scripts/test.sh`, `bash scripts/lint.sh` and `bash scripts/assign-uids.sh`. Use `grep -rn "lustre_list\b\|bond_tier" --include=*.gd .` to check that only `spirits/` and tests of it remain. **Step 5: Commit.** `git commit -m "feat: summon a spirit at the Altar to lustre tiles"`

---

## Phase 4: The spirit roster screen

### Task 10: Every spirit, met or not, on a realm hotkey

**Files:**
- Create: `ui/spirit_roster/spirit_roster_screen.gd`, `ui/spirit_roster/spirit_roster_screen.tscn`
- Modify:
  - the realm: `realm/realm.gd` and `realm/realm.tscn` (`%SpiritRosterScreen`, and a `"Spirits"` HUD button under the cabinet indicator);
  - input: `project.godot` (`realm_roster`) and `test/unit/test_project_settings.gd`.
- Test: create `test/unit/ui/spirit_roster/test_spirit_roster_screen.gd`.

**Interfaces:**
- Consumes: Task 8 (`SpiritCard.show_record`, `Realm.outline_hint`), `AttractionCondition.describe()`, `SpiritRoster.lustre_list_for` and `SpiritCircle.met_count()`.
- Produces:
  - `class_name SpiritRosterScreen extends Control`, with:
    - `signal closed` and `signal give_requested(record: SpiritRecord, gift: Gift)`;
    - `func open(circle: SpiritCircle, stock: SpiritStock, roster: SpiritRoster, hints: Dictionary) -> void`, where `hints` maps a record to its outline hint;
    - `func close()`, `func is_open() -> bool` and `func select(record: SpiritRecord) -> void`;
    - `func row_text(record: SpiritRecord) -> String`, `func counter_text() -> String` and `func detail_lines() -> PackedStringArray`.
  - `Realm.open_roster()`, which does nothing mid-carry. `is_modal_open()` covers the screen.

- [ ] **Step 1: Write the failing tests.**
  - `test_every_spirit_is_listed_and_the_unmet_are_silhouettes`: the counter reads `"1 of 3 met"`, the Warden's row reads `"Moss Warden · Visiting · I"`, and the Ember Kit's reads `"?"`.
  - `test_an_outline_row_and_its_hint`.
  - `test_a_met_spirit_shows_its_condition_lustres_and_boon`:
    - `"Comes for: Moss Plum · Forest ≥ 1"`;
    - `"I  Sap glow"` and `"II  Deep roots · locked"`;
    - `"Boon: projects Forest"`;
    - `"Summon at the Altar · 1 arrangement"`.
  - `test_give_appears_only_while_present`: an away spirit's detail has no Give button.
  - `test_giving_from_the_roster_raises_bond`.
  - `test_the_roster_never_opens_mid_carry`.
  - `test_the_hotkey_and_the_hud_button_open_it`.
  - In `test_project_settings.gd`, `realm_roster` is on `KEY_J` and `JOY_BUTTON_START`.
- [ ] **Step 2: Confirm they fail. Step 3: Implement.** The detail panel instances `spirit_card.tscn` inside the screen and calls `show_record(..., with_gifts = record.is_present())`. **Step 4:** run `bash scripts/import.sh`, then the full suite, `bash scripts/lint.sh` and `bash scripts/assign-uids.sh`. **Step 5: Commit.** `git commit -m "feat: a roster of every spirit, met or not"`
