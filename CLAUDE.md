# CLAUDE.md

Cosmic Parade is a **3D** game in **Godot 4.7.2-stable** with **GDScript**: mosaic deckbuilding, pet management, a cozy realm decorator and crafting. The cozy half (decorate, grow, cook, befriend spirits) produces the tiles that the competitive half plays as a deck in pageants against other gods. The pixel-mosaic art sits on real 3D geometry (`documentation/adr/0001`).

**`README.md` is the authoritative design document**: scenes, pageant rules, systems, settled decisions and open questions. Read it before design work. `documentation/adr/` records why each decision went the way it did.

## Running and Testing

- **Tests**: `bash scripts/test.sh` (all), `bash scripts/test.sh <dir>`, or `bash scripts/test.sh <path/to/test_file.gd>`. Paths are relative to `test/unit/`, which the script prepends. Each run is saved to `logs/test_run.log`; grep it rather than re-running.
- **Lint**: `bash scripts/lint.sh` runs gdlint, the uid check and the skills-mirror check, the same gate as the pre-push hook and CI's `lint` job. CI's GUT job runs only after lint passes.
- **After adding a `class_name` script**, run `bash scripts/import.sh` before testing, or GUT won't know the type. `test.sh` prints this when a run hits unknown-type errors.
- GUT ([docs](https://github.com/bitwes/Gut)) 9.7.1 is vendored in `addons/gut/`. Tests extend `GutTest` and mirror the source tree (`tiles/tile_slot.gd` → `test/unit/tiles/test_tile_slot.gd`). GUT silently drops a test file that fails to parse; `test/hooks/pre_run_hook.gd` reports it as a failure of `test_all_test_scripts_load`, so look for the file's `Parse Error` earlier in the log.
- **Setup**: copy `.env.example` to `.env` and set `GODOT` to a Godot 4.7+ executable. If it's missing, ask the user for the path. In a sandbox with no user, `bash scripts/ensure-godot.sh` downloads the pinned version and writes `.env`. `bash scripts/install-hooks.sh` installs the pre-push lint hook. Claude Code's SessionStart hook does both.

## Gotchas

- **Lambda captures** copy local variables at capture time. To mutate state from a signal callback in a test, capture an Array or Dictionary.
- **Autoload signal buses** can't type-hint `class_name` types that may not be loaded yet; leave those signal parameters untyped.
- **`add_child` before `global_position`**: on a node outside the tree, `global_position` sets the local `position`, and the parent transform is then applied on top.
- **Commit `.uid` and `.import` sidecars** with new scripts and assets. A missing `.import` makes everyone re-import with defaults, which silently changes how an asset looks.
- **A `.tscn`/`.tres` carries its uid in its header**, and only the editor writes it when it saves that file. After hand-writing one, run `bash scripts/assign-uids.sh` and commit the result; `scripts/check-uids.sh` (in lint) fails on any file without one. Don't use *Project → Tools → Upgrade Project Files*: it re-saves every file, rewrites vendored scenes and baked meshes, and freezes shader defaults into materials.

## Architecture

The layout follows the `area:` labels (`realm`, `parade`, `tiles`, `spirits`, `terrain`, `scoring`, `save`, `ui`, `audio`, `multiplayer`). A system directory is named after its label, and the same name runs across `test/unit/<name>/`, `data/<name>/` and `assets/<name>/`. Structural directories are a closed list: `addons/`, `assets/`, `common/`, `data/`, `documentation/`, `notes/`, `scripts/` (Bash, not GDScript) and `test/`. Adding one is a documented decision (`adr/0013`). Directories exist only when they hold committed files; no `.gitkeep`.

Dependency directions are decisions, not accidents:
- Board code lives in `realm/board/`, influence in `realm/influence/`; the carry verb is shared in `common/carry/` (`adr/0020`).
- `tiles/` reads realm types; realm reads tiles only from the scene layer.
- `terrain/` reads realm types; realm never reads terrain (`adr/0021`). Terrain generation is two systems: biome fill across overlap interiors, and feature spawning on boundaries (`adr/0008`).
- `spirits/` reads realm and tile types; realm reads spirits only from the scene layer (`adr/0028`).
- `parade/` reads tile and realm types; realm never reads `parade/`.
- `scoring/` reads parade, tile and realm types; realm reads `scoring/` only from the scene layer.
- The realm board is a `Core` node plus one `Wing` per placed wing; `HexSpace.hex` stays the board coordinate and lookups never see the tree (`adr/0015`).

**Autoloads**: none ships. One must outlive a scene change *and* serve more than one system, and arrives with its first real signal or field. Cross-system events go on a single project-wide `SignalBus`; events inside a system stay node-to-node.

**3D physics layers** are named in `project.godot` and allocated in blocks of eight per `area:` label, so a new body claims the next free bit inside its role's block and adds a row to [`documentation/physics_layers.md`](documentation/physics_layers.md). Domain influence and pointer picking deliberately get no layer: influence zones are hex-coordinate sets, not `Area3D`s.

Art sources live beside their bakes under `assets/` (indexed by `assets/realm/README.md`), re-baked with `scripts/bake-materials.sh` and `scripts/bake-meshes.sh`. `test/prototypes/` holds throwaway, self-contained Godot projects kept as evidence behind decisions; they're linted but never shipped. `.claude/`, `.agents/` and `addons/` are excluded from lint and format because they hold vendored example scripts.

Plans for features in progress are in `documentation/plans/`, including plans from `superpowers:writing-plans` (whose default, `docs/superpowers/plans/`, isn't used here). Check there before resuming a feature. `notes/` holds dated working material: search it when you need a feature's history, but don't read through it before starting, and `README.md` and `documentation/` win when they disagree with a note.

## Conventions

- Every script declares a `class_name`, except autoload scripts, whose `class_name` would collide with the singleton name.
- Authored data is `.tres` extending `GameData` (`common/game_data.gd`). The Resource script stays with its system; instances live at `data/<system>/<type>/<instance>.tres`. An authored resource is a recipe, and the node in the scene is built from it (`adr/0020`).
- Test the type of the object whose behaviour varies; never reach through to a collaborator's type. Asking whether a node has a component (`piece.vessel()`) is the capability question (`adr/0018`).
- Nothing draws outside its own node: a parent may instance child scenes and set their state, never build their meshes (`adr/0019`).
- Use full `snake_case` words for names (`roll_range`, `definition`, not `rr`, `def`); loop counters and established terms are fine.
- Split work into logical commits and use bullet points in commit bodies (`CONTRIBUTING.md`).

## Claude Code

- `.claude/settings.json` enables `superpowers` (the AFK handoff writes plans with `superpowers:writing-plans`) and `snackpackgames-claude-plugins`. Cloud sessions don't add a repository's marketplace; if the Godot skills are missing, run `/plugin marketplace add snackpackgames/snackpackgames-claude-plugins` and `/plugin install snackpackgames-claude-plugins@snackpackgames`.
- Plugin skills are invoked by prefixed name (`snackpackgames-claude-plugins:godot-shaders-basics`). They were written for 2D projects: skip the 2D-only ones (`godot-2d-*`, `godot-characterbody-2d`, `godot-tilemap-mastery`), and take only structure from `godot-testing-patterns`, which targets GdUnit4, not GUT. For 3D physics, movement, animation, lighting and materials, use the vendored `godot-master` skill (Godot 4.7+, with 3D references), then the Godot docs.
- Hooks in `.claude/hooks/` enforce rules so they don't depend on this file:
  - **Stop** runs gdlint on the `.gd` files this branch changed, the uid check when a scene or resource changed, and the skills-mirror check. Failures come back before you finish.
  - **PreToolUse** blocks worktrees inside the repo. Use a sibling (`git worktree add ../cosmicparade-<suffix> -b <branch>`), or for a single task a branch in the main checkout.
  - **SessionStart** installs the pre-push hook and, in cloud sessions, gdtoolkit and the pinned Godot.
- Deny rules block force-pushes, pushes to `main`, merging PRs and edits to `.agents/skills/`, the vendored `wayfinder` skill and `addons/gut/`.
- `.claude/skills/` is the source for skills; `bash scripts/sync-skills.sh` regenerates the `.agents/skills/` mirror (minus the Claude-only skills it lists). Vendored skills are pinned in `skills-lock.json`. `.claude/rules/` holds instructions that load only for matching files.
- Branch names follow `CONTRIBUTING.md → Branches`: a topic prefix (`feature/`, `fix/`, `docs/`, `research/`), the issue number when there is one, and a short kebab-case slug, even when a session assigns a `claude/<codename>` branch.

## Agent skills

### Issue tracker

GitHub Issues (`snackpackgames/cosmicparade`) via the `gh` CLI. External PRs are not a triage surface. See `documentation/agents/issue-tracker.md`.

### Triage labels

The canonical names as-is (`needs-triage`, `needs-info`, `ready-for-agent`, `ready-for-human`, `wontfix`). Only `wontfix` exists so far; see `documentation/agents/triage-labels.md` and `CONTRIBUTING.md → Repo setup`.

### AFK implementation pipeline

Loose idea → `/wayfinder-chart` (map with a declared destination type) → `/wayfinder <map>` (one decision per session) → `/wayfinder-handoff <map>` (plan merged to `main`, then labelled issues) → a scheduled cloud routine implements them. See `documentation/agents/afk-pipeline.md`. The routine's prompt in `documentation/agents/scheduled-routine-prompt.md` is authoritative; the running routine is configured outside the repo.

`wayfinder` is vendored from `mattpocock/skills`; don't edit `.claude/skills/wayfinder/`. `wayfinder-chart`, `wayfinder-handoff` and `groom-backlog` are project-owned and live only in `.claude/skills/`.

### Domain docs

Single-context: `CONTEXT.md` at the repo root (created lazily by `/domain-modeling`), ADRs in `documentation/adr/`. See `documentation/agents/domain.md`.

### Asking design questions (`/grilling`, wayfinder tickets, `/to-tickets` quizzes)

Ask each decision with the `AskUserQuestion` tool, one question per call, so the user gets a button picker. Put the recommended option first with "(Recommended)" at the end of its label, and give each option a one-line description of its trade-off. Keep the facts you looked up in the message text before the call. Fall back to a plain-text question only when the answer can't be 2–4 options, and say so.

## Contributing

`CONTRIBUTING.md` has branching, PR and commit conventions. When opening a PR, apply the full metadata it lists (labels, assignee, milestone, project + Status) without being asked.
