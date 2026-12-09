# The Mooring's ship: a space whale in a nautilus shell — design

**Status:** approved · **Issue:** #288 · **Date:** 2026-12-09 · **Area:** realm

## Intent

The ship at the Shipyard Mooring is a brown placeholder box. It is the ship the player sails out
to parades (README: *Parade*, *Shipyard Mooring*), and later customises at the shipyard. The
maintainer wants it to carry the game's mood: **an old, wise space whale's head coming out of a
porcelain nautilus shell**, alien, like something dredged up from the deep ocean and set adrift
among the stars.

## Goals

- **The shell:** a nautilus, porcelain, old and finely crafted. It has a pale glaze, fine crackle
  and thin inlaid lines, and it is the "made" part of the ship.
- **The whale:** an ancient, deep-sea head coming out of the shell's opening. It has dark mottled
  skin, a few faint bioluminescent spots, and small, calm, heavy-lidded eyes that read as wise.
- **The sails:** the whale's two pectoral fins are solar sails. At the berth they are folded
  against the body. They open out when the ship departs the realm, and fold again when it returns.
- **The wake:** the ship bobs gently on a galactic wake, shown as faint glowing ripple rings
  spreading under the hull and a soft luminous ribbon trailing behind it.
- **First pass, simple shapes.** It reads clearly at the realm camera's distance, with no fine
  modelling.
- **Its own scene.** `ship.tscn` is instanced by the `Mooring` at its berth in place of the box,
  with shell, head and sails as separate child nodes.
- **Everything the ship does today keeps working:** it stands at the berth facing along the pier,
  follows Move and Swell, and fades out and back in with the posts when the pier is carried.

## Non-goals

- **Customisation.** Parts are separate nodes so it can come later, but there's no swapping, no
  UI and no data for variants now.
- **A real departure.** The Parade action stays disabled. The ship gets a `depart()` /
  `return_to_berth()` pair and a debug key, and nothing in play calls them yet.
- **Sailing away.** Unfurling happens in place. Leaving the realm is the Parade transition, later.
- **Sound, particles beyond the wake shader, and LOD.**

## Anti-goals

