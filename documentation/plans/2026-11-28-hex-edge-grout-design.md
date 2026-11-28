# Grout the hex edges (short design)

## Intent

Every hex on the realm board should read as a distinct cell. Today nothing marks a hex
edge at all: `HexSpace._add_vertex` derives UVs from **world** position, deliberately, so
the tessera pattern runs straight through the seam between neighbours. The only thing that
ever reads as a boundary is a height step, and issue #159 was about how poorly even that
reads. The fix is grout — a dark band inside each hex's own rim, which is what real laid
mosaic has between tesserae (`adr/0001`).

## Goals

- Each hex's six edges visible on its top face, at any depth (`adr/0014`), flat or raised.
- Crisp under nearest filtering — a hard edge, not a soft gradient.
- Width tunable from one place, so the look can be dialled in without a code change.
- The hex size stays sourced from `HexCoordinates.CIRCUMRADIUS`, which its own doc calls
  the single source of truth.

## Revision, same day

Two changes after seeing it render. `grout_width` halved, 0.08 to 0.04. And the risers are
in scope after all — see "The risers" below, which replaces their entry under Non-goals.

## The risers

A side face needs a different question asked of it. `reach` is degenerate there: every
fragment of a riser sits exactly on the hex boundary, so it equals `hex_inradius` across the
whole wall. What bounds a wall is its two vertical corner edges and its lip.

**Corners.** On the boundary, how far a point reaches from the centre runs from the inradius
halfway along an edge up to the circumradius at a corner, and it falls by about half the
distance walked away from that corner. So a threshold half a width in from the circumradius
gives a band one width wide along the edge, matching the lid's. That needs `hex_circumradius`
as a second uniform, set from `CIRCUMRADIUS` like the first.

**The lip.** The shader cannot know how tall this hex stands: one material serves every space
on the board, so the top height cannot be a uniform. `HexSpace._add_vertex` carries each
vertex's drop below its own top face in **UV2** instead, and the lip is where that drop is
under one grout width. This is the one geometry change the design otherwise avoids, and it is
additive — a channel, not a reordering, so it cannot recur #150 or #161.

**Not the bottom.** A riser runs down to `BASE_Y = -2.0`, far below anything visible; where a
wall meets the ground in front of it, the lower hex's own lid band already draws the line.

**A riser's band is wider than a lid's**, `RISER_GROUT_WIDTH = 0.09` against `0.04`. Not a
taste call: from the realm's camera a lid is seen nearly face-on and its seam projects at
close to full width, while a riser is seen edge-on and its band compresses along with the
wall. Measured across the board's rim skirt at the scene's own camera, the dividing bands run
1-4 px at the lid's width and 3-10 px at the riser's. At the lid's width the skirt reads as
one continuous ribbon, which is the thing this is for.

## Non-goals
- Furniture prisms. `FurnitureView` happens to borrow `BoardMaterial.create()`, but a
  multi-hex piece is one object; whether its internal hex seams should show is a separate
  look decision, not this one.
- Marking *meaningful* boundaries — height steps, the board rim, fused-biome or
  influence-zone edges (the sense `adr/0008` uses). This is every hex, uniformly.

## Anti-goals

- Grout wide enough to compete with the tessera field. At `UV_SCALE = 0.5` over an 8x8
  texture one tessera is 0.25 world units; grout much past a third of that stops reading
  as grout and starts reading as a border.
