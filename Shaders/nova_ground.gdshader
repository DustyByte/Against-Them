shader_type canvas_item;
render_mode blend_premul_alpha, unshaded;

// Nova Charge, ground layer (nova_charge.gd): drawn on the ground, under the
// grass, Echo and enemies (z -2; the ground sprite is -3, grass -1). Premultiplied alpha: colour
// adds light, alpha darkens the ground; no screen read.
//   - fuse: the charge throws a flickering pool of red light on the ground
//     that swells as it arms (the cheap stand-in for real lighting)
//   - blast: the pool flares, then the ground burns in behind the shockwave
//     as the flames thin, from the centre outward
//   - aftermath: cracks glowing orange-red cool to dark fissures, the char
//     fades away
// Noise comes from baked textures (crack_a, crack_b, soft), so each pixel is
// three texture reads and some arithmetic. The cracks are the edges of
// Voronoi cells (crack_a big shards, crack_b smaller ones between), jagged by a
// fine warp, so the ground breaks into angular plates with zigzag fissures;
// plus a few zigzag fissures radiating from the centre where it blew. All are
// drawn at a fixed width in screen pixels (crisp, anti-aliased).

uniform sampler2D crack_a : repeat_enable, filter_linear;
uniform sampler2D crack_b : repeat_enable, filter_linear;
uniform sampler2D soft : repeat_enable, filter_linear;
uniform float arm = 0.0;
uniform float blast = 0.0;
uniform float scorch = 0.0;
uniform float edge = 1.1;            // quad half-size, in blast radii
uniform float seed = 0.0;

const vec3 HOT = vec3(1.0, 0.95, 0.86);
const vec3 YELLOW = vec3(1.0, 0.72, 0.32);
const vec3 ORANGE = vec3(1.0, 0.4, 0.12);
const vec3 CRIMSON = vec3(0.92, 0.09, 0.1);
const vec3 DEEP = vec3(0.38, 0.02, 0.05);
const vec3 LIGHT_COL = vec3(1.0, 0.3, 0.16);

float hash1(float x) { return fract(sin(x * 91.3458 + seed) * 47453.5453); }