- **Geometry made in code.** The ship's shapes are art in a `.blend` a person opens and edits
  (`assets/realm/README.md`: "each source is opened and edited by a person, and a script turns it
  into what ships"). GDScript never builds the ship's meshes.
- **A Blender dependency in CI or for contributors.** The exported `ship.glb` and its `.import`
  are committed. Blender is a maintainer tool, as Material Maker is.
- **A ship that draws outside its own node.** The Mooring instances and poses the ship and tells
  it to fade. The ship draws its own wake and runs its own bob and sails (`adr/0019`).

## Approaches considered

| | Approach | Trade-off |
|---|---|---|
| A | A committed Blender Python script is the source; a bake runs Blender headless to export | Diffable, precise, but the look is changed by editing code |
| **B (chosen)** | A committed `ship.blend` is the source; a bake exports it to `ship.glb` | The maintainer reshapes it in Blender by hand, matching how the project treats art. The `.blend` is binary, so changes to it don't show in a diff |
| C | A Godot CSG scene baked to meshes, like the hex prism | No Blender, but a nautilus spiral is awkward in CSG, and it ignores the tool the maintainer set up |

The maintainer picked **B**.

## Design

### 1. The source and the bake

- **`assets/realm/ship/source/ship.blend`** is the source of truth. `source/` holds a `.gdignore`:
  Godot 4 imports `.blend` files itself by default, which would fail in CI (no Blender) and, on the
  maintainer's machine, build a second ship scene beside the glb. The `.gitignore` comment that
  says "Godot 4 imports it directly" is corrected to say this. The agent builds the first pass from
  simple shapes with a one-off Blender script; after that the file is edited by hand. The
  generator script is not committed.
- **Objects**, named exactly, with rotation and scale applied but **not** location, so each
  part keeps its origin (the sails pivot on theirs):
  - `Shell`: the nautilus. A logarithmic spiral of shrinking chambers, made with a screw or curve
    sweep of a circle with a growing radius, plus a flared opening facing −Y in Blender, which glTF export turns
    into +Z in Godot, the ship's forward. Roughly 1.1 across and 0.5 thick.
  - `Head`: the whale's head coming out of the opening. A stretched UV sphere with a blunt brow
    and a flattened lower jaw, about 0.7 long beyond the opening.
  - `EyeLeft`, `EyeRight`: small flattened spheres with a heavy lid ridge, on the head's sides.
  - `SailLeft`, `SailRight`: the fins as solar sails. Each is a thin fan of 4–5 ribbed panels
    modelled **open**, with its origin at the root where the fin joins the head, so Godot can
    fold it by rotating and scaling around that point.
- **Scale:** Blender units are world units. The whole ship fits within one hex at the berth (about
  1.7 long and 1.2 wide folded), with its waterline at the object origin's z = 0.
- **Export:** `scripts/bake-ship.sh` runs `"$BLENDER" --background assets/realm/ship/ship.blend
  --python-expr …` to export glTF binary `assets/realm/ship/ship.glb` (+Y up, each part's origin kept),
  no materials, and no animations, then runs `scripts/import.sh`. It writes
  `assets/realm/ship/source/ship.blend.sha256`.
- **Config:** `BLENDER` is a new optional entry in `.env.example`, pointing at the maintainer's
  install (here `/home/beebul/Desktop/blender-5.2.2-linux-x64/blender`). The bake verifies it
  and explains how to set it.
- `assets/realm/README.md`'s source table gets a row for it.

### 2. The ship scene (`realm/board/ship.tscn` + `ship.gd`)

- `class_name Ship extends Node3D`. It instances `ship.glb`'s meshes as its own children:
  - `Shell`
  - `Head` (with the eyes as children)
  - `SailLeft`, `SailRight`
  - `Wake`, a flat mesh at the waterline
  - an `AnimationPlayer`
- **Materials** are Godot shaders, assigned in the scene and not exported. Each quantizes to
  tesserae, as the board's surfaces do, using object-space coordinates so the meshes need no
  authored UVs:
  - `porcelain.gdshader` (shell): off-white to warm-ivory glaze, a fine crackle network darker in
    the cracks, thin teal-and-gold inlay lines following the spiral (from object-space angle and
    radius), and glossy roughness.
  - `whale_skin.gdshader` (head): deep navy to slate, mottled, paler underneath, with a scatter of
    small cyan bioluminescent spots in `EMISSION` that pulse slowly.
  - `solar_sail.gdshader` (sails): a thin, iridescent, semi-translucent membrane with darker ribs.
    Its glow is set by an `unfurl` uniform from 0 to 1.
  - Eyes: a dark, glossy plain material with a faint rim.
- **Bob:** `_process` moves a `Body` pivot, the parent of shell, head and sails but not the wake.
  It rises and falls with `BOB_HEIGHT` 0.04 over `BOB_PERIOD` 3.2 s, with a slight pitch and roll
  of about 2° each on other periods, so the motion never visibly loops. The ship's own transform
  is left alone, because the Mooring poses it.
- **Wake:** `wake.gdshader` on a flat quad about 2.4 by 3.2 at the waterline, centred a little
  behind the ship. It is unshaded and additive, with no shadow and no collision. It draws soft
  ripple rings expanding from under the hull and a luminous ribbon trailing along −Z (astern),
  fading with distance, in the realm's cyan-violet. It is animated by `TIME`.
- **Sails:**
  - The `AnimationPlayer` holds one animation, `unfurl`, of `UNFURL_SECONDS` (1.6). It takes each
    sail from folded (rotated back along the body and scaled down to about 0.25) to open, and
    raises `unfurl` from 0 to 1.
  - `depart()` plays it forward, `return_to_berth()` plays it backward, and `is_unfurled() -> bool`
    reports the state.
  - The ship starts folded.
- **Fade:** `set_shown(amount: float)` sets `transparency = 1 - amount` and
  `visible = amount > 0` on every `GeometryInstance3D` in the scene, the wake included. The
  Mooring's `_set_shown` calls it in place of touching the box.

### 3. The Mooring

- `mooring.tscn`'s `Ship` box becomes an instance of `ship.tscn`. Same node name, same berth
  position and rotation logic in `configure`, so the ship's +Z faces along the pier's stem.
- `SHIP_HEIGHT` becomes the waterline height above the board, from 0.2 to about 0.05, settled by
  a render.
- `func ship() -> Ship` returns `$Ship`.

### 4. Debug

- A new debug action, `debug_toggle_sails`, bound to a free key. It is pinned in
  `test_project_settings.gd` like the other debug keys. In a debug build it calls `depart()` or
  `return_to_berth()` on the Mooring's ship.

### 5. Tests (GUT)

- `test_ship_assets.gd`:
  - `ship.glb` loads, with meshes named `Shell`, `Head`, `EyeLeft`, `EyeRight`, `SailLeft` and
    `SailRight`;
  - the folded ship's combined bounds fit within 1.8 × 1.3 in xz;
  - the head's bounds sit forward (+Z) of the shell's centre;
  - each sail's origin is within 0.15 of the head's bounds;
  - the `ship.blend` hash matches `ship.blend.sha256`.
- `test_ship.gd`:
  - the scene has its named parts, a `Body` pivot and a `Wake`;
  - bobbing moves `Body` within `BOB_HEIGHT` and never moves the ship's own transform;
  - `depart()` brings both sails to the open pose and `is_unfurled()` is true after
    `UNFURL_SECONDS`; `return_to_berth()` brings them back;
  - `set_shown(0.0)` hides every mesh, the wake included; `set_shown(1.0)` shows all of them with
    no transparency;
  - the wake has no collision and casts no shadow.
- `test_mooring.gd` and `test_realm_mooring.gd`:
  - the Mooring's `Ship` is a `Ship` at the berth, facing along the stem;
  - the existing fade tests read through `ship()` and still pass;
  - the existing berth test still passes.
- `test_project_settings.gd`: the new debug action is pinned.

## Calls made in this design (the maintainer can overrule)

- **Wake:** ripple rings underneath plus a glowing ribbon astern, drawn by a shader. Confirmed by
  the maintainer.
- **Whale's look:** dark navy-slate skin, cyan bioluminescent spots, and calm heavy-lidded eyes for
  "old and wise".
- **Shell's look:** ivory glaze, fine crackle, and teal-and-gold inlay for "porcelain, old, finely
  crafted".
- **Sails:** modelled open and folded by rotating and scaling in Godot, not with Blender shape keys
  or bones, which keeps the export simple and the animation testable.
- **Materials:** all are Godot shaders, not Blender materials, so the tessera look matches the
  board and nothing depends on the glTF material import.
- **Size:** about 1.7 × 1.2, within one hex at the berth, the same footprint as today's box.
- **Size, revised by the maintainer after the first pass:** the Mooring moors the ship at twice the
  model's authored size (`Mooring.SHIP_SCALE = 2.0`), hull, sails and wake together. The `.blend` keeps
  its own size.
- **Berth and waterline, revised with the size:** the berth moves one hex off the pier's elbow to
  `(2, 1)`, touching only the pier's far end. The waterline drops below the deck's underside
  (`SHIP_HEIGHT = -0.25`), so the deck and the rock hide the wake where it reaches under them.
- **Branch:** a new issue for the ship, and a `feature/288-mooring-ship` branch stacked on
  PR #286, which owns the Mooring's fade and posts. It is retargeted to `main` once #286 merges.
- **Blender import:** the `.blend` lives in a `.gdignore`d `source/` folder, rather than turning
  off Godot's Blender importer for the whole project.

## Left to the builder

- Exact proportions, segment counts, colour stops, crackle scale, spot density, and the wake's
  speeds, within the look above. Each is settled by rendering.
- The debug key.
- The fold pose's exact angles.
