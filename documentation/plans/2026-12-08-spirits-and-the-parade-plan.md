# Spirits and the Parade Tick Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Spirits exist as data and as per-realm state. Offerings last a number of parades. One ordered `pass_parade()` call moves spirits in and out, counts summons and offerings down, and is fired by a debug key until M5's Parade action exists.

**Architecture:**
- **`spirits/` is the new system directory** (`adr/0013`). It holds the authored `SpiritDefinition` (which replaces M3's stand-in `LustreEntity`), the runtime `SpiritCircle` of `SpiritRecord`s, and the `SpiritStock` of gifts, arrangements and seeds.
- **Layering:** `spirits/` reads realm and tile types. `realm/` never reads spirits: `Realm` (the scene layer) wires them, the way it wires tiles. `tiles/` reads a `SpiritDefinition` only for its name, in `Lustre.describe()`.
- **A spirit's boon is ordinary influence.** `RealmState` gains a `boon_zones` list that `zones()` includes. `Realm` sets it from `SpiritCircle.boon_zones()` on a tick or a summon, and at no other time.
- **The tick is one ordered call** on `Realm`, never a signal, because a signal's listeners have no guaranteed order.

**Tech Stack:** Godot 4.7.2, GDScript, GUT 9.7.1.

**Spec:** this plan has no design document. It implements decisions on map
[#249](https://github.com/snackpackgames/cosmicparade/issues/249):
[#250](https://github.com/snackpackgames/cosmicparade/issues/250) lifecycle,
[#251](https://github.com/snackpackgames/cosmicparade/issues/251) the parade tick,
[#252](https://github.com/snackpackgames/cosmicparade/issues/252) the name Spirit,
[#254](https://github.com/snackpackgames/cosmicparade/issues/254) attraction,
[#255](https://github.com/snackpackgames/cosmicparade/issues/255) bond and the lustre economy, and
[#257](https://github.com/snackpackgames/cosmicparade/issues/257) Summon, the boon and seeds, **including its amendments to #250 and #254**.
Two sibling plans build on it:
- `documentation/plans/2026-12-08-shrine-offerings-plan.md`: the shrine's ring, the fruit picker and the fruit on the shrine;
- `documentation/plans/2026-12-08-spirits-in-the-realm-plan.md`: spirit nodes, the docked card, Summon, the Lustre tab and the roster screen.

## Global Constraints

- **Naming:** *Spirit* replaces *Entity* everywhere, in prose, code and data (#252). Physics layer 17 becomes `spirit`; the sibling plan's Task 7 renames it in `project.godot`. "Presence" and "manifest" keep their lustre meaning.
- **States** (`SpiritRecord.State`): `UNMET`, `VISITING`, `SUMMONED`, `AWAY`. A spirit is **met** in any state but `UNMET`, and **present** when `VISITING` or `SUMMONED`.
- **The tick, in order** (#251, as amended by #257):
  1. **Summons count down.** Each summoned spirit's `summon_left` drops by 1, and one that reaches 0 has *ended*. Every spirit's gift flag and lustres used reset.
  2. **Spirits are judged**, against the zones as the player left them (including boons), all spirits against one snapshot, in roster order. Shrines are visited in **hex order** (`x`, then `y`).
     - **A visitor stays** while its own shrine is still placed and holds one of its fruit. The domain minimums are **not** re-checked. Otherwise it goes `AWAY`, and its parting seed goes into stock.
     - **An ended summon** becomes `VISITING` at the first shrine holding one of its fruit, trying the shrine it was visiting before the summon first. If none holds one, it goes `AWAY`, with no seed.
     - **An unmet or away spirit arrives** at the first shrine that holds one of its fruit and whose hex meets every minimum, read with `Elevation.zone_counts(shrine.hexes[0], zones)`.
     - **An outline:** an unmet spirit that doesn't arrive, but whose fruit is in some shrine, gets that first such shrine as its `outline_shrine`. Every other spirit's `outline_shrine` is cleared.
  3. **Offerings count down.** Each held offering loses a parade, and one that reaches 0 empties its vessel.
- **Placeholder values**, all in `data/spirits/spirit_rules/default.tres`:
  - bond tiers at `[0, 100, 300]` points, so tier I comes at meeting;
  - gift points are neutral 10, liked 25 and loved 50, and each spirit can receive one gift per parade;
  - a summon costs 1 arrangement and lasts 3 parades;
  - a visitor's boon has reach 1, from its shrine's hexes; a summoned spirit's boon has reach 2, from the Altar's hexes;
  - starting stock is 4 of each fruit, 5 of each gift and 2 arrangements.

  Every placeholder fruit lasts 3 parades.
- **Lustres** come only from a **summoned** spirit, at most its bond tier per parade. Each spirit's `LustreList` holds 3 lustres, at tiers 1, 2 and 3.
- **The placeholder roster**, in this order:

  | Spirit | Domain | Fruit | Minimums on the shrine's hex | Liked | Loved | Parting seed | Colour |
  |---|---|---|---|---|---|---|---|
  | Moss Warden | Forest | Moss Plum | Forest ≥ 1 | Moon Lily | Sun Daisy | Moss Plum | `Color(0.45, 0.8, 0.4)` |
  | Ember Kit | Flame | Ember Fig | Flame ≥ 2 | Sun Daisy | Ember Bloom | Ember Fig | `Color(0.95, 0.5, 0.2)` |
  | Cairn Owl | Stone | Moss Plum | Forest ≥ 1 and Stone ≥ 1 | Ember Bloom | Moon Lily | Moss Plum | `Color(0.7, 0.7, 0.85)` |

  Gifts, in order: Moon Lily, Sun Daisy, Ember Bloom.
- **Debug keys:**
  - `debug_pass_parade` is on `KEY_EQUAL` (physical keycode 61), in a debug build only.
  - `0` (`debug_refill_stock`) also refills fruit, gifts and arrangements, but not seeds.
  - `8` stays as it is.
- **New `class_name` scripts:** run `bash scripts/import.sh`. **Hand-written `.tres` files:** run `bash scripts/assign-uids.sh` before committing.

## Review Focus

1. **A shrine is carried away or emptied while a spirit visits.** The visitor leaves on the next tick, and its seed goes into stock. Carrying keeps the same `BoardPiece`, so a carried shrine that still holds the fruit keeps its visitor. Tested in Task 4 (`test_a_visitor_whose_shrine_is_gone_leaves_a_seed`, `test_a_carried_shrine_keeps_its_visitor`).
2. **Two shrines both match one spirit.** It goes to the first in hex order and to no other. Tested in Task 4 (`test_two_matching_shrines_draw_a_spirit_to_the_first_in_hex_order`).
3. **A summon ends while the spirit's fruit is in some other shrine.** The spirit visits that shrine, and with no fruit anywhere it goes away without a seed. Tested in Task 4 (`test_an_ended_summon_visits_a_shrine_with_its_fruit_or_goes_away`).
4. **Boons feed arrivals but never the Altar's clay gate.** Tested in Task 3 (`test_boon_zones_count_as_influence_but_not_at_the_altar`).
5. **Part-used fruit merges back.** Spare parades that reach a fruit's `lasts` become a whole fruit, and offering with no whole fruit uses the spare. Tested in Task 3 (`test_spare_parades_merge_into_a_whole_fruit`).

---

## Phase 1: Record spirits in the docs

### Task 1: The README, CLAUDE.md and four ADRs

**Files:**
- Create:
  - `documentation/adr/0028-spirit-replaces-entity.md`
  - `documentation/adr/0029-spirits-are-drawn-by-fruit-and-called-by-summon.md`
  - `documentation/adr/0030-a-parade-passing-is-one-ordered-call.md`
  - `documentation/adr/0031-bond-is-per-spirit-and-lustres-come-from-a-summon.md`
- Modify: `README.md`, `CLAUDE.md`, `documentation/adr/0013-repo-layout-follows-area-labels.md`

**Interfaces:** consumes nothing and produces nothing in code. It quotes no code, so it waits on no other phase.

- [ ] **Step 1: Write the ADRs** in the house format (read `adr/0027` for it), each linking the tickets it records:
  - **0028 (#252):** *Spirit* replaces *Entity*, and there is no separate manifested form. *Avatar* means only the player's look. *Lesser* means lesser than the player. The system directory is `spirits/`, layer 17 is `spirit`, `SpiritDefinition` replaces `LustreEntity`, and `spirits/` reads realm and tile types while realm reads spirits only from the scene layer.
  - **0029 (#250, #254, #257):**
    - the four states and their transitions;
    - judging per shrine on fruit plus domain minimums, with certain arrival and one shrine at a time;
    - a visitor stays while its fruit remains;
    - outlines;
    - the boon (visitor at reach 1 from its shrine, summoned at reach 2 from the Altar);
    - the parting seed;
    - Summon burns one arrangement for 3 parades, on any met spirit not already summoned.
  - **0030 (#251):** `pass_parade()` is one ordered call with three steps (copy the order from *Global Constraints*), there is no `SignalBus` event, and the debug key is `=`.
  - **0031 (#255, #257):**
    - the shared ladder and gift values;
    - tastes discovered by giving, and one gift per parade;
    - 3 lustres per spirit, one per tier;
    - only summoned spirits lustre, at most their tier per parade and free of materials;
    - `Kiln.bond_tier` gives way to per-spirit bond.
- [ ] **Step 2: Edit `README.md`.**
  - **Glossary:**
    - the row **Entity** becomes **Spirit**: "A spirit you attract with offerings, befriend with gifts, summon at the Altar, and who lustres your tiles";
    - the **Avatar** row loses its "*Also used … see open questions*" sentence;
    - **Lustre** reads "a summoned spirit".
  - **Prose:** every other "entity" or "entities" becomes "spirit" or "spirits", including the core loop diagram, *Entities and Bonds* (which becomes *Spirits and Bonds*), and the `adr/0007` table row.
  - **Altar actions:** **Summon** becomes "burn a flower arrangement to summon a met spirit for 3 parades; it lustres tiles while it stays". Strike "the avatar of a lesser entity".
  - **Offerings:** replace "More advanced entities are attracted by **combinations** of fruit — a fruit salad" with the per-shrine rule: a fruit picks the pool, and the influence on the shrine's hex picks within it.
  - **Spirits and Bonds:** summarise the lifecycle, gifts, the boon and seeds in a short section linking ADRs 0029 and 0031.
  - **Open Design Questions:** remove **Lustre economy** and **"Avatar" is overloaded**, both answered.
  - **ADR table:** add rows 0028 to 0031.
- [ ] **Step 3: Edit `CLAUDE.md` and `adr/0013`.**
  - In the area lists in both, replace `entities` with `spirits`.
  - In `CLAUDE.md`'s layer table, make row 17 `| 17 | \`spirit\` | spirits | Roaming spirits | \`biome_ground\`, \`terrain_feature\` |`.
  - In the realm picking mask line, replace `entity` with `spirit`.
  - Under *Architecture*, after the terrain line, add: "Spirit code lives in `spirits/`; it reads realm and tile types, and realm reads spirits only from the scene layer (`adr/0028`)."
  - In the core-loop paragraph, replace "entities" with "spirits".
- [ ] **Step 4: Check.** `grep -rniw "entity\|entities" README.md CLAUDE.md documentation/adr/0013*.md` returns only the godot-skill table row (`godot-composition`) and historical ADR quotes. Run `bash scripts/lint.sh`.
- [ ] **Step 5: Commit.** `git commit -m "docs: record spirits, the parade tick and the bond economy"`

---

## Phase 2: Spirits as data

### Task 2: `SpiritDefinition`, its conditions, gifts, rules and the placeholder roster

**Files:**
- Create:
  - code: `spirits/spirit_definition.gd`, `spirits/attraction_condition.gd`, `spirits/gift.gd`, `spirits/spirit_rules.gd`, `spirits/spirit_roster.gd`
  - spirits and gifts: `data/spirits/spirit/{moss_warden,ember_kit,cairn_owl}.tres`, `data/spirits/gift/{moon_lily,sun_daisy,ember_bloom}.tres`
  - rules and roster: `data/spirits/spirit_rules/default.tres`, `data/spirits/spirit_roster/placeholder.tres`
  - lustres: `data/tiles/lustre/{ember_glow,kindling,kits_hearth,moonlit_cairn,still_stone,owls_watch}.tres`, `data/tiles/lustre_list/{ember_kit,cairn_owl}.tres`
- Modify:
  - `tiles/lustre.gd` and `tiles/lustre_list.gd` (`entity` becomes `spirit`);
  - `tiles/rules/tile_effect.gd` and every `_sentence(entity_name)` override in `tiles/rules/actions/` (the parameter becomes `spirit_name`). `ManifestAction`'s fallback becomes "Manifest the spirit's presence.";
  - `data/tiles/lustre/{sap_glow,deep_roots,wardens_grove}.tres` and `data/tiles/lustre_list/moss_warden.tres` (point at `data/spirits/spirit/moss_warden.tres`). `wardens_grove` goes from tier 2 to **tier 3**.
- Delete: `tiles/lustre_entity.gd` (and its `.uid`), `data/tiles/lustre_entity/`
- Test: create `test/unit/spirits/test_spirit_roster.gd` and `test/unit/spirits/test_attraction_condition.gd`, and modify `test/unit/tiles/test_lustre_list.gd`.

**Interfaces:**
- Produces:
  - `class_name SpiritDefinition extends GameData`, with:
    - `@export var spirit_name: String`, `domain: Domain.Kind`, `colour: Color` and `attraction: AttractionCondition`;
    - `liked: Array[Gift]`, `loved: Array[Gift]` and `parting_seed: Fruit`.
  - `class_name AttractionCondition extends GameData`, with:
    - `@export var fruits: Array[Fruit]`, and `@export var minimums: Dictionary[int, int]`, keyed by a `Domain.Kind` value;
    - `func accepts(fruit: Fruit) -> bool`;
    - `func meets(counts: Dictionary) -> bool`, where `counts` is what `Elevation.zone_counts` returns;
    - `func describe() -> String`.
  - `class_name Gift extends GameData`, with `@export var gift_name: String` and `colour: Color`.
  - `class_name SpiritRules extends GameData`:
    - `const DEFAULT_PATH := "res://data/spirits/spirit_rules/default.tres"`, and `const ROMAN := ["", "I", "II", "III", "IV", "V"]`;
    - the exports `tier_thresholds: Array[int]`, `neutral_points`, `liked_points`, `loved_points`, `summon_parades`, `visitor_boon_reach`, `summon_boon_reach`, `starting_fruit`, `starting_gifts` and `starting_arrangements`, each an `int` holding the value from *Global Constraints*;
    - `func tier_for(points: int) -> int`, the number of thresholds at or below `points`;
    - `func progress(points: int) -> float`, from 0 to 1 within the current tier, and 1.0 at the top;
    - `func highest_tier() -> int`.
  - `class_name SpiritRoster extends GameData`:
    - `const PLACEHOLDER_PATH := "res://data/spirits/spirit_roster/placeholder.tres"`;
    - `@export var spirits: Array[SpiritDefinition]`, `lustre_lists: Array[LustreList]` and `gifts: Array[Gift]`;
    - `func lustre_list_for(spirit: SpiritDefinition) -> LustreList`.

    The lists live on the roster, not on the spirit, so no `.tres` refers to itself in a cycle: `LustreList.spirit → SpiritDefinition`.
  - `Lustre.spirit: SpiritDefinition` and `LustreList.spirit: SpiritDefinition`.

- [ ] **Step 1: Write the failing tests.**
  - `test_the_roster_has_three_spirits_in_order`: the names are `["Moss Warden", "Ember Kit", "Cairn Owl"]`.
  - `test_every_spirit_has_one_list_of_three_tiers`: `lustre_list_for(spirit).lustres.map(tier) == [1, 2, 3]`, and each lustre's `spirit` is that spirit.
  - `test_each_spirit_matches_the_table`: check each spirit's domain, fruit names, minimums, liked and loved gift names, and parting seed against *Global Constraints*.
  - `test_the_new_lustres_reuse_the_wardens_abilities`: for each tier, `ability.describe()` of Ember Kit's and Cairn Owl's lustre equals the Moss Warden's at that tier.
  - `test_the_ladder`:
    - `tier_for(0) == 1`, `tier_for(99) == 1`, `tier_for(100) == 2` and `tier_for(300) == 3`;
    - `progress(50) == 0.5`, `progress(200) == 0.5` and `progress(300) == 1.0`.
  - `test_the_rules_hold_the_placeholder_values`: check every value from *Global Constraints*.
  - `test_attraction_condition`:
    - `meets({FOREST: 1})` is true for Forest ≥ 1;
    - `meets({FOREST: 1})` is false for Forest ≥ 1 and Stone ≥ 1;
    - `meets({})` is false for any minimum;
    - `describe()` reads `"Moss Plum · Forest ≥ 1 and Stone ≥ 1"`: the fruit names joined with `" or "`, then the minimums in `Domain.Kind` order joined with `" and "`.
  - In `test_lustre_list.gd`, rename `test_a_lustre_describes_with_its_entity` to `…_with_its_spirit` and build a `SpiritDefinition`. Also add `assert_eq(ManifestAction.new().describe(), "Manifest the spirit's presence.")`.
- [ ] **Step 2: Confirm they fail.**
- [ ] **Step 3: Implement.** Each new lustre `.tres` is a copy of the Moss Warden lustre at the same tier (`sap_glow`, `deep_roots` or `wardens_grove`), with its own `lustre_name`, its own `uid` and its `spirit` changed. `TileRoster.lustre_list` still points at the Moss Warden's list. Task 9 of the sibling plan removes it, so don't touch `Kiln`.
- [ ] **Step 4: Confirm they pass**, with `bash scripts/import.sh`, then `bash scripts/test.sh spirits` and `bash scripts/test.sh tiles`, then the full suite.
  - `test_placeholder_roster.gd`'s `EXPECTED` gains nothing: it still reads the Moss Warden's list.
  - A tile-key test that hard-codes `wardens_grove`'s tier, if any, is updated to tier 3.
- [ ] **Step 5: Commit.** Run `bash scripts/assign-uids.sh`, then `git commit -m "feat: spirits as data, replacing the lustre entity stand-in"`

---

## Phase 3: Offerings that last

### Task 3: Fruit duration, the fruit stock, a counting vessel, and boon zones in the state

**Files:**
- Create: `realm/fruit_stock.gd`
- Modify:
  - `realm/fruit.gd` (`lasts`);
  - `realm/influence/vessel.gd`;
  - `realm/board/realm_state.gd` (`boon_zones`, and `count_down_offerings()`).
- Test: create `test/unit/realm/test_fruit_stock.gd`, and modify `test/unit/realm/influence/test_vessel.gd` and `test/unit/realm/board/test_realm_state.gd`.

**Interfaces:**
- Produces:
  - `Fruit.lasts: int = 3` (`@export`).
  - `class_name FruitStock extends RefCounted`:
    - `static func starting(fruits: Array[Fruit], amount: int) -> FruitStock`;
    - the counts: `func whole(fruit: Fruit) -> int`, `func spare(fruit: Fruit) -> int` and `func can_offer(fruit: Fruit) -> bool`;
    - `func take_for_offer(fruit: Fruit) -> int`: the parades the offering carries, which is `fruit.lasts` from a whole fruit, else all the spare parades. It returns 0 when there is none;
    - `func give_back(fruit: Fruit, parades: int) -> void`: adds the parades to the spare pool, which merges into whole fruit while `spare >= lasts`;
    - `func refill(fruits: Array[Fruit], amount: int) -> void`: whole fruit back to `amount`, and spare to 0;
    - `func fruits() -> Array[Fruit]`, in the order `starting` was given.
  - `Vessel`:
    - `var parades_left: int`;
    - `accept_offering(fruit: Fruit, parades: int = -1)`, where -1 means `fruit.lasts`;
    - `func count_down() -> bool`: true when the offering lapsed and the vessel emptied;
    - `empty()` sets `parades_left = 0`.
  - `RealmState`:
    - `var boon_zones: Array[InfluenceZone] = []`. `zones()` appends them after the placements' zones, and `shrine_zones()` never includes them;
    - `func count_down_offerings() -> Array[BoardPiece]`: the shrines whose offering lapsed.

- [ ] **Step 1: Write the failing tests.**
  - `test_a_whole_fruit_offers_its_full_duration`: starting 4, `take_for_offer` returns 3, and `whole == 3`.
  - `test_spare_parades_merge_into_a_whole_fruit`: `give_back(plum, 2)`, then `give_back(plum, 2)`, leaves `whole == 5` and `spare == 1`.
  - `test_with_no_whole_fruit_the_spare_is_offered`: with whole 0 and spare 2, `take_for_offer` returns 2 and `spare == 0`.
  - `test_nothing_to_offer`: `take_for_offer` returns 0 and `can_offer` is false.
  - `test_a_vessel_counts_down_and_lapses`: accept with 2 parades. The first count_down is false (`parades_left == 1`), the second is true, and the vessel is empty.
  - `test_count_down_offerings_returns_the_lapsed_shrines`.
  - `test_boon_zones_count_as_influence_but_not_at_the_altar`: set `state.boon_zones = [InfluenceZone.project(FOREST, [Vector2i(1,0)], 1)]`. `Elevation.zone_counts(Vector2i(1,0), state.zones())` has Forest 1, and `state.altar_reading().count_for(FOREST) == 0`.
- [ ] **Step 2: Confirm they fail. Step 3: Implement.** **Step 4:** run `bash scripts/test.sh realm`. **Step 5: Commit.** `git commit -m "feat: offerings that last a number of parades"`

---

## Phase 4: The spirit circle

### Task 4: `SpiritRecord`, `SpiritCircle` and `SpiritStock`

**Files:**
- Create: `spirits/spirit_record.gd`, `spirits/spirit_circle.gd`, `spirits/spirit_stock.gd`
- Test: create `test/unit/spirits/test_spirit_circle.gd` and `test/unit/spirits/test_spirit_stock.gd`.

**Interfaces:**
- Consumes: Task 2's `SpiritDefinition`, `SpiritRules` and `SpiritRoster`, plus the existing `BoardPiece.vessel()`, `Elevation.zone_counts` and `InfluenceZone.project`.
- Produces:
  - `class_name SpiritRecord extends RefCounted`:
    - `enum State { UNMET, VISITING, SUMMONED, AWAY }`, and `enum Taste { NEUTRAL, LIKED, LOVED }`;
    - fields: `definition: SpiritDefinition`, `state: State` (default `UNMET`), `bond: int`, `discovered: Dictionary[Gift, bool]`, `shrine: BoardPiece` (the shrine that drew it, kept through a summon), `outline_shrine: BoardPiece`, `summon_left: int`, `gifted_this_parade: bool` and `lustres_used: int`;
    - `func is_met() -> bool`, `func is_present() -> bool` and `func taste_of(gift: Gift) -> Taste`.
  - `class_name SpiritStock extends RefCounted`:
    - `static func starting(roster: SpiritRoster, rules: SpiritRules) -> SpiritStock`, and `func refill(roster: SpiritRoster, rules: SpiritRules) -> void`, which refills gifts and arrangements but not seeds;
    - gifts: `func gifts(gift: Gift) -> int` and `func take_gift(gift: Gift) -> bool`;
    - arrangements: `var arrangements: int` and `func take_arrangement() -> bool`;
    - seeds: `func seeds(fruit: Fruit) -> int` and `func add_seed(fruit: Fruit) -> void`.
  - `class_name SpiritCircle extends RefCounted`:
    - `signal changed`;
    - `_init(roster: SpiritRoster, rules: SpiritRules, stock: SpiritStock)`;
    - the records: `var records: Array[SpiritRecord]` (roster order), `func record_for(spirit: SpiritDefinition) -> SpiritRecord`, `func met_count() -> int` and `func tier_of(record: SpiritRecord) -> int`;
    - the tick: `func begin_parade() -> void` is step 1, and `func judge(shrines: Array[BoardPiece], zones: Array[InfluenceZone]) -> void` is step 2;
    - summoning: `func summon_refusal(record: SpiritRecord) -> String` and `func summon(record: SpiritRecord) -> String`;
    - gifts and bond: `func gift_refusal(record: SpiritRecord, gift: Gift) -> String`, `func give(record: SpiritRecord, gift: Gift) -> String` and `func add_bond(record: SpiritRecord, points: int) -> void`;
    - `func lustres_left(record: SpiritRecord) -> int`;
    - `func boon_zones(altar_hexes: Array[Vector2i]) -> Array[InfluenceZone]`.

    Every mutating call emits `changed`.
  - **Refusal copy, exact:**
    - `summon_refusal`: `"Not met yet"`, `"Already summoned"` or `"No flower arrangement"`, checked in that order;
    - `gift_refusal`: `"Not in the realm"`, `"Gifted this parade"` or `"No %s left" % gift.gift_name`, checked in that order.
  - **The other rules:**
    - `summon` sets `SUMMONED` with `summon_left = rules.summon_parades` and takes one arrangement;
    - `give` takes the gift, adds its taste's points, marks it discovered and sets `gifted_this_parade`;
    - `lustres_left` is `tier_of(record) - lustres_used` when summoned, else 0;
    - a visitor's boon is `InfluenceZone.project(domain, record.shrine.hexes, visitor_boon_reach)`;
    - a summoned spirit's boon is `InfluenceZone.project(domain, altar_hexes, summon_boon_reach)`;
    - `judge` follows *Global Constraints* exactly.

- [ ] **Step 1: Write the failing tests.** Build `BoardPiece`s from `plain_shrine.tres` on a `RealmState` posed at fixed hexes, with `accept_offering`, the way `test/unit/realm/test_realm.gd`'s `_fed_shrine` does.
  - `test_a_matching_shrine_draws_the_warden_and_meets_it`: a Moss Plum shrine at `(-2,0)`, judged with `state.zones()`. The Moss Warden is `VISITING`, its `shrine` is that piece, and it is met.
  - `test_short_influence_shows_an_outline_and_nothing_else`: with that same shrine, the Cairn Owl is `UNMET` and its `outline_shrine` is the shrine.
  - `test_a_visitor_stays_while_its_fruit_remains_even_if_influence_drops`: the Warden visits, its shrine's zone is removed from the zones passed (the fruit stays), and it is still `VISITING`.
  - `test_a_visitor_whose_shrine_is_gone_leaves_a_seed`: empty the vessel and judge. The Warden is `AWAY` and `stock.seeds(moss_plum) == 1`.
  - `test_a_carried_shrine_keeps_its_visitor`: re-pose the same piece at `(-3,1)` and judge. It is still `VISITING`.
  - `test_two_matching_shrines_draw_a_spirit_to_the_first_in_hex_order`: Moss Plum shrines at `(2,0)` and `(-2,0)`. The `shrine` is the one at `(-2,0)`.
  - `test_summon_refusals_in_order`: an unmet spirit returns "Not met yet". Once met with 0 arrangements it returns "No flower arrangement". Summoned, it returns "Already summoned".
  - `test_summoning_costs_one_arrangement_and_lasts_three_parades`: meet the Warden, then empty its shrine and judge, so it is `AWAY` with 1 seed. Summon it: it is present at once, an arrangement is spent, and `lustres_left == 1`. After three `begin_parade` and `judge` rounds with no fruit anywhere, it is `AWAY` and the seed count is still 1.
  - `test_an_ended_summon_visits_a_shrine_with_its_fruit_or_goes_away`: the same, but with a Moss Plum shrine. After the third round it is `VISITING` there.
  - `test_gifts`:
    - a loved gift adds 50, and one gift per parade is allowed: the second returns "Gifted this parade";
    - `begin_parade` resets the gift flag;
    - an absent spirit returns "Not in the realm";
    - a gift is discovered on giving.
  - `test_boon_zones`: a visiting Warden gives one Forest zone over its shrine's hexes at reach 1, and a summoned spirit gives one zone over the Altar's hexes at reach 2.
  - `test_stock_refill_leaves_seeds`.
- [ ] **Step 2: Confirm they fail. Step 3: Implement. Step 4:** run `bash scripts/import.sh`, then `bash scripts/test.sh spirits`. **Step 5: Commit.** `git commit -m "feat: the spirit circle: meeting, visiting, summoning and gifts"`

---

## Phase 5: The parade tick in the realm

### Task 5: `Realm.pass_parade()`, boons on the board, and the debug key

**Files:**
- Modify: `realm/realm.gd`, `project.godot` (`debug_pass_parade`), `test/unit/test_project_settings.gd`
- Test: create `test/unit/realm/test_realm_parade.gd`.

**Interfaces:**
- Consumes: Task 3 (`FruitStock`, `Vessel.count_down`, `RealmState.boon_zones` and `count_down_offerings`) and Task 4 (`SpiritCircle`, `SpiritStock`).
- Produces, on `Realm`:
  - the constants `SPIRIT_ROSTER` and `SPIRIT_RULES` (preloads of the paths above), and `FRUITS: Array[Fruit]` (Moss Plum, then Ember Fig);
  - the vars `fruit_stock: FruitStock`, `spirit_stock: SpiritStock` and `circle: SpiritCircle`;
  - `signal parade_passed`;
  - `func pass_parade() -> void`, which runs `circle.begin_parade()`, then `circle.judge(state.vessel_placements(), state.zones())`, then `state.count_down_offerings()`, then `refresh_boons()`, then emits `parade_passed`;
  - `func refresh_boons() -> void`, which sets `state.boon_zones = circle.boon_zones(state.altar_hexes())`, then `board.zones = state.zones()`, rebuilds every board hex, and calls `_refresh_view()`.
  - `refill_stock()` also refills `fruit_stock` and `spirit_stock`.
  - `debug_pass_parade` calls `pass_parade()` from `_debug_input`.

- [ ] **Step 1: Write the failing tests.**
  - `test_a_fed_shrine_meets_the_warden_on_the_next_parade`: feed `(-2,0)` and call `pass_parade()`. The Warden is `VISITING`.
  - `test_the_warden_projects_its_boon_onto_the_board`: after that, `Elevation.zone_counts(Vector2i(-2,0), realm.state.zones())` has Forest 2 (the shrine and the boon), and `realm.state.boon_zones.size() == 1`.
  - `test_an_offering_on_its_last_parade_still_holds_its_visitor`: a Moss Plum lasts 3. After 3 passes the vessel is empty, but the Warden is still `VISITING`. After the 4th it is `AWAY`, with one seed.
  - `test_nothing_moves_without_a_parade`: feeding a shrine leaves every record `UNMET` until `pass_parade()`.
  - `test_refill_restores_fruit_gifts_and_arrangements`.
  - In `test_project_settings.gd`, add `"debug_pass_parade": KEY_EQUAL` to `EXPECTED_DEBUG_ACTIONS`.
- [ ] **Step 2: Confirm they fail. Step 3: Implement.** Update the realm's `## DEBUG ONLY` doc comment to name `=`. **Step 4:** run `bash scripts/test.sh realm`, then the full `bash scripts/test.sh` and `bash scripts/lint.sh`. **Step 5: Commit.** `git commit -m "feat: a parade passing moves spirits and spends offerings"`
