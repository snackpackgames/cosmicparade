# 3D Physics Layers

Names are assigned in `project.godot` under `[layer_names]`. Bits are numbered in blocks
of eight aligned to the `area:` labels, so each block is one inspector row. Unassigned
bits show as `Layer N` in the inspector, which is the intended signal that they are
unclaimed.

| # | Name | `area:` | Set on | Masks (starting point) |
|---|---|---|---|---|
| 1 | `realm_space` | realm | Each hex space of the realm board | — (passive target) |
| 2 | `furniture` | realm | Furniture volumes (`adr/0001`) | `realm_space`, `furniture`, `fixture` |
| 3 | `fixture` | realm | Shrines and the Altar | `realm_space`, `fixture` |
| 4 | `ship` | realm | The moored ship, so a pointer can pick it | — (passive target) |
| 9 | `biome_ground` | terrain | An interior hex's own `HexSpace` body, beside `realm_space` (`adr/0021`) | — (passive target) |
| 10 | `terrain_feature` | terrain | Each feature scene's `StaticBody3D` (authored shape) (`adr/0021`) | — (passive target) |
| 17 | `spirit` | spirits | Roaming spirits | `biome_ground`, `terrain_feature` |
| 25 | `parade_space` | parade | Each space of a parade ground | — (passive target) |
| 26 | `tile` | tiles | Tiles placed on a parade ground (`adr/0002`) | `parade_space` |

Pick the layer/mask combination that matches a new body's role. If none fits, claim the
next bit **inside that role's block** and add a row here in the same change.

The `furniture` and `fixture` masks are there to be **picked**, not to police placement:
footprints never overlapping is one rule over grid data — `RealmState`'s occupancy index
across furniture, shrines and the Altar alike — and never a physics query.

**Domain influence gets no layer, deliberately.** Influence zones are sets of hex
coordinates per domain — grid data, not `Area3D` volumes — because `adr/0008` needs
overlap interior and boundary as set and adjacency operations. Do not fill the gap with
an ad-hoc bit; the "many simultaneous overlaps" constraint applies to the grid data
structure, not to physics. Pointer and camera picking also get no bit: build the query's
`collision_mask` per context (realm: `realm_space | furniture | fixture | spirit`, and `ship` for the moored ship;
parade ground: `parade_space | tile`).

Godot gives 3D physics its own 32 layers, independent of the 2D set. `Area3D`,
`StaticBody3D`, `CharacterBody3D` and `RigidBody3D` all read `collision_layer`
(what I am) and `collision_mask` (what I detect) from that 3D set — a layer
number means nothing on its own until it is named in `project.godot`.
