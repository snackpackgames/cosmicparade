// A lid: the top face of a hex, and the one the weather gets at. Sandy loam with rock
// outcroppings pushing up through it, the stone they shed gathered around them and moss on
// their crests, from `assets/realm/ground.ptex`.
//
// The riser below it is the same rock cut open and keeps the cobble
// (`realm/board/riser_surface.gdshader`). `HexSpace` carries the two as separate nodes, so when a
// biome grows on a hex it replaces what this shader dresses and leaves the walls alone.
// https://github.com/snackpackgames/cosmicparade/issues/165
//
// **There is no emission web up here, and that is the point.** A lid used to wear the
// cobble, web and all, and the hex boundary was unreadable on it: the boundary is the web
// burning harder, but the web's gaps are already at the brightness ceiling -- the brightest
// gap in `cobble_emission.png` is linear blue about 0.91 -- so the boundary clipped to the
// same pixels as the stones beside it and disappeared. Taking the web off leaves the hex
// read to the boundary alone.
//
// **And the boundary deliberately does not bloom.** `seam_color` at `LID_SEAM_FLOOR` lands
// near 0.3 linear, well under the `glow_hdr_threshold` of 0.85 that `test_realm_lighting.gd`
// pins as a decision rather than a tweak. So the hex line is flat additive tint while the
// risers' web still burns, which is the right division: bloom belongs where the power is
// actually exposed, and that is a cut face. A crisp, unbloomed line reads as a seam in the
// rock.
shader_type spatial;

#include "res://common/surface_sampler.gdshaderinc"
#include "res://common/surface_maps.gdshaderinc"
#include "res://realm/board/hex_seam.gdshaderinc"
#include "res://realm/board/influence_glaze.gdshaderinc"

// Distance from a hex's centre to the middle of an edge, set from CIRCUMRADIUS and never
// here. The band is measured against it.
uniform float hex_inradius;
// How far the boundary's light is put out where it crosses an outcropping. Without this the
// seam is a solid, even bar tracing each hex -- neon piping, which is exactly what #165 set
// out to avoid and is easier to hit now that the boundary is the only light on this face.
// With it the light comes up between the chunks and the hex line is broken and organic.
uniform float seam_rock_occlusion;

// `VERTEX` is in model space in `vertex()` but view space in `fragment()`, and model space
// is what this needs: each hex is its own mesh centred on its own hex, so a vertex's
// model-space xz is already its offset from the hex centre.
varying vec3 local_vertex;
// The same point in world space, which is what the ground is sampled against so the pattern
// runs across the whole board rather than restarting on each hex -- which also means two
// neighbours at the same height read as one surface, and the boundary is all that separates
// them. https://github.com/snackpackgames/cosmicparade/issues/163
varying vec3 world_vertex;


void vertex() {
	local_vertex = VERTEX;
	world_vertex = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}


void fragment() {
	// `point.y` is the hex's *z* axis, because `point` is the xz of a 3D position. It reads
	// like a mistake and is not one: it is the dot product against the edge axis at 90
	// degrees, written out.
	vec2 point = local_vertex.xz;
	// A flat-top hexagon is the intersection of three slabs, so how far a point reaches
	// toward the boundary is the largest of three dot products -- against the edge axes at
	// 30, 90 and 150 degrees. Opposite edges collapse into the same axis under `abs`. The
	// 0.866025404 here is cos(30), fixed by the hexagon being flat-top; it is not the
	// inradius, which happens to carry the same digits for an unrelated reason.
	float reach = max(
			abs(dot(point, vec2(0.866025404, 0.5))),
			max(abs(point.y), abs(dot(point, vec2(0.866025404, -0.5)))));
	// `step`, not `smoothstep`: a soft band would blur against the nearest-filtered tesserae.
	float on = step(0.001, influence_strength);
	// Seams layer: a hex at its ceiling reads as a heavier line.
	float width = grout_width * (layer_on(4) ? 1.0 + at_ceiling : 1.0);
	float seam = step(hex_inradius - width, reach);

	// World xz, so the ground runs across the board, with the texture's two axes lying along
	// world +X and +Z. Its tile spans four world units where a riser's spans two, which is
	// what stops the outcroppings stamping once per hex; the mesh cannot carry that, since
	// every hex shares one baked mesh, so `uv_scale` carries it instead.
	vec2 uv = world_vertex.xz * uv_scale;
	// The binormal is the negation of the direction the surface runs as V grows, which is
	// the convention Godot's own tangent generator follows and the one the baked map was
	// written for -- `test_surface_basis.gd` measures that rather than asserting it. Taking
	// the binormal along +V instead mirrors the relief across the whole board, and mirrored
	// ground is still plausible ground, so no render would have caught it.
	vec3 tangent = vec3(1.0, 0.0, 0.0);
	vec3 binormal = vec3(0.0, 0.0, -1.0);

	// `b` is the rock mask: 1 on an outcropping or a piece of scree, 0 on the loam. It is
	// read for one thing only, which is breaking the seam below.
	vec3 orm = texture(orm_texture, uv).rgb;
	// The lid multiplies its occlusion into albedo, which is what makes the contact shadow
	// at a chunk's base read as the loam banking up against it. The riser deliberately does
	// not and ignores its AO channel: the two faces differ here on purpose.
	vec3 albedo = texture(albedo_texture, uv).rgb * orm.r;
	vec3 line = seam_color;
	float line_energy = seam_floor;
	vec3 glow = vec3(0.0);
	if (layer_on(1)) {
		// Glaze layer: the effect lives on the tesserae, tinted by its colour with a moving
		// glaze that never touches the seam.
		float grey = dot(albedo, vec3(0.3, 0.59, 0.11));
		albedo = mix(albedo, influence_color * grey * 2.2, on * 0.55 * influence_strength);
		glow += influence_color * glaze_swirl(world_vertex.xz) * influence_strength * 0.32 * on
				* (1.0 - seam);
		glow += vec3(1.0, 0.85, 0.55) * sparkle(world_vertex.xz) * at_ceiling * 0.8 * (1.0 - seam);
	}
	if (layer_on(4)) {
		// Seams layer: the effect lives in the seam, and the tesserae stay bare stone.
		line = mix(seam_color, influence_color, on);
		line = mix(line, vec3(1.0, 0.9, 0.6), at_ceiling);
		line_energy = mix(seam_floor, 0.6 + 0.25 * influence_strength, on);
	}
	ALBEDO = mix(albedo, albedo * seam_darkening, seam);
	EMISSION = glow + line * seam * line_energy * (1.0 - seam_rock_occlusion * orm.b);
	// Roughness is baked, ordered moss above loam above rock, which is how the cobble
	// already works.
	ROUGHNESS = orm.g;

	// Normal mapping without mesh tangents: the basis is the face's own -- a lid is flat, so
	// it is the same basis everywhere -- and the result is taken to view space, which is
	// where `NORMAL` lives in `fragment()`.
	vec3 map = texture(normal_texture, uv).rgb * 2.0 - 1.0;
	map.xy *= relief;
	vec3 shaped = normalize(tangent * map.x + binormal * map.y + vec3(0.0, 1.0, 0.0) * map.z);
	NORMAL = normalize((VIEW_MATRIX * vec4(shaped, 0.0)).xyz);
}
