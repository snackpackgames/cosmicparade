# Realm Node Composition Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Reorganise `realm/` into `board/` and `influence/`, move carrying into `common/carry/` as a
composable `Carriable` node, make every board piece a `BoardPiece` node built from a
`PieceDefinition` recipe with component child nodes, and make every visible thing draw itself, with
no change in behaviour.

**Architecture:** Five phases, each leaving the suite green: pure moves (Task 1); the refusal mark
moves onto the hex (Task 2); the `BoardPiece` resource is renamed to `PieceDefinition` (Task 3); new
building blocks land unwired: common carry primitives, `PrismStack`, influence components and the
`BoardPiece` node (Tasks 4–7); one cut-over switches the realm to them and deletes the adapters and
views (Task 8); then the decision records (Task 9). The cut-over is a single task because `Carry`
cannot hold a `Carried` and a `Carriable` at once without throwaway adapters.

**Tech Stack:** Godot 4.7.2, GDScript, GUT 9.7.1.

**Spec:** `documentation/plans/2026-12-01-realm-node-composition-design.md`

## Global Constraints

- **No behaviour change.** No new rule, criterion, verb or visual. Placeholder colours and sizes
  are copied verbatim from the script they come from (`FurnitureView`, `RefusalDisplay`,
  `SpillDisplay`).