vec3 fire(float t) {
	t = clamp(t, 0.0, 1.0);
	vec3 c = mix(DEEP, CRIMSON, smoothstep(0.0, 0.3, t));
	c = mix(c, ORANGE, smoothstep(0.25, 0.55, t));
	c = mix(c, YELLOW, smoothstep(0.5, 0.8, t));
	return mix(c, HOT, smoothstep(0.88, 1.0, t));
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.0 * edge;      // 1.0 = the blast radius
	float r = length(p);
	// This blast's own patch of the noise: turned and shifted by its seed.
	float ca = cos(seed), sa = sin(seed);
	// Kept inside the shard textures (they don't tile): |rotated p| <= 1, so
	// the patch spans 0.36 either side of a centre within 0.4..0.6.
	vec2 tp = vec2(ca * p.x - sa * p.y, sa * p.x + ca * p.y) * 0.36 + vec2(0.4 + 0.2 * fract(seed * 0.37), 0.4 + 0.2 * fract(seed * 0.71));
	float n = texture(soft, tp * 0.8).r;
	float pr = max(fwidth(r), 1e-6);         // blast units per screen pixel

	vec3 emit = vec3(0.0);
	float dark = 0.0;
	float t = TIME;

	// The pool of light: flickers and swells through the fuse, flares at the
	// detonation, then dies with the flames.
	float flick = 0.85 + 0.15 * sin(t * 31.0 + seed) * sin(t * 17.3);
	float pool = (0.12 + 0.9 * arm * arm) * flick * step(blast, 0.0);
	pool += 1.3 * pow(1.0 - blast, 2.0) * step(0.0001, blast) * step(scorch, 0.0);
	float poolShape = exp2(-r * r * 2.0) * smoothstep(edge, edge - 0.25, r);
	emit += LIGHT_COL * pool * poolShape * (0.5 + 0.25 * n);

	// Scorch: burning in during the blast, cooling after. This branch is on
	// uniforms only (the same for every pixel), so the crack textures are
	// read only once burning starts and their screen derivatives stay sound.
	if (scorch > 0.0 || blast > 0.2) {
	float f = texture(crack_a, tp).r;
	float f2 = texture(crack_b, (tp - 0.5) * 1.3 + 0.5).r;
	float g = max(length(vec2(dFdx(f), dFdy(f))), 1e-5);
	float g2 = max(length(vec2(dFdx(f2), dFdy(f2))), 1e-5);
	float amount = 0.0;
	float heat = 1.0;
	if (scorch > 0.0) {
		amount = smoothstep(1.0, 0.7, scorch);
		heat = pow(1.0 - scorch, 1.3);
	} else {
		float front = 1.0 - pow(1.0 - blast, 12.0);   // as nova_charge.gdshader
		amount = smoothstep(front + 0.3 * blast, front - 0.3 + 0.3 * blast, r) * smoothstep(0.2, 0.75, blast);
	}
	if (amount > 0.0 && r < 1.0) {
		// Char: all the way to the centre, heaviest in a ring mid-way out (the
		// centre a little lighter, so Echo standing there still reads).
		float charR = 0.5 + 0.35 * exp2(-pow((r - 0.5) * 2.2, 2.0));
		float mask = clamp(charR * (0.6 + n * 0.8), 0.0, 1.0) * smoothstep(1.0, 0.75, r) * amount;
		dark += mask * 0.42;
		// Distance to each shard edge in screen pixels (the cell-edge value is
		// 0 on the edge and rises steadily away from it).
		// (Baked edges sit at or just above 0; a sliver of slack for the warp.)
		float px = max(f - 0.012, 0.0) / g;
		float px2 = max(f2 - 0.012, 0.0) / g2;
		// Zigzag fissures from the centre: 7 lanes, each a line out from the
		// middle bent into a zigzag (triangle wave), reaching different lengths.
		float ang = atan(p.y, p.x);
		float lane = floor((ang / TAU + 0.5) * 7.0);
		float laneA = (lane + 0.5) / 7.0 * TAU - PI + (hash1(lane) - 0.5) * 0.5;
		float zig = (abs(fract(r * 7.0 + hash1(lane + 3.0)) * 2.0 - 1.0) - 0.5) * 0.07;
		float perp = sin(ang - laneA) * r - zig * smoothstep(0.0, 0.15, r);
		float reach = 0.45 + 0.4 * hash1(lane + 9.0);
		float radial = (1.0 - smoothstep(0.5, 1.8, abs(perp) / pr)) * smoothstep(reach, reach - 0.25, r)
			* step(0.0, cos(ang - laneA));
		float core = max(1.0 - smoothstep(0.4, 1.3, px), radial);   // ~1.5 px, crisp
		float halo = max(exp2(-px * px / 25.0), exp2(-pow(abs(perp) / pr, 2.0) / 30.0) * smoothstep(reach, reach - 0.25, r) * step(0.0, cos(ang - laneA)));
		float core2 = (1.0 - smoothstep(0.3, 1.0, px2)) * 0.55;
		// Near the centre the char holds even where the noise is light.
		mask = max(mask, smoothstep(0.35, 0.0, r) * 0.8 * amount);
		float glow = (core * 1.4 + halo * 0.5 + core2) * mask;
		emit += fire(0.15 + 0.45 * heat) * glow * heat * 1.1;   // orange-red when hot
		emit += LIGHT_COL * halo * mask * heat * 0.08;
		dark += (core + core2) * mask * 0.4 * (1.0 - heat);   // cooled: black fissures
	}
	}

	COLOR = vec4(emit, clamp(dark, 0.0, 0.85));
}
