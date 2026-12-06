# Tile Data and Firing Rules Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Build the `tiles/` system as pure data and rules: the effect and trigger vocabulary that writes its own text, the four slots, the fired `Tile`, the placeholder roster, the material stock, the `Kiln` that fires and lustres, and the `Cabinet` with its named bags. Then record the map's decisions in the README and ADRs.

**Architecture:**
- **New system directory `tiles/`**, with `data/tiles/` and `test/unit/tiles/` mirrors (`adr/0013`).
- **Everything here is `RefCounted` or `GameData` with no nodes.** Screens arrive in the workbench and Mooring plans and only call what this plan produces.
- **Tiles read realm types** (`Domain`, `AltarReading`, the influence-effect colours). **Realm never reads tiles** in this plan. The realm scene starts owning a `Cabinet` in the workbench plan.

**Tech Stack:** Godot 4.7.2, GDScript, GUT 9.7.1.

**Spec:** this plan has no design document. It implements decisions recorded on map
[#214](https://github.com/snackpackgames/cosmicparade/issues/214), each in its ticket's resolution comment:
[#215](https://github.com/snackpackgames/cosmicparade/issues/215) faces,
[#216](https://github.com/snackpackgames/cosmicparade/issues/216) vocabulary,
[#217](https://github.com/snackpackgames/cosmicparade/issues/217) slots,
[#218](https://github.com/snackpackgames/cosmicparade/issues/218) lustre,
[#219](https://github.com/snackpackgames/cosmicparade/issues/219) firing,
[#220](https://github.com/snackpackgames/cosmicparade/issues/220) shrine gating,
[#223](https://github.com/snackpackgames/cosmicparade/issues/223) cabinet and bags,
[#224](https://github.com/snackpackgames/cosmicparade/issues/224) bag limits,
[#225](https://github.com/snackpackgames/cosmicparade/issues/225) the Mooring (docs only here),
[#227](https://github.com/snackpackgames/cosmicparade/issues/227) placeholder roster, and
[#232](https://github.com/snackpackgames/cosmicparade/issues/232) the handoff's gaps.
`adr/0022` and `adr/0023` already record #217 and #215.

## Global Constraints

- **A tile is its slots** (`adr/0006`, `adr/0022`). A fired tile records **clay, glaze, atmosphere and an optional lustre**, and nothing else. There is no per-tile authoring, no recipe table and no history. Fuel is consumed and never referenced.
- **The glaze variant is derived** from glaze and atmosphere on demand (`Glaze.variant(atmosphere)`). It is never stored on a tile.
- **Faces** (`adr/0023`):
  - **front** = the glaze variant's effect + the **glaze's** trigger + the lustre (front only);
  - **back** = the clay's effect + the clay's trigger.
  - A tile counts as its clay's domains on both faces.
- **The trigger belongs to the glaze, not the variant.** A glaze's variants differ in look and effect only (#227).
- **The vocabulary is closed** (#216). It contains:
  - places: this tile, adjacent, within N steps, anywhere;
  - owners: any, own, rival;
  - domain kinship: any, shares, differs;
  - events: placed, flips, meld forms, burgeon forms, N or more present;
  - actions: flip, project, root, and the lustre-only **stay** and **manifest**;
  - an optional *for each* tally.

  There is **no target count and no target choice**: an effect acts on *each* matching tile (#232). There is **no action that grants points** (`adr/0003`). M3 authors and describes entries, and **nothing evaluates them**.
- **`describe()` is the only rule text.** No `.tres` authors a sentence. The copy rules are pinned in Tasks 1–3, and the exact placeholder sentences in Task 7.
- **Firing is deterministic and immediate** (#219): one clay, one glaze and one fuel make one tile, all three are consumed, and the tile goes to the cabinet at once. Model the grail capacity as `grail_capacity := 1`.
- **Shrines gate clays only** (#220). A clay can be fired only if, for each of its domains, `AltarReading.count_for(domain) >= 1`. The tile itself is never changed.
- **Lustring** (#218, #219):
  - it is a separate action on a finished, unlustred tile;
  - a tile carries **at most one** lustre, which is **permanent**;
  - it is **free** in M3;
  - it is gated by the stand-in's **bond tier**, fixed at **1** with a debug raise;
  - it moves one copy from the unlustred stack to the lustred stack.
- **Cabinet and bags** (#223, #224, #232):
  - The cabinet holds owned tiles as **counts per tile key**, with no capacity.
  - Bags **list** tiles and never move them.
  - Bag sizes are **min 12, max 20**, with a **copy cap of 3 per base tile (lustre ignored)** and a **shortlist of 3**, all authored in `data/tiles/bag_rules/default.tres`.
  - A bag below the minimum (counting owned copies) is **invalid** and can't be newly marked to travel.
  - A **short** bag at or above the minimum plays with what you own.
  - Bags are **never edited automatically**, so a travelling bag that turns invalid **keeps its mark**, holds its slot, and is **left out of the snapshot**.
  - Bags can be **deleted**. The confirm is the screen's job.
- **Placeholder stock:** 8 of each clay, 8 of each glaze and 12 of each fuel (#227).
- **No autoload. No persistence** (`area:save` is out of scope).
- **New `class_name` scripts:** run `bash scripts/import.sh` after adding each one, before running tests.
- **Hand-written `.tres` files:** run `bash scripts/assign-uids.sh` before committing, and commit the header change with the file (CLAUDE.md).

## Review Focus

1. **The copy cap ignores lustre, but cabinet stacks don't.** Two Sap-glow-lustred and one plain Moss·Copper·Turquoise in one bag fill its cap of 3. Tested in Task 11 (`test_the_copy_cap_counts_lustred_and_plain_copies_together`).
2. **Several bags list the same copies.** Each bag's status is judged against the whole cabinet on its own, so two bags can each list all 3 owned copies and both be ready. Tested in Task 11 (`test_two_bags_may_list_the_same_copies`).
3. **Lustring the last copy a bag lists turns it short or invalid without editing it.** The entry stays, and the status changes. Tested in Task 12 (`test_lustring_a_listed_copy_leaves_the_bag_listing_it`).
4. **A travelling bag that becomes invalid.** It keeps its mark and its slot, and the snapshot skips it. Tested in Task 12 (`test_an_invalid_travelling_bag_keeps_its_mark_and_is_not_snapshotted`).
5. **Default names after a delete.** Deleting "Bag 1" of "Bag 1" and "Bag 2", then making a new bag, gives "Bag 1" again and never a duplicate. Tested in Task 11 (`test_a_new_bag_takes_the_lowest_unused_number`).

---

## Phase 1 — The rule vocabulary

### Task 1: Where, whose and the phrase builder

**Files:**
- Create: `tiles/rules/tile_where.gd`, `tiles/rules/tile_whose.gd`, `tiles/rules/tile_tally.gd`, `tiles/rules/tile_phrase.gd`
- Test: `test/unit/tiles/rules/test_tile_phrase.gd`

**Interfaces:**
- Produces:
  - `class_name TileWhere extends GameData`, with `enum Reach {THIS_TILE, ADJACENT, WITHIN, ANYWHERE}`, `@export var reach: Reach = Reach.ADJACENT` and `@export var steps: int = 2` (read only for `WITHIN`).
  - `class_name TileWhose extends GameData`, with `enum Owner {ANY, OWN, RIVAL}`, `enum Kinship {ANY, SHARES, DIFFERS}`, `@export var owner: Owner = Owner.ANY` and `@export var kinship: Kinship = Kinship.ANY`.
  - `class_name TileTally extends GameData`, with `@export var where: TileWhere` and `@export var whose: TileWhose`. This is the optional *for each*.
  - `class_name TilePhrase extends RefCounted`, all static:
    - `subject(where: TileWhere, whose: TileWhose, plural: bool) -> String`: `"adjacent "` only for `ADJACENT`, then `"own "`/`"rival "`/`""`, then `"tile"`/`"tiles"`, then the kinship phrase. The kinship phrase is singular `" that shares its domain"`/`" whose domain differs"` and plural `" that share its domain"`/`" whose domains differ"`.
    - `reach(where: TileWhere) -> String`: `" within N steps"` for `WITHIN`, `" anywhere"` for `ANYWHERE`, and `""` otherwise.
    - `place(where: TileWhere) -> String`: as `reach`, but `ADJACENT` gives `" adjacent"`.
    - `with_article(noun_phrase: String) -> String`: `"an "` before a vowel and `"a "` otherwise.
    - `tally(tally: TileTally) -> String`: `""` for null, else `" once for each " + subject(singular) + reach`.

- [ ] **Step 1: Write the failing tests**

Build parts with small helpers `_where(reach, steps := 2)` and `_whose(owner, kinship)`. Assert:
```gdscript
func test_an_adjacent_own_tile_reads_with_its_place_first() -> void:
	assert_eq(TilePhrase.subject(_where(TileWhere.Reach.ADJACENT), _whose(TileWhose.Owner.OWN, TileWhose.Kinship.ANY), false), "adjacent own tile")

func test_a_kinship_phrase_agrees_with_number() -> void:
	var anywhere := _where(TileWhere.Reach.ANYWHERE)
	assert_eq(TilePhrase.subject(anywhere, _whose(TileWhose.Owner.ANY, TileWhose.Kinship.SHARES), true), "tiles that share its domain")
	assert_eq(TilePhrase.subject(anywhere, _whose(TileWhose.Owner.RIVAL, TileWhose.Kinship.DIFFERS), false), "rival tile whose domain differs")

func test_reach_and_place_differ_only_for_adjacent() -> void:
	assert_eq(TilePhrase.reach(_where(TileWhere.Reach.WITHIN, 2)), " within 2 steps")
	assert_eq(TilePhrase.reach(_where(TileWhere.Reach.ADJACENT)), "")
	assert_eq(TilePhrase.place(_where(TileWhere.Reach.ADJACENT)), " adjacent")
	assert_eq(TilePhrase.place(_where(TileWhere.Reach.ANYWHERE)), " anywhere")

func test_the_article_follows_the_first_letter() -> void:
	assert_eq(TilePhrase.with_article("own tile"), "an own tile")
	assert_eq(TilePhrase.with_article("rival tile"), "a rival tile")

func test_a_tally_reads_once_for_each() -> void:
	var tally := TileTally.new()
	tally.where = _where(TileWhere.Reach.WITHIN, 2)
	tally.whose = _whose(TileWhose.Owner.OWN, TileWhose.Kinship.ANY)
	assert_eq(TilePhrase.tally(tally), " once for each own tile within 2 steps")
	assert_eq(TilePhrase.tally(null), "")
```

- [ ] **Step 2: Run it and confirm it fails.** Run `bash scripts/import.sh` and then `bash scripts/test.sh tiles/rules/test_tile_phrase.gd`. Expected: parse errors for the missing classes.
- [ ] **Step 3: Implement the four scripts** with the signatures above. Each `GameData` script carries a doc comment linking #216.
- [ ] **Step 4: Run the tests and confirm they pass.** Run `bash scripts/import.sh && bash scripts/test.sh tiles/rules/test_tile_phrase.gd`. Expected: PASS.
- [ ] **Step 5: Commit.** `git add tiles/rules test/unit/tiles/rules && git commit -m "feat: add the tile rule vocabulary's places, owners and phrasing"`

### Task 2: Effects and their actions

**Files:**
- Create: `tiles/rules/tile_effect.gd` and, under `tiles/rules/actions/`: `flip_action.gd`, `project_action.gd`, `root_action.gd`, `stay_action.gd`, `manifest_action.gd`
- Test: `test/unit/tiles/rules/test_tile_effect.gd`

**Interfaces:**
- Consumes: Task 1.
- Produces:
  - `class_name TileEffect extends GameData`. It is the abstract base, with `@export var where: TileWhere`, `@export var whose: TileWhose` and `@export var for_each: TileTally` (null means none). Its methods:
    - `describe(entity_name: String = "") -> String`;
    - `glyph_name() -> StringName`;
    - `lustre_only() -> bool`, false on the base;
    - `is_valid() -> bool`.
  - Subclasses `FlipAction`, `ProjectAction`, `RootAction`, `StayAction` and `ManifestAction`, each `extends TileEffect`. Their glyph names are `&"flip"`, `&"project"`, `&"root"`, `&"stay"` and `&"manifest"`. `StayAction` and `ManifestAction` return `lustre_only() == true`.
- Copy rules. Every sentence ends with `"."`:
  - **Flip and root:** `"Flip"`/`"Root"`, then `" this tile"` when `where.reach == THIS_TILE`, otherwise `" each " + subject(singular) + reach`, then `tally(for_each)`.
  - **Project:** `"Project this tile's domain influence"`, then `" onto adjacent tiles"` for `ADJACENT`, `" within N steps"` for `WITHIN`, `" anywhere"` for `ANYWHERE` or `""` for `THIS_TILE`, then `tally(for_each)`.
  - **Stay:** `"Stay on the board instead of returning."`
  - **Manifest:** `"Manifest the %s's presence."`, using `entity_name`, or `"the entity's presence"` when it is empty.
- `is_valid()`:
  - false when `where` or `whose` is null;
  - false for `ProjectAction` whose `whose` isn't `ANY`/`ANY`;
  - true otherwise.

- [ ] **Step 1: Write the failing tests** with an `_effect(script, reach, owner, kinship, tally := null)` helper.
```gdscript
func test_flip_reads_each_matching_tile() -> void:
	var effect := _effect(FlipAction, TileWhere.Reach.ADJACENT, TileWhose.Owner.RIVAL, TileWhose.Kinship.DIFFERS)
	assert_eq(effect.describe(), "Flip each adjacent rival tile whose domain differs.")

func test_root_this_tile_with_a_tally() -> void:
	var effect := _effect(RootAction, TileWhere.Reach.THIS_TILE, TileWhose.Owner.ANY, TileWhose.Kinship.ANY,
			_tally(TileWhere.Reach.ADJACENT, TileWhose.Owner.OWN))
	assert_eq(effect.describe(), "Root this tile once for each adjacent own tile.")

func test_project_names_where_the_influence_goes() -> void:
	assert_eq(_effect(ProjectAction, TileWhere.Reach.ADJACENT, TileWhose.Owner.ANY, TileWhose.Kinship.ANY).describe(),
			"Project this tile's domain influence onto adjacent tiles.")
	assert_eq(_effect(ProjectAction, TileWhere.Reach.WITHIN, TileWhose.Owner.ANY, TileWhose.Kinship.ANY).describe(),
			"Project this tile's domain influence within 2 steps.")

func test_manifest_names_its_entity() -> void:
	var effect := _effect(ManifestAction, TileWhere.Reach.THIS_TILE, TileWhose.Owner.ANY, TileWhose.Kinship.ANY)
	assert_eq(effect.describe("Moss Warden"), "Manifest the Moss Warden's presence.")
	assert_true(effect.lustre_only())

func test_stay_is_lustre_only_and_flip_is_not() -> void:
	assert_true(StayAction.new().lustre_only())
	assert_false(FlipAction.new().lustre_only())

func test_a_projection_that_names_an_owner_is_invalid() -> void:
	assert_false(_effect(ProjectAction, TileWhere.Reach.ADJACENT, TileWhose.Owner.RIVAL, TileWhose.Kinship.ANY).is_valid())

func test_each_action_names_its_glyph() -> void:
	assert_eq(FlipAction.new().glyph_name(), &"flip")
	assert_eq(ManifestAction.new().glyph_name(), &"manifest")
```
- [ ] **Step 2: Run it and confirm it fails.** Run `bash scripts/test.sh tiles/rules/test_tile_effect.gd`.
- [ ] **Step 3: Implement the base and the five subclasses.** Each subclass overrides a private `_verb_phrase() -> String`, plus `glyph_name()` and `lustre_only()`. The base `describe()` assembles the sentence.
- [ ] **Step 4: Run the tests and confirm they pass.** Run `bash scripts/import.sh && bash scripts/test.sh tiles/rules/test_tile_effect.gd`.
- [ ] **Step 5: Commit.** `git commit -m "feat: add tile effects that describe themselves"`

### Task 3: Triggers and their events

**Files:**
- Create: `tiles/rules/tile_trigger.gd` and, under `tiles/rules/events/`: `placed_trigger.gd`, `flips_trigger.gd`, `meld_trigger.gd`, `burgeon_trigger.gd`, `present_trigger.gd`
- Test: `test/unit/tiles/rules/test_tile_trigger.gd`

**Interfaces:**
- Consumes: Task 1.
- Produces:
  - `class_name TileTrigger extends GameData`. It is the abstract base, with `@export var where: TileWhere` and `@export var whose: TileWhose`, and the methods `describe() -> String`, `glyph_name() -> StringName` and `is_valid() -> bool`.
  - Subclasses `PlacedTrigger`, `FlipsTrigger`, `MeldTrigger`, `BurgeonTrigger` and `PresentTrigger`. `PresentTrigger` adds `@export var threshold: int = 3`. Their glyph names are `&"placed"`, `&"flips"`, `&"meld"`, `&"burgeon"` and `&"present"`.
- Copy rules. Every sentence starts `"Flips when "` and ends `"."`:
  - **Placed:** `with_article(subject(singular)) + " is placed" + reach`.
  - **Flips:** `with_article(subject(singular)) + " flips" + reach`.
  - **Meld:** `"a meld forms" + place`. `whose` is ignored.
  - **Burgeon:** `"a burgeon forms" + place`. `whose` is ignored.
  - **Present:** `"%d or more " % threshold + subject(plural) + " are present" + reach`.
- `is_valid()` is false for `THIS_TILE` on every event, and false for `threshold < 1`.

- [ ] **Step 1: Write the failing tests.**
```gdscript
func test_placed_reads_with_the_place_before_the_owner() -> void:
	assert_eq(_trigger(PlacedTrigger, TileWhere.Reach.ADJACENT, TileWhose.Owner.RIVAL).describe(),
			"Flips when an adjacent rival tile is placed.")

func test_flips_puts_a_distance_after_the_verb() -> void:
	assert_eq(_trigger(FlipsTrigger, TileWhere.Reach.WITHIN, TileWhose.Owner.RIVAL).describe(),
			"Flips when a rival tile flips within 2 steps.")

func test_meld_and_burgeon_name_where_they_form() -> void:
	assert_eq(_trigger(MeldTrigger, TileWhere.Reach.ADJACENT, TileWhose.Owner.ANY).describe(), "Flips when a meld forms adjacent.")
	assert_eq(_trigger(BurgeonTrigger, TileWhere.Reach.WITHIN, TileWhose.Owner.ANY).describe(), "Flips when a burgeon forms within 2 steps.")

func test_present_counts_plural_tiles() -> void:
	var trigger := _trigger(PresentTrigger, TileWhere.Reach.ANYWHERE, TileWhose.Owner.ANY, TileWhose.Kinship.SHARES)
	trigger.threshold = 3
	assert_eq(trigger.describe(), "Flips when 3 or more tiles that share its domain are present anywhere.")

func test_a_trigger_on_this_tile_is_invalid() -> void:
	assert_false(_trigger(FlipsTrigger, TileWhere.Reach.THIS_TILE, TileWhose.Owner.ANY).is_valid())
```
- [ ] **Step 2: Run it and confirm it fails.** Run `bash scripts/test.sh tiles/rules/test_tile_trigger.gd`.
- [ ] **Step 3: Implement the base and the five subclasses**, mirroring Task 2.
- [ ] **Step 4: Run the tests and confirm they pass.** Run `bash scripts/import.sh && bash scripts/test.sh tiles/rules/test_tile_trigger.gd`.
- [ ] **Step 5: Commit.** `git commit -m "feat: add tile flip triggers that describe themselves"`

---

## Phase 2 — Slots, the tile and the placeholder roster

### Task 4: Clay, glaze, fuel and atmosphere

**Files:**
- Create: `tiles/atmosphere.gd`, `tiles/clay.gd`, `tiles/glaze.gd`, `tiles/glaze_variant.gd`, `tiles/fuel.gd`, `tiles/tile_colours.gd`
- Test: `test/unit/tiles/test_slots.gd`, `test/unit/tiles/test_tile_colours.gd`

**Interfaces:**
- Consumes: `TileEffect` and `TileTrigger` (Phase 1), and `Domain.Kind`.
- Produces:
  - `class_name Atmosphere extends RefCounted`, with `enum Kind {OXIDATION, REDUCTION}` and `static func name_of(kind: Kind) -> String` returning `"Oxidation"`/`"Reduction"`.
  - `class_name Clay extends GameData`, with:
    - `@export var clay_name: String`;
    - `@export var domains: Array[Domain.Kind]`, one or two entries;
    - `@export var body_colour: Color`;
    - `@export var marble_colour: Color = Color(0, 0, 0, 0)` (alpha 0 means not marbled);
    - `@export var effect: TileEffect` and `@export var trigger: TileTrigger`;
    - `func domain_names() -> String`, which returns `"Forest"` or `"Forest and Flame"`.
  - `class_name GlazeVariant extends GameData`, with `@export var look_name: String`, `@export var colour: Color` and `@export var effect: TileEffect`.
  - `class_name Glaze extends GameData`, with:
    - `@export var glaze_name: String`;
    - `@export var trigger: TileTrigger`;
    - `@export var oxidation: GlazeVariant` and `@export var reduction: GlazeVariant`;
    - `func variant(atmosphere: Atmosphere.Kind) -> GlazeVariant`.
  - `class_name Fuel extends GameData`, with `@export var fuel_name: String` and `@export var atmosphere: Atmosphere.Kind`.
  - `class_name TileColours extends RefCounted`, with `static func domain(kind: Domain.Kind) -> Color`. It returns the `color` of `res://data/realm/influence_effect/<lowercase domain>.tres`, so the rim reuses the influence-effect colour (#227).
  - A domain's display name is its `Domain.Kind` key, capitalised (`"Forest"`).

- [ ] **Step 1: Write the failing tests.**
  - `test_a_glaze_picks_its_variant_by_atmosphere`: build a `Glaze` with two variants and assert `variant(OXIDATION) == oxidation` and `variant(REDUCTION) == reduction`. These are the same objects, read back.
  - `test_a_two_domain_clay_names_both`: `domains = [FOREST, FLAME]` gives `domain_names() == "Forest and Flame"`.
  - `test_the_rim_colour_is_the_influence_effect_colour`: `TileColours.domain(Domain.Kind.FOREST) == load("res://data/realm/influence_effect/forest.tres").color`.
- [ ] **Step 2: Run them and confirm they fail.**
- [ ] **Step 3: Implement the six scripts.**
- [ ] **Step 4: Run the tests and confirm they pass.** Run `bash scripts/import.sh && bash scripts/test.sh tiles`.
- [ ] **Step 5: Commit.** `git commit -m "feat: add clay, glaze, fuel and atmosphere"`

### Task 5: Lustres and the stand-in entity

**Files:**
- Create: `tiles/lustre_entity.gd`, `tiles/lustre.gd`, `tiles/lustre_list.gd`
- Test: `test/unit/tiles/test_lustre_list.gd`

**Interfaces:**
- Produces:
  - `class_name LustreEntity extends GameData`, with `@export var entity_name: String`.
  - `class_name Lustre extends GameData`, with:
    - `@export var lustre_name: String`;
    - `@export var tier: int = 1`;
    - `@export var ability: TileEffect`;
    - `@export var entity: LustreEntity`;
    - `func describe() -> String`, which returns `ability.describe(entity.entity_name)`.
  - `class_name LustreList extends GameData`, with `@export var entity: LustreEntity`, `@export var lustres: Array[Lustre]`, `func unlocked(bond_tier: int) -> Array[Lustre]` (keeps `tier <= bond_tier`, in list order) and `func highest_tier() -> int`.
  - **Why the list is separate:** the entity doesn't list its lustres. The list does, and each lustre points at its entity, which avoids a cyclic `.tres` reference. "The lustre names its entity" (#218) holds through `Lustre.entity`.

- [ ] **Step 1: Write the failing tests.**
  - `test_bond_tier_one_unlocks_only_tier_one`: a list of tiers `[1, 2, 2]` gives `unlocked(1).size() == 1` and `unlocked(2).size() == 3`.
  - `test_highest_tier`: it equals 2.
  - `test_a_lustre_describes_with_its_entity`: a `ManifestAction` ability on entity `"Moss Warden"` gives `"Manifest the Moss Warden's presence."`.
- [ ] **Step 2: Run them and confirm they fail.** **Step 3: Implement the three scripts.** **Step 4: Confirm the tests pass** with `bash scripts/import.sh && bash scripts/test.sh tiles`. **Step 5: Commit.** `git commit -m "feat: add lustres and the lustre list"`

### Task 6: The fired tile

**Files:**
- Create: `tiles/tile.gd`
- Test: `test/unit/tiles/test_tile.gd`

**Interfaces:**
- Consumes: Tasks 4 and 5.
- Produces `class_name Tile extends RefCounted`. It is a value: never mutated after `create`.
  - `static func create(clay: Clay, glaze: Glaze, atmosphere: Atmosphere.Kind, lustre: Lustre = null) -> Tile`
  - The fields `clay`, `glaze`, `atmosphere` and `lustre`, which are read only by convention.
  - `func key() -> String`. It is `"%s|%s|%d|%s"` over the slot ids of clay and glaze, the atmosphere, and the lustre's slot id or `""`. A slot id is the resource's `resource_path`, falling back to `"id:%d" % get_instance_id()` for an unsaved resource. Authored data always has a path, and the fallback keeps test-built slots distinct.
  - `func base_key() -> String`, which is `key()` with the lustre field empty. The copy cap counts by this.
  - `func variant() -> GlazeVariant`, and `func domains() -> Array[Domain.Kind]`, which returns a copy.
  - `func front_effect() -> TileEffect`, which is the variant's effect, and `func front_trigger() -> TileTrigger`, which is `glaze.trigger`.
  - `func back_effect() -> TileEffect` and `func back_trigger() -> TileTrigger`, which are the clay's.
  - `func with_lustre(new_lustre: Lustre) -> Tile`. It returns a **new** tile, or `null` when this tile is already lustred.
  - `func display_name() -> String`. It is `"<clay_name> · <glaze_name> <look_name>"`, plus `" · ✦ <lustre_name>"` when lustred.
- Tests compare **keys** (Strings), never `Tile` objects. `assert_eq` on Objects is identity, and `with_lustre` returns a new object.

- [ ] **Step 1: Write the failing tests.** Build the slots in memory (`Clay.new()` and so on), so this task doesn't wait for Task 7's data.
  - `test_identical_slots_make_identical_keys`: two `Tile.create` calls with the same inputs give equal `key()`.
  - `test_the_atmosphere_changes_the_key_and_the_front_only`: oxidation and reduction tiles have different keys, different `front_effect()` and the same `back_effect()`.
  - `test_the_front_trigger_belongs_to_the_glaze_in_both_atmospheres`: `front_trigger()` is `glaze.trigger` for both. Compare with `assert_same`, since this one is the same object by design.
  - `test_with_lustre_returns_a_new_tile_with_the_same_base`: `lustred.key() != plain.key()`, `lustred.base_key() == plain.key()` and `plain.lustre == null`, so the original is unchanged.
  - `test_a_lustred_tile_takes_no_second_lustre`: `lustred.with_lustre(other) == null`.
- [ ] **Step 2: Run them and confirm they fail.** **Step 3: Implement `Tile`.** **Step 4: Confirm the tests pass** with `bash scripts/import.sh && bash scripts/test.sh tiles/test_tile.gd`. **Step 5: Commit.** `git commit -m "feat: add the fired tile as a value of its slots"`

### Task 7: The placeholder roster

**Files:**
- Create: `tiles/tile_roster.gd`, `tiles/bag_rules.gd`
- Create data:
  - `data/tiles/clay/{moss_loam,cinder_clay,ashwood_clay}.tres`
  - `data/tiles/glaze/{copper,iron,cobalt}.tres`
  - `data/tiles/fuel/{dry_pine,damp_sawdust}.tres`
  - `data/tiles/lustre_entity/moss_warden.tres`
  - `data/tiles/lustre/{sap_glow,deep_roots,wardens_grove}.tres`
  - `data/tiles/lustre_list/moss_warden.tres`
  - `data/tiles/tile_roster/placeholder.tres`
  - `data/tiles/bag_rules/default.tres`
- Test: `test/unit/tiles/test_placeholder_roster.gd`

**Interfaces:**
- Produces:
  - `class_name TileRoster extends GameData`, with `@export var clays: Array[Clay]`, `glazes: Array[Glaze]`, `fuels: Array[Fuel]`, `lustre_list: LustreList`, `starting_clay: int = 8`, `starting_glaze: int = 8`, `starting_fuel: int = 12` and `starting_bond_tier: int = 1`.
  - `class_name BagRules extends GameData`, with `@export var min_size: int = 12`, `max_size: int = 20`, `copy_cap: int = 3` and `shortlist: int = 3`.
  - The path constants `TileRoster.PLACEHOLDER_PATH := "res://data/tiles/tile_roster/placeholder.tres"` and `BagRules.DEFAULT_PATH := "res://data/tiles/bag_rules/default.tres"`.
- Authored content (#227 as amended by #232). Each effect and trigger is a sub-resource inside its slot's `.tres`, and **every one authors both a `TileWhere` and a `TileWhose`**, because `is_valid()` is false without them. An owner or kinship the table doesn't give is `ANY`. Stay and Manifest use `THIS_TILE` with `ANY`/`ANY`. `steps` is 2 wherever `WITHIN` is used.

**Clays.** `domains` and colours (linear), then effect and trigger:

| Clay | Domains | Body colour | Marble colour | Effect | Trigger |
|---|---|---|---|---|---|
| Moss loam | Forest | `(0.42, 0.38, 0.28)` | none | Root, ADJACENT, OWN | Burgeon, WITHIN 2 |
| Cinder clay | Flame | `(0.28, 0.24, 0.24)` | none | Project, WITHIN 2 | Placed, ADJACENT, RIVAL |
| Ashwood clay | Forest + Flame | `(0.5, 0.46, 0.4)` | `(0.28, 0.24, 0.24, 1)` | Flip, ADJACENT, RIVAL, DIFFERS | Present 3, ANYWHERE, ANY, SHARES |

**Glazes.** One trigger per glaze. Each variant gives its look, colour (linear) and effect:

| Glaze | Trigger | Oxidation variant | Reduction variant |
|---|---|---|---|
| Copper | Meld, ADJACENT | Turquoise `(0.25, 0.7, 0.75)`: Project, ADJACENT | Oxblood `(0.5, 0.08, 0.12)`: Flip, ADJACENT, ANY, DIFFERS |
| Iron | Flips, ADJACENT, OWN | Amber `(0.9, 0.78, 0.35)`: Root, THIS_TILE, for each ADJACENT OWN | Tenmoku `(0.1, 0.08, 0.07)`: Root, ADJACENT, ANY, SHARES |
| Cobalt | Flips, WITHIN 2, RIVAL | Blue `(0.15, 0.32, 0.85)`: Flip, ADJACENT, RIVAL | Indigo `(0.2, 0.15, 0.5)`: Project, THIS_TILE, for each WITHIN 2 OWN |

**Fuels:** Dry pine gives OXIDATION, and Damp sawdust gives REDUCTION.

**Entity and lustres:** the entity is the Moss Warden. Its lustres are:
- Sap glow, tier 1: Root, THIS_TILE;
- Deep roots, tier 2: Stay;
- Warden's grove, tier 2: Manifest.

- [ ] **Step 1: Write the failing tests.** Load the roster from `PLACEHOLDER_PATH`.
  - `test_the_roster_has_three_clays_three_glazes_two_fuels_and_three_lustres`.
  - `test_every_placeholder_sentence`: build every expected sentence from the table, and compare it with the matching `describe()`:
```gdscript
const EXPECTED := {
	"Moss loam": ["Root each adjacent own tile.", "Flips when a burgeon forms within 2 steps."],
	"Cinder clay": ["Project this tile's domain influence within 2 steps.", "Flips when an adjacent rival tile is placed."],
	"Ashwood clay": ["Flip each adjacent rival tile whose domain differs.", "Flips when 3 or more tiles that share its domain are present anywhere."],
	"Copper": ["Flips when a meld forms adjacent.", "Project this tile's domain influence onto adjacent tiles.", "Flip each adjacent tile whose domain differs."],
	"Iron": ["Flips when an adjacent own tile flips.", "Root this tile once for each adjacent own tile.", "Root each adjacent tile that shares its domain."],
	"Cobalt": ["Flips when a rival tile flips within 2 steps.", "Flip each adjacent rival tile.", "Project this tile's domain influence once for each own tile within 2 steps."],
	"Sap glow": ["Root this tile."],
	"Deep roots": ["Stay on the board instead of returning."],
	"Warden's grove": ["Manifest the Moss Warden's presence."],
}
```
    Clay entries are `[effect, trigger]`. Glaze entries are `[trigger, oxidation effect, reduction effect]`. Lustre entries are `[Lustre.describe()]`.
  - `test_every_rule_is_valid_and_no_slot_uses_a_lustre_only_action`: every clay and variant effect has `is_valid()` true and `lustre_only()` false, and every trigger has `is_valid()` true.
  - `test_the_set_covers_every_vocabulary_entry`. Across the roster, collect the script of every effect and trigger, every `Reach`, every `Owner` and every `Kinship`. Assert:
    - all five action scripts are present;
    - all five event scripts are present;
    - all four reaches, three owners and three kinships are present;
    - at least one `for_each` is set.
  - `test_every_glaze_colour_stays_clear_of_the_roster_domain_colours`: for every variant colour and every domain of every roster clay, the distance between the two colours as `Vector3`s is `>= 0.3`.
  - `test_starting_stock_and_bag_rules`: the roster's starting amounts are `8`, `8`, `12` and `1`. `BagRules` is `12`, `20`, `3`, `3`.
  - `test_a_fresh_stock_can_fill_one_bag`: with both shrine domains reaching the Altar, the starting stock fires at least one bag's minimum under the copy cap. Assert both:
    - `roster.clays.size() * roster.starting_clay >= rules.min_size`, which is 24 ≥ 12;
    - `roster.clays.size() * roster.glazes.size() * 2 * rules.copy_cap >= rules.min_size`, meaning there are enough distinct base tiles under the cap.

    One domain alone allows only 8 firings (a single Forest clay). That is a known limit of the placeholder amounts, and the test doesn't assert it.
- [ ] **Step 2: Run them and confirm they fail.**
- [ ] **Step 3: Implement the two scripts and author every `.tres`.** Run `bash scripts/assign-uids.sh` afterwards.
- [ ] **Step 4: Run the tests and confirm they pass.** Run `bash scripts/import.sh && bash scripts/test.sh tiles`.
- [ ] **Step 5: Commit.** Commit the data and the uid headers. `git commit -m "feat: author the placeholder clays, glazes, fuels and lustres"`

---

## Phase 3 — Stock, kiln, cabinet and bags

### Task 8: The material stock

**Files:**
- Create: `tiles/material_stock.gd`
- Test: `test/unit/tiles/test_material_stock.gd`

**Interfaces:**
- Produces `class_name MaterialStock extends RefCounted`:
  - `static func starting(roster: TileRoster) -> MaterialStock`
  - `func count(item: GameData) -> int`, which is 0 for anything never added
  - `func take(item: GameData) -> bool`, which is false at 0 and changes nothing
  - `func add(item: GameData, amount: int) -> void`
  - `func refill(roster: TileRoster) -> void`, which sets every roster item to its starting amount: the debug refill (#227)

- [ ] **Step 1: Write the failing tests.**
  - `test_a_new_stock_holds_the_starting_amounts`: every clay is 8, every glaze 8 and every fuel 12.
  - `test_take_at_zero_refuses`.
  - `test_refill_restores_starting_amounts`.
- [ ] **Step 2: Confirm they fail.** **Step 3: Implement it.** **Step 4: Confirm they pass.** **Step 5: Commit.** `git commit -m "feat: add the placeholder material stock"`

### Task 9: Cabinet stacks

**Files:**
- Create: `tiles/cabinet.gd`
- Test: `test/unit/tiles/test_cabinet.gd`

**Interfaces:**
- Consumes: `Tile`, `BagRules`.
- Produces `class_name Cabinet extends RefCounted`, part one:
  - `func _init(bag_rules: BagRules) -> void`, with `var rules: BagRules`
  - `func add(tile: Tile, amount: int = 1) -> void`
  - `func take(tile: Tile) -> bool`, which is false when the cabinet holds none
  - `func count(tile: Tile) -> int`, by `key()`
  - `func stacks() -> Array[Tile]`: one representative tile per key with a count above 0, sorted by `key()`. A stack that reaches 0 is dropped.
  - `func total() -> int`
  - `signal changed`, emitted after every mutation in this file, including the bag operations in Tasks 11 and 12

- [ ] **Step 1: Write the failing tests.**
  - `test_identical_tiles_stack`: adding two `Tile.create` with the same slots gives `count == 2` and `stacks().size() == 1`.
  - `test_a_lustred_copy_is_its_own_stack`.
  - `test_taking_the_last_copy_drops_the_stack`.
  - `test_changed_is_emitted_on_add`, using `watch_signals`.
- [ ] **Step 2: Confirm they fail.** **Step 3: Implement it.** **Step 4: Confirm they pass.** **Step 5: Commit.** `git commit -m "feat: add the cabinet's stacks"`

### Task 10: The kiln: fire, gate and lustre

**Files:**
- Create: `tiles/kiln.gd`
- Test: `test/unit/tiles/test_kiln.gd`

**Interfaces:**
- Consumes: `TileRoster`, `MaterialStock`, `Cabinet`, `AltarReading`.
- Produces `class_name Kiln extends RefCounted`:
  - `func _init(tile_roster: TileRoster, material_stock: MaterialStock, tile_cabinet: Cabinet) -> void`, with the fields `roster`, `stock` and `cabinet`, `var bond_tier: int` (from `roster.starting_bond_tier`) and `var grail_capacity := 1`.
  - `func clay_refusal(clay: Clay, reading: AltarReading) -> String`. It names the missing domains: `"Needs a Forest shrine reaching the Altar"`, or `"Needs a Forest and a Flame shrine reaching the Altar"`. It is `""` when every domain has `count_for(domain) >= 1`.
  - `func fire_refusal(clay: Clay, glaze: Glaze, fuel: Fuel, reading: AltarReading) -> String`. It returns the first of: the clay lock; `"No <clay_name> in stock"`; `"No <glaze_name> in stock"`; `"No <fuel_name> in stock"`; or `""`.
  - `func preview(clay: Clay, glaze: Glaze, fuel: Fuel) -> Tile`, which uses nothing.
  - `func fire(clay: Clay, glaze: Glaze, fuel: Fuel, reading: AltarReading) -> Tile`. It returns `null` on refusal. Otherwise it takes one of each, adds the tile to the cabinet and returns it.
  - `func fire_many(clay: Clay, glaze: Glaze, fuel: Fuel, reading: AltarReading, times: int) -> Array[Tile]`. It runs `times` one-tile firings in a row and stops at the first refusal.
  - `func most_firable(clay: Clay, glaze: Glaze, fuel: Fuel, reading: AltarReading) -> int`. It is 0 when locked, and otherwise the minimum of the three stocks.
  - `func fuel_for(atmosphere: Atmosphere.Kind) -> Fuel`: the first roster fuel of that atmosphere with stock, else the first of that atmosphere.
  - `func lustre_refusal(lustre: Lustre) -> String`: `"Needs bond tier II"` (Roman numeral) when `lustre.tier > bond_tier`, else `""`.
  - `func lustre(tile: Tile, chosen: Lustre) -> Tile`. It returns `null` when the tile is already lustred, the cabinet holds none, or `lustre_refusal` isn't `""`. Otherwise it takes one copy, adds `tile.with_lustre(chosen)` and returns the new tile. It costs nothing.
  - `func raise_bond() -> void`: the debug raise, capped at `roster.lustre_list.highest_tier()`.

- [ ] **Step 1: Write the failing tests.** Load the roster, and build the `AltarReading` with `AltarReading.of(hexes, zones)` from Forest and Flame zones (`InfluenceZone.project(...)`, as `test_altar_reading.gd` does).
  - `test_a_forest_clay_is_locked_without_a_forest_shrine`: an empty reading gives the exact copy.
  - `test_a_two_domain_clay_needs_both_shrines`: a Forest-only reading gives `"Needs a Flame shrine reaching the Altar"`.
  - `test_firing_consumes_one_of_each_and_adds_the_tile`: the stocks go 8→7, 8→7 and 12→11, and `cabinet.count(tile) == 1`.
  - `test_the_same_inputs_always_make_the_same_tile`: two fires give equal `key()`.
  - `test_the_fuel_sets_the_variant`: Dry pine with copper gives look `"Turquoise"`, and Damp sawdust gives `"Oxblood"`.
  - `test_fire_many_stops_when_stock_runs_out`: after setting the stock to 2, `fire_many(..., 5).size() == 2`.
  - `test_a_locked_clay_fires_nothing`: it returns null, and the stock is unchanged.
  - `test_lustring_moves_one_copy_between_stacks`: with 3 plain copies, lustring leaves 2 plain and 1 lustred. Compare the returned tile's `key()` with `cabinet.stacks()` keys.
  - `test_a_tier_two_lustre_is_refused_at_bond_one_and_allowed_after_a_raise`.
  - `test_a_lustred_tile_cannot_be_lustred_again`.
- [ ] **Step 2: Confirm they fail.** **Step 3: Implement it.** **Step 4: Confirm they pass** with `bash scripts/import.sh && bash scripts/test.sh tiles`. **Step 5: Commit.** `git commit -m "feat: add the kiln that fires and lustres tiles"`

### Task 11: Bags: contents, limits and names

**Files:**
- Create: `tiles/bag.gd`, `tiles/bag_status.gd`
- Modify: `tiles/cabinet.gd`
- Test: `test/unit/tiles/test_bags.gd`

**Interfaces:**
- Produces:
  - `class_name Bag extends RefCounted`, with:
    - `var bag_name: String` and `var travelling := false`;
    - `func listed() -> int` and `func listed_of(tile: Tile) -> int`;
    - `func entries() -> Array[Tile]`, which gives one tile per listed key, sorted by key.
  - `class_name BagStatus extends RefCounted`, with:
    - `enum State {READY, SHORT, INVALID}`;
    - `var state: State`, `var owned: int` and `var listed: int`;
    - `var missing: Dictionary[String, int]` (key → copies missing);
    - `func missing_tiles() -> Array[Tile]`.
  - On `Cabinet`:
    - `var bags: Array[Bag]`
    - `func new_bag() -> Bag`: named `"Bag N"`, where N is the lowest positive integer not already used by a bag named exactly `"Bag N"`
    - `func delete_bag(bag: Bag) -> void`
    - `func rename_bag(bag: Bag, new_name: String) -> void`: a name that is empty after `strip_edges()` changes nothing
    - `func add_refusal(bag: Bag, tile: Tile) -> String`. The refusals, in order:
      - `"This bag is full"` when `listed() >= rules.max_size`;
      - `"Copy cap reached"` when the listed copies sharing `tile.base_key()` are `>= rules.copy_cap`;
      - `"No more in the cabinet"` when `listed_of(tile) >= count(tile)`;
      - `""` otherwise.
    - `func add_to_bag(bag: Bag, tile: Tile) -> String`: the refusal, or adds one copy and returns `""`
    - `func remove_from_bag(bag: Bag, tile: Tile) -> void`, which drops the entry at 0
    - `func status(bag: Bag) -> BagStatus`:
      - `owned` is the sum over entries of `min(listed, count)`;
      - `missing` is each entry's shortfall;
      - the state is INVALID when `owned < rules.min_size`, SHORT when `owned < listed`, and READY otherwise.

- [ ] **Step 1: Write the failing tests.**
  - `test_a_new_bag_takes_the_lowest_unused_number`: make "Bag 1" and "Bag 2", delete "Bag 1", and the next new bag is "Bag 1". There are never two with the same name.
  - `test_renaming_to_blank_keeps_the_name`.
  - `test_the_copy_cap_counts_lustred_and_plain_copies_together`: list 2 lustred and 1 plain copy of one base, and a further plain add is refused with `"Copy cap reached"`.
  - `test_a_full_bag_refuses`, at 20.
  - `test_a_bag_cannot_list_more_than_the_cabinet_holds`.
  - `test_two_bags_may_list_the_same_copies`: with 3 copies, both bags list 3, and both statuses count `owned == 3`.
  - `test_status_ready_short_and_invalid`:
    - 12 owned and listed gives READY;
    - remove copies from the cabinet with `take` until owned is 12 of 13 listed, which gives SHORT with `missing` naming the key;
    - 5 owned gives INVALID.
  - `test_deleting_a_bag_leaves_the_cabinet_untouched`.
- [ ] **Step 2: Confirm they fail.** **Step 3: Implement it.** **Step 4: Confirm they pass.** **Step 5: Commit.** `git commit -m "feat: add named bags with size bounds and a copy cap"`

### Task 12: Travelling and the snapshot

**Files:**
- Create: `tiles/bag_snapshot.gd`
- Modify: `tiles/cabinet.gd`
- Test: `test/unit/tiles/test_bag_travel.gd`

**Interfaces:**
- Produces:
  - On `Cabinet`:
    - `func travelling_count() -> int`, which counts every marked bag, valid or not
    - `func travel_refusal(bag: Bag) -> String`: `"Needs N more tiles to travel"` when INVALID; otherwise `"Only 3 bags can travel"` (using `rules.shortlist`) when the bag is unmarked and `travelling_count() >= rules.shortlist`; otherwise `""`
    - `func mark_travel(bag: Bag) -> String`
    - `func unmark_travel(bag: Bag) -> void`, which always succeeds
    - `func snapshot() -> Array[BagSnapshot]`
  - `class_name BagSnapshot extends RefCounted`, with `var bag_name: String` and `var tiles: Array[Tile]`, one entry per **owned** listed copy. It includes only bags that are travelling **and** not INVALID at the moment it is called (#224, #232).

- [ ] **Step 1: Write the failing tests.**
  - `test_an_invalid_bag_cannot_be_marked`: with 5 tiles, the refusal is `"Needs 7 more tiles to travel"`.
  - `test_the_shortlist_caps_marked_bags`: the fourth valid bag is refused.
  - `test_a_short_bag_snapshots_only_what_is_owned`: 13 listed and 12 owned give `tiles.size() == 12`.
  - `test_lustring_a_listed_copy_leaves_the_bag_listing_it`: lustring through a `Kiln` leaves `listed_of(plain) == 3`. The status drops from READY to SHORT, or to INVALID at the boundary.
  - `test_an_invalid_travelling_bag_keeps_its_mark_and_is_not_snapshotted`: mark a bag at exactly 12, then lustre one listed copy. The bag is still `travelling`, `travelling_count()` is unchanged, and `snapshot()` has no entry with its name.
  - `test_deleting_a_travelling_bag_frees_its_slot`.
- [ ] **Step 2: Confirm they fail.** **Step 3: Implement it.** **Step 4: Confirm they pass** with `bash scripts/test.sh tiles`. Then run `bash scripts/test.sh` and confirm the whole suite still passes. **Step 5: Commit.** `git commit -m "feat: mark bags to travel and snapshot them for the parade"`

---

## Phase 4 — Record the decisions

### Task 13: README and ADRs

**Files:**
- Create: `documentation/adr/0024-tile-rules-are-a-closed-vocabulary-that-describes-itself.md`, `documentation/adr/0025-firing-and-lustring-at-the-altar.md`, `documentation/adr/0026-the-cabinet-holds-tiles-and-bags-are-loadouts.md`, `documentation/adr/0027-the-mooring-is-the-one-wing-a-rule-knows.md`
- Modify: `documentation/adr/0002-tiles-are-the-only-playable-object.md`, `documentation/adr/0015-the-realm-grows-by-rings-then-wings.md`, `documentation/adr/0022-tiles-are-clay-glaze-and-lustre.md`, `README.md`, `CLAUDE.md`

This task has no code and no test. It follows the house ADR shape: title, *amends* line, decision sections, *Considered options*, *Consequences*. Link each ADR's source tickets.

- [ ] **Step 1: Write the four ADRs.**
  - **0024** (#216, #232): the closed vocabulary of where, whose, event and action, with the *for each* tally. It covers:
    - `describe()` as the only rule text;
    - adjacency-graph places only, never directions;
    - no score actions;
    - no target count or target choice (#232).

    Considered options: authored sentences, directional places, a target count.
  - **0025** (#218, #219, #220, #221): Fire and Lustre are two Altar actions. It covers:
    - deterministic, immediate, one-tile firing with a grail capacity of 1, which consumes all three slots;
    - fire ×N is N one-tile firings;
    - shrines gate clays by domain (at least one per domain) and never change the tile;
    - lustring is separate, free in M3, permanent, at most one per tile, and bond-gated through the stand-in entity;
    - the Altar's action ring (Summon, Fire, Lustre, Carry).
  - **0026** (#223, #224, #232): it amends `adr/0002`.
    - The **cabinet** holds every owned tile as counts per composition, with no capacity.
    - A **bag** is a named loadout listing cabinet tiles. **"Deck" is retired.**
    - It records the size bounds, the copy cap ignoring lustre, short and invalid, the shortlist, the snapshot, deletion, and that bags are never edited automatically.
    - It records the realm-owned `Cabinet` and no autoload.
  - **0027** (#225, #232): it amends `adr/0015`.
    - The Shipyard Mooring is a 5-hex T-head pier wing that every realm has from the start, outside Swell's four.
    - It is root-hex-only. No wing attaches to it. It is pushed out by ring Swells. It is kept clear by a fixture piece.
    - It starts on the rim edge facing the default camera.
    - It is **the one wing a rule knows about**.
- [ ] **Step 2: Amend the existing ADRs.**
  - `0002`: replace "deck names only a loadout drawn from a bag" with a pointer to 0026.
  - `0015`: add a line under *Consequences* naming 0027's exception.
  - `0022`: add that a glaze's variants differ in **look and effect** and that **the trigger belongs to the glaze** (#227).
- [ ] **Step 3: Update `README.md`.**
  - *Terminology*: add **Cabinet**, redefine **Bag** as a loadout, and remove **Deck**. Lustre "imparted in a separate lustring at the Altar", not "when fired".
  - *The Core Loop* diagram: `tiles ──► cabinet ──► bags`.
  - *Realm → Altar*: three actions, Summon, Fire and **Lustre**, on an action ring with Carry.
  - *Realm → Shipyard Mooring*: the pier wing, and **Bags** in place of **Decks**.
  - *Pageant Rules*: a tile returns to the **bag** in play.
  - *Clay and Tile Firing*: deterministic firing, shrines gating clays, and lustring.
  - *Settled Decisions*: entries for 0024–0027, and replace the "deck survives only as..." sentence.
  - *Open Design Questions → Lustre economy*: remove "Can a single tile carry two lustres?" (answered: no, #218).
  - *Related Docs*: list 0024–0027.
- [ ] **Step 4: Update `CLAUDE.md` → Architecture.** Add `tiles/` to the system notes ("Tile data and rules live in `tiles/`; it reads realm types and realm reads tiles only from the scene layer"). Add the lustre lists line under **`GameData`**, if it is still worded as "glaze".
- [ ] **Step 5: Commit.** `git commit -m "docs: record the cabinet, bags, firing, vocabulary and the Mooring"`