- Every script declares a `class_name`. After adding one, run `bash scripts/import.sh` before tests.
- Move files with `git mv`, **always with their `.uid` sidecar**. Re-point every `res://realm/...`
  string (scripts, `.tscn`, `.tres`, shaders' `#include`, `scripts/bake-meshes.sh`, tests).
- `common/` has no dependency on `realm/`: `grep -rn "RealmState\|RealmGeometry\|BoardPiece\|PlacementCriterion\|HexSpace" common/` returns nothing at the end of every task.
- Signals go up, calls go down. A component never writes to `RealmState` or `RealmGeometry`; its
  owner does, in answer to the component's signal.
- No type tests (`is`, `as` on a collaborator) to decide behaviour. Capability is "has the
  component child", looked up by its fixed child name.
- A component's answers (`hexes_at`, `verdict_at`, `zone_over`) work on a node that is not in the
  tree and not at the pose asked about.
- Full `snake_case` names; no `def`, `inst`, `rs`.
- Commit messages end with the session's attribution lines.
- Never use worktrees. Branch: `feature/realm-node-composition`, cut from `docs/realm-node-composition-design`.
- Run the whole suite (`bash scripts/test.sh`) and `bash scripts/lint.sh` at the end of every task.
  Record the baseline count of passing tests in Task 1; it may only move by the tests a task adds or ports.

## Review Focus

1. **A shrine fed, then relocated, keeps its offering; two shrines from one `.tres` never share a
   vessel.** Each `BoardPiece.create` builds its own `Vessel`, and relocating is a pose change on
   the same node. Pinned in Task 7 and Task 8.
2. **Cancelling an inventory lift or a Swell wing leaves no node behind.** A constructed piece or
   wing is freed on cancel, and no ghost prisms remain. Pinned in Task 8 (`test_realm.gd`).
3. **Wing relocation:** pieces riding the wing keep their identity (same node) and turn with it;
   straddlers are freed and announced as `piece_returned(definition)`. Pinned in Task 8.
4. **Refused hexes off the board.** A hex space can only mark itself, so an off-board failing hex
   gets no mark; the held ghost's refused tint covers it. `mark_refused` must ignore off-board
   hexes without error. Pinned in Task 2. *(Visible difference from today: previously a red slab
   floated where there is no hex. Raise this with the maintainer at review.)*
5. **Answers off-tree and off-pose.** `verdict_at`/`hexes_at` on a `BoardPiece` that was never
   added to the tree, and `PlacementRules.survey`, never move or reparent a node. Pinned in Task 7.

---

### Task 1: Move board and influence code into their directories

Pure moves: no code change beyond paths.

**Files:**
- `git mv` to `realm/board/`: `realm_board.gd/.tscn`, `hex_space.gd/.tscn`, `board_material.gd`,
  `lid_surface.gdshader`, `riser_surface.gdshader`, `hex_seam.gdshaderinc`, `hex_prism_bake.gd`,
  `hex_prism_bake_runner.gd`, `realm_geometry.gd`, `realm_state.gd`, `footprint.gd`,
  `wing.gd/.tscn`, `placed_wing.gd`, `wing_shape.gd`, `board_piece.gd`, `board_placement.gd`,
  `furniture.gd`, `shrine.gd`, `altar.gd`, `placement_context.gd`, `placement_criterion.gd`,
  `placement_rules.gd`, `placement_survey.gd`, `placement_verdict.gd`, and the five `*_criterion.gd`.
- `git mv` to `realm/influence/`: `domain.gd`, `influence_zone.gd`, `elevation.gd`, `meld.gd`,
  `meld_region.gd`, `meld_resolution.gd`, `effect_match.gd`, `influence_effect.gd`,
  `influence_effect_entry.gd`, `influence_effect_table.gd`, `zone_source.gd`,
  `domain_projection.gd`, `offering_vessel.gd`, `influence_reading.gd`.
- `git mv realm/hex_coordinates.gd common/hex_coordinates.gd`.
- Stay in `realm/`: `realm.gd/.tscn`, `altar_reading.gd`, `swell.gd`, `swell_tier.gd`,
  `adherent_balance.gd`, `fruit.gd`, `debug_readout.gd`, `meld_readout.gd`, `requirement_list.gd`,
  `carry.gd`, `hex_cursor.gd`, `carried*.gd`, `furniture_view.gd`, `refusal_display.gd`,
  `spill_display.gd` (these last move or die in later tasks).
- Tests: mirror each moved source's test into `test/unit/realm/board/`, `test/unit/realm/influence/`
  or `test/unit/common/`. Asset and shader tests (`test_board_material`, `test_cobble_assets`,
  `test_ground_assets`, `test_hex_prism_assets`, `test_surface_basis`) go to `test/unit/realm/board/`.
- Modify: `scripts/bake-meshes.sh:23`, `realm/realm.tscn`, every `data/realm/**/*.tres`
  `ext_resource` path, `#include` lines in the two board shaders, `preload`/`load` strings everywhere,
  `assets/realm/README.md` if it names a moved path.

- [ ] **Step 1: Record the baseline.** Run `bash scripts/test.sh 2>&1 | tail -20`; note the pass count in the commit message.
- [ ] **Step 2: Branch.** `git checkout -b feature/realm-node-composition`
- [ ] **Step 3: Do the moves** listed above with `git mv` (file and `.uid`).
- [ ] **Step 4: Re-point paths.** `grep -rln "res://realm/<name>" --include=*.gd --include=*.tscn --include=*.tres --include=*.gdshader --include=*.sh --include=*.md . | grep -v '^./documentation/plans\|^./addons\|^./.claude\|^./.agents\|^./test/prototypes'` for each moved file, and rewrite. Old plans and prototypes keep their historical paths.
- [ ] **Step 5: Verify nothing still points at an old path.** For every moved file, the grep in Step 4 returns nothing.
- [ ] **Step 6: Rebuild and test.** `bash scripts/import.sh && bash scripts/test.sh && bash scripts/lint.sh`. Expected: same pass count as Step 1, `test_all_test_scripts_load` passes.
- [ ] **Step 7: Commit.** `git commit -m "refactor: move board and influence code into realm/board and realm/influence"`

---

### Task 2: The hex marks its own refusal

**Files:**
- Modify: `realm/board/hex_space.tscn`: add `RefusalMark` (`MeshInstance3D`, `unique_name_in_owner`, `visible = false`), a flat 6-sided `CylinderMesh` sub-resource and an unshaded alpha `StandardMaterial3D` using `RefusalDisplay`'s `MARK_COLOR`, `MARK_RADIUS`, `MARK_THICKNESS`, positioned `MARK_LIFT` above the lid (local y, since the body sits at the top face).
- Modify: `realm/board/hex_space.gd`: `func show_refusal(refused: bool) -> void`, `func is_refused() -> bool`.
- Modify: `realm/board/realm_board.gd`: `func mark_refused(hexes: Array[Vector2i]) -> void` (every space shows the mark iff its hex is in `hexes`; hexes with no space are skipped), `func refused_hexes() -> Array[Vector2i]`.
- Modify: `realm/realm.gd`, `realm/realm.tscn`: `refusal.mark(...)` → `board.mark_refused(verdict.failing_hexes)`; `refusal.clear()` → `board.mark_refused([] as Array[Vector2i])`. Remove the `RefusalDisplay` node.
- Delete: `realm/refusal_display.gd(.uid)`, `test/unit/realm/test_refusal_display.gd(.uid)`.
- Test: `test/unit/realm/board/test_hex_space.gd`, `test/unit/realm/board/test_realm_board.gd`, `test/unit/realm/test_realm.gd`.

**Interfaces:**
- Produces: `HexSpace.show_refusal(refused: bool)`, `HexSpace.is_refused() -> bool`, `RealmBoard.mark_refused(hexes: Array[Vector2i])`, `RealmBoard.refused_hexes() -> Array[Vector2i]`.

- [ ] **Step 1: Port the five `test_refusal_display` tests** to `test_realm_board.gd` against `mark_refused`/`refused_hexes`, plus `test_hex_space.gd::test_a_fresh_space_shows_no_refusal`. The "not solid" test asserts `RefusalMark` is a `MeshInstance3D` with no `CollisionShape3D` descendant. Add:

```gdscript
func test_refusing_an_off_board_hex_marks_nothing_and_does_not_fail() -> void:
	var board := _board_with_core(2)
	board.mark_refused([Vector2i(0, 0), Vector2i(9, 9)] as Array[Vector2i])
	assert_eq(board.refused_hexes(), [Vector2i(0, 0)] as Array[Vector2i])
```

- [ ] **Step 2: Run** `bash scripts/test.sh realm/board/test_realm_board.gd`. Expected: FAIL, `mark_refused` not found.
- [ ] **Step 3: Implement** the scene node and the four methods. `RealmBoard.mark_refused` iterates `_spaces`.
- [ ] **Step 4: Rewire `realm.gd`** and delete `RefusalDisplay`. `test_realm.gd`'s refusal tests (`test_the_board_says_nothing_until_a_target_fails`, `test_a_refusal_marks_the_hexes_and_the_requirements_at_once`, `test_both_channels_clear_when_the_carry_ends`) read `realm.board.refused_hexes()` instead of `realm.refusal.marked_hexes()`.
- [ ] **Step 5: Run the suite and lint.** Expected: PASS.
- [ ] **Step 6: Commit.** `git commit -m "refactor: each hex space draws its own refusal mark"`

---

### Task 3: Rename the `BoardPiece` resource to `PieceDefinition`

A pure rename that frees the name `BoardPiece` for the node. Fields are unchanged.

**Files:**
- `git mv realm/board/board_piece.gd realm/board/piece_definition.gd` (+ `.uid`); `class_name PieceDefinition`.
- Modify every reference to the type `BoardPiece`: `furniture.gd`, `shrine.gd`, `altar.gd` (`extends PieceDefinition`), `board_placement.gd` (`var piece: PieceDefinition`), `carried_wing.gd` (`displaced: Array[PieceDefinition]`), `realm.gd` (`signal piece_returned(piece: PieceDefinition)`, `_inventory_piece`, `lift_from_inventory(piece: PieceDefinition)`), tests.
- `git mv test/unit/realm/board/test_board_piece.gd test/unit/realm/board/test_piece_definition.gd`; rename `test_furniture_is_a_board_piece` → `test_furniture_is_a_piece_definition`.

- [ ] **Step 1: Rename** and update references. `grep -rnw BoardPiece realm test common` returns nothing.
- [ ] **Step 2: Import, test, lint.** Expected: PASS, same count.
- [ ] **Step 3: Commit.** `git commit -m "refactor: rename the BoardPiece resource to PieceDefinition"`

---

### Task 4: Common carry primitives

`Carriable`, its rule and verdict, and the requirement base, all in `common/carry/`, headless and
not yet used by the realm. `HexCursor` moves too, since it has no realm dependency once its pick
mask and collider hook are injected.

**Files:**
- Create: `common/carry/carry_requirement.gd`, `common/carry/carry_rule.gd`, `common/carry/carriable.gd`.
- `git mv realm/board/placement_verdict.gd common/carry/carry_verdict.gd` (+ `.uid`); `class_name CarryVerdict`; field `failing_criteria` → `failing_requirements: Array[CarryRequirement]`. Update every user (`placement_rules.gd`, `carry.gd`, `carried*.gd`, `realm.gd`, tests).
- Modify: `realm/board/placement_criterion.gd`: `extends CarryRequirement` (keeps `failing_hexes(context)`; `describe()` now inherited and overridden).
- Modify: `realm/requirement_list.gd`: `show_requirements` / `mark_failing` take `Array[CarryRequirement]`. Callers pass `Array[PlacementCriterion]` through `Array[CarryRequirement].assign(...)` (typed arrays are not covariant).
- `git mv realm/hex_cursor.gd common/carry/hex_cursor.gd` (+ `.uid`, and its test to `test/unit/common/carry/`); update `realm.tscn`.
- Test: `test/unit/common/carry/test_carriable.gd`, `test/unit/common/carry/test_hex_cursor.gd`.

**Interfaces:**
- Produces:
  - `class_name CarryRequirement extends GameData`: `func describe() -> String` (base `""`).
  - `class_name CarryVerdict extends RefCounted`: `allowed: bool`, `failing_hexes: Array[Vector2i]`, `failing_requirements: Array[CarryRequirement]`; `_init(is_allowed: bool, hexes: Array[Vector2i] = [], requirements: Array[CarryRequirement] = [])`.
  - `class_name CarryRule extends RefCounted`: `func judge(hexes: Array[Vector2i], orientation: int, origin: Vector2i) -> CarryVerdict` (base: allowed), `func requirements() -> Array[CarryRequirement]` (base: empty).
  - `class_name Carriable extends Node`:
    - `signal detached`, `signal held(hexes: Array[Vector2i], verdict: CarryVerdict)`, `signal committed(hexes: Array[Vector2i], orientation: int, origin: Vector2i)`, `signal restored`
    - `var offsets: Array[Vector2i]`, `var orientation_count := 1`, `var grab_offset := Vector2i.ZERO` (in the shape's unrotated frame), `var rules: Array[CarryRule] = []`
    - `func configure(shape_offsets: Array[Vector2i], orientations: int, carry_rules: Array[CarryRule]) -> void`
    - `func hexes_at(target: Vector2i, orientation: int) -> Array[Vector2i]`: `target + HexCoordinates.rotate(offset - grab_offset, orientation)` per offset, in offset order
    - `func origin_at(target: Vector2i, orientation: int) -> Vector2i`: where offset `(0, 0)` lands, `target + HexCoordinates.rotate(-grab_offset, orientation)`
    - `func verdict_at(target: Vector2i, orientation: int) -> CarryVerdict`: rules in order, the first refusal is returned; all allow → `CarryVerdict.new(true)`
    - `func describe_requirements() -> Array[CarryRequirement]`: every rule's `requirements()`, concatenated
    - `func lift() -> void` emits `detached`; `func hold(hexes, verdict) -> void` emits `held`; `func commit(target, orientation) -> void` emits `committed(hexes_at(...), orientation, origin_at(...))`; `func restore() -> void` emits `restored`
  - `HexCursor` gains `@export var pick_mask := 1` and `@export var hex_property := &"hex"`; `hex_under_pointer` returns `collider.get(hex_property)` when `hex_property in collider`, else null. `REALM_SPACE_MASK` and the `HexSpace` test go.

The grab-hex pivot is the one formula that pieces (`Footprint.occupied`) and wings (`CarriedWing._anchor_at`) each have today. A wing is the same maths: its offsets are the shape's, and its grab offset is `HexCoordinates.rotate(grabbed - anchor, -steps)`.

- [ ] **Step 1: Write the failing tests** in `test_carriable.gd`:

```gdscript
func _carriable(offsets: Array[Vector2i], rules: Array[CarryRule] = []) -> Carriable:
	var carriable: Carriable = autofree(Carriable.new())  # never added to the tree, on purpose
	carriable.configure(offsets, 6, rules)
	return carriable

func test_the_grabbed_hex_stays_under_the_target_at_every_orientation() -> void:
	var carriable := _carriable([Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0)] as Array[Vector2i])
	carriable.grab_offset = Vector2i(1, 0)
	for orientation in 6:
		assert_has(carriable.hexes_at(Vector2i(4, -2), orientation), Vector2i(4, -2))

func test_the_origin_is_where_offset_zero_lands() -> void:
	var carriable := _carriable([Vector2i(0, 0), Vector2i(1, 0)] as Array[Vector2i])
	carriable.grab_offset = Vector2i(1, 0)
	assert_eq(carriable.origin_at(Vector2i(3, 0), 0), Vector2i(2, 0))
	assert_eq(carriable.hexes_at(Vector2i(3, 0), 0)[0], carriable.origin_at(Vector2i(3, 0), 0))

func test_with_no_rules_every_target_is_allowed() -> void:
	assert_true(_carriable([Vector2i.ZERO] as Array[Vector2i]).verdict_at(Vector2i(50, 50), 0).allowed)

func test_the_first_refusing_rule_decides_the_verdict() -> void:
	# Two stub rules (inner classes extending CarryRule): the first refuses with hex (1, 1),
	# the second refuses with (2, 2). The verdict is the first's.
	...
	assert_eq(verdict.failing_hexes, [Vector2i(1, 1)] as Array[Vector2i])

func test_requirements_are_every_rules_requirements_in_order() -> void: ...

func test_commit_announces_the_hexes_orientation_and_origin() -> void:
	# watch_signals; commit(Vector2i(3, 0), 2); assert_signal_emitted_with_parameters(
	#   carriable, "committed", [carriable.hexes_at(Vector2i(3, 0), 2), 2, carriable.origin_at(Vector2i(3, 0), 2)])

func test_lift_hold_and_restore_only_announce() -> void:
	# each emits its one signal; nothing else observable changes
```

Port the nine `test_hex_cursor` tests; the two pointer-ray tests set `pick_mask` explicitly, and add `test_a_collider_without_the_hex_property_is_no_hex`.

- [ ] **Step 2: Run** `bash scripts/import.sh && bash scripts/test.sh common/carry`. Expected: FAIL, `Carriable` not found.
- [ ] **Step 3: Implement** the four classes, rename `PlacementVerdict`, re-base `PlacementCriterion`, retype `RequirementList`, move `HexCursor`.
- [ ] **Step 4: Run the suite, lint, and the `common/` dependency grep.** Expected: PASS; grep empty.
- [ ] **Step 5: Commit.** `git commit -m "feat: a composable Carriable and carry vocabulary in common/carry"`

---

### Task 5: `PrismStack`, the placeholder prisms a thing draws of itself

Extracted from `FurnitureView._fill/_prism/_prism_shape/_corners/_add`, so a piece and a held wing
can each draw themselves. Not yet used.

**Files:**
- Create: `realm/board/prism_stack.gd`.
- Test: `test/unit/realm/board/test_prism_stack.gd`.

**Interfaces:**
- Produces: `class_name PrismStack extends StaticBody3D`. `top_level = true` (set in `_init`), so it draws in board coordinates whatever its parent. `collision_mask = 0`; `collision_layer` is left to the scene that holds it.
  - `const PRISM_HEIGHT := 0.5`, `const PRISM_INSET := 0.7`
  - `func draw(hexes: Array[Vector2i], zones: Array[InfluenceZone], material: Material, solid: bool) -> void`: replaces whatever it drew; the body sits at the first hex's centre and ground height (`Elevation.height_at`), with one `MeshInstance3D` per hex at its own offset and height, and one `CollisionShape3D` per hex only when `solid`
  - `func clear() -> void`
  - `func prism_count() -> int`

- [ ] **Step 1: Port** from `test_furniture_view.gd`: `test_a_body_rides_the_height_of_the_ground_under_it`, `test_every_face_of_a_placed_piece_is_wound_so_it_is_not_culled`, `test_a_placed_piece_is_not_grouted_at_the_board_hex_radius` (each against `PrismStack.draw(..., solid = true)`). Add `test_a_stack_drawn_not_solid_has_no_collision_shape`, `test_drawing_again_replaces_the_previous_prisms`, and `test_clearing_draws_nothing`.
- [ ] **Step 2: Run** `bash scripts/import.sh && bash scripts/test.sh realm/board/test_prism_stack.gd`. Expected: FAIL.
- [ ] **Step 3: Implement**, moving the mesh code verbatim, including the clockwise winding comment and the #161 link.
- [ ] **Step 4: Run the suite and lint.** Expected: PASS.
- [ ] **Step 5: Commit.** `git commit -m "feat: PrismStack draws a thing's placeholder prisms inside its own node"`

---

### Task 6: Influence component nodes and their specs

**Files:**
- Create in `realm/influence/`: `influence_projection_spec.gd`, `vessel_spec.gd`, `influence_reading_spec.gd`, `influence_projector.gd`, `vessel.gd`, `influence_reader.gd`.
- Create: `realm/board/carriable_spec.gd`. It lives in `board/` because it names `Footprint` and `PlacementCriterion`.
- Test: `test/unit/realm/influence/test_influence_projector.gd`, `test_vessel.gd`; `test/unit/realm/board/test_carriable_spec.gd`.

**Interfaces:**
- Produces:
  - `class_name CarriableSpec extends GameData`: `@export var shape: Footprint.Shape = SINGLE`, `@export var anchor := Vector2i.ZERO`, `@export var criteria: Array[PlacementCriterion] = []`, `@export var orientation_count := 6`.
  - `class_name InfluenceProjectionSpec extends GameData`: `@export var domain: Domain.Kind = FOREST`, `@export var from_vessel := false`, `@export var reach := 1`.
  - `class_name VesselSpec extends GameData`: no members.
  - `class_name InfluenceReadingSpec extends GameData`: no members. Presence is the capability.
  - `class_name Vessel extends Node`: `var offering: Fruit`, `func holds_offering() -> bool`, `func accept_offering(fruit: Fruit) -> void`, `func empty() -> void`.
  - `class_name InfluenceReader extends Node`: no members.
  - `class_name InfluenceProjector extends Node3D`:
    - `func configure(spec: InfluenceProjectionSpec, vessel: Vessel) -> void` (`vessel` is null unless `spec.from_vessel`)
    - `func zone_over(hexes: Array[Vector2i]) -> InfluenceZone`: `InfluenceZone.project(domain, hexes, reach)`, where the domain is the spec's, or the vessel's offering's when `from_vessel`. Null when from a vessel that is empty, **never** an empty zone (#37).
    - `func show_spill(hexes: Array[Vector2i], geometry: RealmGeometry) -> void`: one post per coordinate of `zone_over(hexes)` with no hex in `geometry`, with `SpillDisplay`'s constants, mesh and material moved verbatim. The posts are `top_level` children, with no collision.
    - `func clear_spill() -> void`, `func spilled_hexes() -> Array[Vector2i]`

The spec is read once, in `configure`; the projector keeps its own `_domain`, `_reach` and `_vessel`, and never reads the spec again.

- [ ] **Step 1: Write the failing tests.** Port `test_offering_vessel`'s first three tests to `test_influence_projector.gd` and `test_vessel.gd`. Port `test_domain_projection::test_it_projects_its_domain_at_its_reach`. Port all six `test_spill_display` tests to `show_spill` (`test_a_swell_leaves_less_to_spill` uses `RealmGeometry.swell()`). Add:

```gdscript
func test_a_projector_reads_its_spec_once() -> void:
	var spec := InfluenceProjectionSpec.new()
	spec.domain = Domain.Kind.FLAME
	var projector: InfluenceProjector = autofree(InfluenceProjector.new())
	projector.configure(spec, null)
	spec.domain = Domain.Kind.FOREST
	assert_eq(projector.zone_over([Vector2i.ZERO] as Array[Vector2i]).domain, Domain.Kind.FLAME)
```

- [ ] **Step 2: Run** `bash scripts/import.sh && bash scripts/test.sh realm/influence`. Expected: FAIL.
- [ ] **Step 3: Implement.**
- [ ] **Step 4: Run the suite and lint.** Expected: PASS.
- [ ] **Step 5: Commit.** `git commit -m "feat: influence projector, vessel and reader as component nodes with authored specs"`

---

### Task 7: The `BoardPiece` node

Built and tested, not yet used by the realm. `PieceDefinition` gains the four spec exports **beside**
its old fields; nothing in the game reads the new ones until Task 8, which removes the old ones.

**Files:**
- Create: `realm/board/board_piece.gd`, `realm/board/board_piece.tscn` (root `Node3D` with script; child `Prisms`, a `PrismStack` with `collision_layer = 2`), `realm/board/siting_rule.gd`.
- Modify: `realm/board/piece_definition.gd`: add `@export var carriable: CarriableSpec`, `@export var projection: InfluenceProjectionSpec`, `@export var vessel: VesselSpec`. `reading` already exists (typed `InfluenceReading`); leave it, and let `create` treat its presence as the reader. Task 8 retypes it to `InfluenceReadingSpec`, so `altar.tres` keeps loading in between.
- Modify: `realm/board/placement_rules.gd`: add `static func judge(occupied: Array[Vector2i], criteria: Array[PlacementCriterion], candidate: InfluenceZone, state: RealmState) -> CarryVerdict` (the body of today's `verdict` after the footprint is computed; `_context_for` takes the candidate zone instead of a placement). Keep the old `verdict` and `survey` for now, delegating to it.
- Test: `test/unit/realm/board/test_board_piece.gd`, `test/unit/realm/board/test_siting_rule.gd`.

**Interfaces:**
- Consumes: `Carriable`, `CarryRule`, `CarryVerdict` (Task 4); `PrismStack` (Task 5); `InfluenceProjector`, `Vessel`, `InfluenceReader`, the specs (Task 6).
- Produces:
  - `class_name SitingRule extends CarryRule`: `_init(state: RealmState, criteria: Array[PlacementCriterion], piece: BoardPiece)`; `judge(hexes, _orientation, _origin)` returns `PlacementRules.judge(hexes, criteria, piece.zone_over(hexes), state)`; `requirements()` returns the criteria.
  - `class_name BoardPiece extends Node3D`:
    - `const CARRIABLE := &"Carriable"`, `PROJECTOR := &"InfluenceProjector"`, `VESSEL := &"Vessel"`, `READER := &"InfluenceReader"`: the fixed child names that lookups use
    - `const ALLOWED_TINT := Color(0.4, 1.0, 0.5, 0.5)`, `const REFUSED_TINT := Color(1.0, 0.35, 0.35, 0.5)`
    - `var definition: PieceDefinition`, `var orientation := 0`, `var hexes: Array[Vector2i] = []`
    - `static func create(piece_definition: PieceDefinition, state: RealmState) -> BoardPiece`: keeps `state` for its handlers, instantiates the scene and adds one child per spec present, named as above. The `Vessel` is built before the projector, so a `from_vessel` projector gets it. The `Carriable` is configured with `Footprint.offsets_for(spec.shape)`, `spec.orientation_count`, `[SitingRule.new(state, spec.criteria, piece)]`. Connects the carriable's four signals to the handlers below. Does not add the piece to the tree.
    - `func carriable() -> Carriable`, `func projector() -> InfluenceProjector`, `func vessel() -> Vessel`, `func reader() -> InfluenceReader`: `get_node_or_null(name)`, null when absent
    - `func zone_over(occupied: Array[Vector2i]) -> InfluenceZone`: null without a projector; `func zone() -> InfluenceZone`: `zone_over(hexes)`
    - `func stands_on_the_board() -> bool`: `not hexes.is_empty()` (#127)
    - `func set_pose(new_orientation: int, new_hexes: Array[Vector2i]) -> void`: no write to the state
    - `func grab_offset_at(hex: Vector2i) -> Vector2i`: the shape offset whose hex is `hex`, or the spec's `anchor` when it is not on the board
    - `func redraw(zones: Array[InfluenceZone]) -> void`: draws `Prisms` solid in `BoardMaterial.create()` (one material shared by every piece, built lazily in a static var), with its collision layer restored to 2
    - Carriable handlers:
      - `detached`: `state.remove(self)` if it stands on the board.
      - `held(hexes, verdict)`: draws `Prisms` not solid with layer 0 in the tint for `verdict.allowed`, at heights from `state.zones()` plus `zone_over(hexes)`; then `projector().show_spill(hexes, state.geometry)` when it has a projector.
      - `committed(hexes, orientation, _origin)`: `set_pose`, then `state.place(self)`, then `clear_spill`.
      - `restored`: `state.place(self)` if it stands on the board, then `clear_spill`.

`RealmState.place/remove` are still typed `BoardPlacement` in this task. The handlers that write to
the state are therefore tested in Task 8, and here only the pure answers and the drawing are tested.

- [ ] **Step 1: Write the failing tests** in `test_board_piece.gd`, building definitions in code (helper `_definition(shape, criteria, projection, vessel, reading) -> PieceDefinition`) and `autofree`ing every piece:

```gdscript
func test_a_piece_has_exactly_the_components_its_recipe_names() -> void:
	var bare := _piece(_definition(Footprint.Shape.SINGLE))
	assert_not_null(bare.carriable())
	assert_null(bare.projector()); assert_null(bare.vessel()); assert_null(bare.reader())

func test_two_pieces_from_one_recipe_never_share_a_vessel() -> void:  # Review Focus 1
	var definition := _shrine_definition()
	var first := _piece(definition); var second := _piece(definition)
	first.vessel().accept_offering(_fruit(Domain.Kind.FLAME))
	assert_false(second.vessel().holds_offering())

func test_a_piece_that_projects_nothing_has_a_null_zone_not_an_empty_one() -> void: ...
func test_a_fed_shrine_projects_its_offerings_domain_at_reach_two() -> void: ...
func test_furniture_projects_its_authored_domain_at_its_authored_reach() -> void: ...
func test_a_piece_never_added_to_the_tree_still_answers_where_it_would_stand() -> void:  # Review Focus 5
	var piece := _piece(_bench_definition())
	piece.carriable().grab_offset = Vector2i(1, 0)
	assert_eq(piece.carriable().hexes_at(Vector2i.ZERO, 0).size(), 3)
	assert_false(piece.is_inside_tree())
	assert_not_null(piece.carriable().verdict_at(Vector2i.ZERO, 0))
func test_an_unplaced_piece_grabs_by_its_recipes_anchor() -> void: ...
func test_a_placed_piece_grabs_by_the_offset_of_the_hex_taken_hold_of() -> void: ...
func test_a_drawn_piece_sits_on_the_furniture_layer_and_detects_nothing() -> void:  # ported
func test_a_held_piece_has_no_collision_so_the_cursor_ray_passes_through_it() -> void:  # ported
func test_every_face_of_a_held_piece_is_wound_so_it_is_not_culled() -> void:  # ported
func test_a_held_piece_spills_past_the_rim_and_stops_when_restored() -> void: ...
```

`test_siting_rule.gd`: port `test_placement_rules`' verdict tests to `SitingRule.judge`, including the siting-refusal-first case (an off-board hex returns only the unsited hexes and no requirements).

- [ ] **Step 2: Run** `bash scripts/import.sh && bash scripts/test.sh realm/board/test_board_piece.gd`. Expected: FAIL.
- [ ] **Step 3: Implement** `PlacementRules.judge`, `SitingRule`, the scene, `BoardPiece`.
- [ ] **Step 4: Run the suite and lint.** Expected: PASS.
- [ ] **Step 5: Commit.** `git commit -m "feat: BoardPiece node built from a PieceDefinition recipe with component children"`

---

### Task 8: Cut over to `BoardPiece`, `Carriable` and the common `Carry`

One change: the realm stops using `BoardPlacement`, `Carried*`, `ZoneSource` and its kin,
`FurnitureView` and `SpillDisplay`, and the old fields leave `PieceDefinition`.

**Files:**
- `git mv realm/carry.gd common/carry/carry.gd` (+ `.uid`, and its test to `test/unit/common/carry/test_carry.gd`).
- Create: `realm/board/wing_attach_rule.gd`.
- Modify: `common/carry/carry.gd`, `realm/board/piece_definition.gd`, `realm/board/realm_state.gd`, `realm/board/placement_context.gd`, `realm/board/placement_rules.gd`, `realm/board/wing.gd`, `realm/board/wing.tscn` (add `Carriable` and a `Ghost` `PrismStack` with `collision_layer = 0`), `realm/board/realm_board.gd`, `realm/realm.gd`, `realm/realm.tscn` (remove `FurnitureView` and `SpillDisplay`; add `Pieces` (`Node3D`, `unique_name_in_owner`) beside `RealmBoard`), `realm/board/furniture.gd`, `shrine.gd`, `altar.gd` (doc comments name the specs), every `data/realm/{furniture,shrine,altar}/*.tres`.
- Delete (+ `.uid`, + tests): `realm/carried.gd`, `carried_piece.gd`, `carried_wing.gd`, `furniture_view.gd`, `spill_display.gd`, `realm/board/board_placement.gd`, `realm/influence/zone_source.gd`, `domain_projection.gd`, `offering_vessel.gd`, `influence_reading.gd`.
- Test: `test_carry.gd`, `test/unit/realm/board/test_wing.gd`, `test_realm_state.gd`, `test_placement_rules.gd`, `test_placement_survey.gd`, `test_board_piece.gd`, `test_realm.gd`, every criterion test that builds a `BoardPlacement`.

**Interfaces:**
- Consumes: everything from Tasks 4–7.
- Produces:
  - `Carry`:
    - `signal lifted(carriable: Carriable)`, `signal aimed(hexes: Array[Vector2i], verdict: CarryVerdict)`, `placed(hexes)`, `cancelled`
    - `var carriable: Carriable`, `var orientation`, `var target`
    - `func lift(thing: Carriable, at: Vector2i, own_orientation := -1) -> void`: calls `thing.lift()`. `orientation` is `own_orientation`, or the sticky last-placed one when it is -1.
    - `rotate_once` uses `carriable.orientation_count`
    - `_evaluate` calls `carriable.verdict_at`, then `carriable.hold(hexes, verdict)`, then emits `aimed`
    - `place` calls `carriable.commit(target, orientation)`; `cancel` calls `carriable.restore()`
    - `configure(state)` and every `RealmState` reference go
  - `PieceDefinition`: `piece_name` plus the four spec exports only.
  - `RealmState`:
    - `placements: Array[BoardPiece]`
    - `place(piece: BoardPiece)`, `remove(piece: BoardPiece)`, `occupant_at(hex) -> BoardPiece`
    - `placements_within`/`placements_touching -> Array[BoardPiece]`
    - `vessel_placements() -> Array[BoardPiece]` (pieces with `vessel() != null`)
    - `altar_hexes()` comes from the first piece with `reader() != null`
    - `func place_altar(altar: PieceDefinition) -> BoardPiece`: creates, poses at orientation 0 over `Footprint.occupied(shape, 0, ZERO, anchor)`, places and returns it. The caller parents it.
  - `PlacementContext.occupant_at(hex) -> BoardPiece`.
  - `PlacementRules`:
    - `verdict(...)` is removed; `judge` remains
    - `static func survey(piece: BoardPiece, state: RealmState) -> PlacementSurvey`: sweeps `state.geometry.hexes()` × `piece.carriable().orientation_count` through `piece.carriable().hexes_at`, siting first, then each of `piece.definition.carriable.criteria`. The candidate zone is `piece.zone_over(occupied)`.
  - `class_name WingAttachRule extends CarryRule`: `_init(geometry: RealmGeometry, shape: WingShape)`. `judge(hexes, orientation, origin)` allows when `geometry.can_attach(shape, orientation, origin)`, and otherwise refuses with all `hexes` and no requirements (#62).
  - `Wing`:
    - `signal attached(placed: PlacedWing)`, `var shape: WingShape`, `var displaced: Array[BoardPiece] = []`
    - `static func create_unattached(wing_shape: WingShape) -> Wing`
    - `func carriable() -> Carriable`
    - `func begin_carry(state: RealmState, origin_index: int, grabbed: Vector2i) -> Carriable`: configures the `Carriable` from `shape.offsets`, `shape.distinct_orientations`, `[WingAttachRule.new(state.geometry, shape)]`. Grab offset is `rotate(grabbed - wing.anchor, -wing.steps)` for a lifted wing and `ZERO` for an unattached one.
    - Handlers port `CarriedWing.detach/commit/restore/_set_down/_carried_along` line for line, with `BoardPiece` in place of `BoardPlacement`: a travelling piece is re-posed with `set_pose` and re-placed (the same node), and a straddler goes into `displaced`. A new wing emits `attached(state.geometry.wings.back())` after `geometry.attach`.
    - `held` draws `Ghost` in the allowed or refused tint; `committed` and `restored` clear it.
  - `RealmBoard.adopt_wing(node: Wing, placed: PlacedWing) -> void`: registers an externally built node in `_wing_nodes` (reparenting it under the board if needed) and configures it. `_wing_node_for` then finds it, rather than instancing a second node.
  - `Realm`:
    - `signal piece_returned(piece: PieceDefinition)`
    - `lift_from_inventory(definition: PieceDefinition)` creates a `BoardPiece`, sets `grab_offset` to the recipe's anchor, adds it under `%Pieces`, and lifts its carriable with `own_orientation` -1
    - `lift_under_cursor` lifts `occupant.carriable()` with `grab_offset = occupant.grab_offset_at(hex)` and `own_orientation = occupant.orientation`
    - `attach_wing(shape)` creates an unattached `Wing`, adds it under `board`, connects `attached` to `board.adopt_wing.bind(...)` (node first), and lifts with -1
    - `lift_wing_under_cursor` lifts `board.wing_node(placed).begin_carry(state, index, hex)` with `own_orientation = placed.steps`
    - The candidate zone in `_on_aimed` and `_reading_for_readout` comes from the held owner's projector: `carry.carriable.get_parent().get_node_or_null(BoardPiece.PROJECTOR) as InfluenceProjector`, plus `BoardPiece.VESSEL` for the readout filter. This is a lookup by component name, not a test of the owner's type. No `as CarriedPiece` remains.
    - `_refresh_view` calls `piece.redraw(zones)` for every placement
    - On cancel, a piece or wing built for this carry (`_inventory_piece`, or an unattached wing) is `queue_free`d. On place, displaced pieces emit `piece_returned(piece.definition)` and are freed.
    - Placed pieces that are not yet children of `%Pieces` are reparented there.

`.tres` migration (each becomes `PieceDefinition` subclass + sub-resources):

| File | `carriable` | `projection` | `vessel` | `reading` |
|---|---|---|---|---|
| `furniture/*.tres` | shape, anchor, criteria from the old fields | domain, reach from old `DomainProjection` | — | — |
| `shrine/plain_shrine.tres` | `shape = SINGLE` | `from_vessel = true`, `reach = 2` | `VesselSpec` | — |
| `altar/altar.tres` | `shape = TRIANGLE`, level-footprint criterion | — | — | `InfluenceReadingSpec` |

- [ ] **Step 1: Port the tests first**, every one of `test_carried_piece` (14) and `test_carried_wing` (17), to `test_board_piece.gd` and `test_wing.gd` respectively. They now drive `Carriable.lift/commit/restore` and assert on `RealmState`. Port `test_board_placement`'s tests to `test_board_piece.gd`, and the remaining `test_furniture_view` tests to `test_board_piece.gd`/`test_realm.gd`. Port `test_carry.gd` to `Carriable`s from `BoardPiece.create`. Rewrite `test_realm.gd`'s `realm.view`/`realm.spill` reads as reads of the piece nodes under `%Pieces` and their projectors. **No test is deleted without a counterpart**; list the mapping in the commit body. Add:

```gdscript
# test_realm.gd (Review Focus 2)
func test_cancelling_a_lift_from_inventory_leaves_no_piece_node() -> void:
	realm.lift_from_inventory(STOOL); realm.carry.cancel(); await get_tree().process_frame
	assert_eq(realm.get_node("%Pieces").get_child_count(), 1, "only the Altar")

func test_cancelling_a_wing_swell_leaves_no_wing_node() -> void: ...

# test_wing.gd (Review Focus 3)
func test_a_piece_riding_a_moved_wing_is_the_same_node() -> void: ...
func test_a_straddler_is_announced_with_its_definition_and_freed() -> void:  # in test_realm.gd

# test_board_piece.gd (Review Focus 1)
func test_moving_a_fed_shrine_is_the_same_node_and_keeps_its_offering() -> void: ...
# test_placement_survey.gd (Review Focus 5)
func test_a_survey_never_moves_or_reparents_the_piece() -> void: ...
```

- [ ] **Step 2: Run** `bash scripts/test.sh`. Expected: FAIL across the ported files (the old API is still in place).
- [ ] **Step 3: Implement** `Carry` in `common/`, `WingAttachRule`, `Wing`, `RealmBoard.adopt_wing`, `RealmState`/`PlacementContext`/`PlacementRules`, then `realm.gd`/`realm.tscn`.
- [ ] **Step 4: Migrate the `.tres` files** per the table and drop the old `PieceDefinition` fields. Then `bash scripts/import.sh` and check that each loads: `test_furniture.gd`, `test_shrine.gd`, `test_altar.gd` assert the spec values above.
- [ ] **Step 5: Delete** the listed files. Each of these greps must return nothing: `grep -rn "BoardPlacement\|ZoneSource\|OfferingVessel\|DomainProjection\|InfluenceReading\b\|Carried\|FurnitureView\|SpillDisplay\|RefusalDisplay\|PlacementVerdict" realm common test/unit data`, and `grep -rn " as CarriedPiece\| is BoardPiece\| is Wing" realm`.
- [ ] **Step 6: Run the suite, lint, and the `common/` dependency grep.** Expected: PASS; count = baseline + added − deleted-with-counterpart.
- [ ] **Step 7: Smoke-test by hand.** Open `realm/realm.tscn` in the editor and run it with F6. Check each in turn: lift and place the stool (`4`), feed nothing; lift a shrine (`6`) and place it; aim the bench over the rim and see the spill; aim at a refused target and see the hex marks and red ghost; buy and place a wing (`7` then `1`), and lift it (`2`) with a piece on it. Ask the maintainer to confirm Review Focus 4's visual difference.
- [ ] **Step 8: Commit.** `git commit -m "refactor: carry Carriable components and draw each piece from its own node"`

---

### Task 9: Decision records and conventions

**Files:**
- Create: `documentation/adr/0019-each-visible-thing-draws-itself.md`, `documentation/adr/0020-pieces-are-composed-from-component-nodes.md` (same format as `0018`).
- Modify: `documentation/adr/0018-the-board-never-asks-what-is-standing-on-it.md` (an "Amended by 0020" note: "read the slot" → "ask whether the node has the component"), `CLAUDE.md`.

- [ ] **Step 1: ADR 0019.** Every visible thing is a scene that draws itself. A parent may instance child scenes and set their state, but never builds meshes for them. Terrain inherits this: biome ground is drawn by the hex, and a feature is its own scene. Cite the deletion of `FurnitureView`, `RefusalDisplay` and `SpillDisplay`.
- [ ] **Step 2: ADR 0020.**
  - Behaviours are child component nodes, and a `.tres` is the recipe: `PieceDefinition` → `BoardPiece.create`.
  - A spec configures its node once.
  - Components signal; owners write.
  - It records the `common/carry/` exception to `adr/0013` (used by one system today, moved ahead of the parade's and terrain's need) and the three approaches from the design doc.
- [ ] **Step 3: `CLAUDE.md`.**
  - *Conventions*: the `.tres` bullet gains "an authored resource is a recipe; a node that stands in the scene is built from it (`adr/0020`)".
  - The `adr/0018` bullet's example becomes `piece.vessel()`/`piece.projector()`.
  - Add "nothing draws outside its own node (`adr/0019`)".
  - *Architecture*: the realm-board paragraph names `realm/board/` and `realm/influence/`.
- [ ] **Step 4: Lint the docs by eye** and run `bash scripts/test.sh` once more.
- [ ] **Step 5: Commit.** `git commit -m "docs: record self-drawing scenes and component composition"`

---

## After the branch merges

Update map #181's Notes so the paths it names (`realm/meld_region.gd`, `realm/hex_space.gd`, …)
point at `realm/influence/` and `realm/board/`. This is outside this plan's code; do it with the PR.