- Any new geometry in `HexSpace._build_mesh`. That function has already shipped two
  inverted-winding bugs (#150, #161).

## Constraints

- `common/surface.gdshader` is deliberately the one shader for every textured mesh, so the
  `filter_nearest_mipmap` hint cannot drift per material. Hex maths does not belong in it.
- The board is a hex per `StaticBody3D`, each positioned at `HexCoordinates.center_of`, so
  model-space `VERTEX.xz` already *is* hex-local position. No new vertex channel is needed.
- Flat-top hexes: a hexagon is the intersection of three slabs, so the distance test is
  three dot products against edge axes at 30, 90 and 150 degrees.

## Approaches

**A — grout in the fragment shader (chosen).** Compute each fragment's reach toward the hex
boundary and darken `ALBEDO` past a threshold. Fragment-only: no geometry change, no new
vertex data, no extra draw calls, one uniform to tune. Grout width is in world units, so it
thins with distance the way real grout does.

**B — inset the top face geometrically.** Shrink each top ring and skirt it down to full
width, so a real gap shows and catches the shadows #160 turned on. Physically the most
honest, and rejected anyway: it adds triangles to the function that produced #150 and #161,
and a sub-pixel gap will crawl under the project's 3D scaling mode.

**C — `PRIMITIVE_LINES` rings at each rim.** Cheapest to write, no shader. Rejected: Godot 4
ignores line width on most backends, so it reads as a wireframe overlay rather than grout,
it z-fights the top face, and it aliases at 1px.

Dropped without costing out: an inverted-hull outline, which gives a silhouette around the
whole board rather than per-hex edges; and a screen-space depth/normal sobel — what most
"cel shading" tutorials mean — which draws nothing between two flat neighbours at the same
height, the exact case this is for.

## The how, as decided

Split the sampler declaration out of `common/surface.gdshader` into
`common/surface_sampler.gdshaderinc` and `#include` it from both the shared shader and a new
`realm/hex_surface.gdshader`, so the filter hint keeps one source of truth. (Verified:
`#include` loads under 4.7.2 and a uniform declared in the include appears as a real shader
parameter.)

`realm/hex_surface.gdshader`, in shape:

```glsl
shader_type spatial;

#include "res://common/surface_sampler.gdshaderinc"

uniform float hex_inradius = 0.8660254;
uniform float grout_width : hint_range(0.0, 0.3) = 0.08;
uniform vec3 grout_color : source_color = vec3(0.14, 0.12, 0.2);

varying vec3 local_vertex;
varying vec3 local_normal;

void vertex() {
	local_vertex = VERTEX;   // model space in vertex(), unlike in fragment()
	local_normal = NORMAL;
}

void fragment() {
	vec2 point = local_vertex.xz;
	float reach = max(
			abs(dot(point, vec2(0.8660254, 0.5))),
			max(abs(point.y), abs(dot(point, vec2(0.8660254, -0.5)))));
	float band = step(hex_inradius - grout_width, reach);
	float top = step(0.5, local_normal.y);
	ALBEDO = mix(texture(albedo_texture, UV).rgb, grout_color, band * top);
}
```

The `top` factor is load-bearing, not an optimisation. On a riser every fragment sits
*exactly* on the hex boundary, so `reach == hex_inradius` and the band would swallow the
whole side face — and at that equality floating point would speckle it. Gating on the
model-space normal's `y` confines the grout to the top fan, whose vertices all carry
`Vector3.UP`.

`BoardMaterial` gains a second entry point returning this shader with `hex_inradius` set
from `HexCoordinates.CIRCUMRADIUS * sqrt(3) / 2`, leaving `create()` as it is for
`FurnitureView`. `RealmBoard` and `HexSpace._ready`'s standalone-edit preview take the new
one.

## My calls, not theirs

- `grout_width` defaults to 0.04 (revised down from 0.08), so the seam between two
  neighbours is 0.08 against a 0.25-unit tessera.
- `grout_color` defaults to a dark violet-grey, lit rather than unshaded, so grout darkens
  with the ground it sits in instead of punching through the shadows from #160.
- `hex_inradius` is a uniform rather than a shader constant, so `CIRCUMRADIUS` stays the one
  place hex size is set.
- The seam between two neighbours is **twice** `grout_width`, since each hex contributes its
  own band, and the board's outer rim is therefore half as wide as an interior seam. Tune
  the default for the interior seam and accept the thinner rim; distinguishing rim from
  interior in the fragment shader would need per-hex data this does not otherwise carry.
- The second `BoardMaterial` entry point's name is the builder's to pick.

## Left to the builder

- Whether `grout_color` reads better as a `mix` or as a multiply against the sampled
  albedo. The sketch mixes.
- Test shape. `test/unit/realm/test_board_material.gd` already asserts shader parameters, so
  the wiring and the `hex_inradius`-follows-`CIRCUMRADIUS` invariant are unit-testable; the
  look is not. Verify the look with a before/after render attached to the PR, the way #160
  and #162 did.
