shader_type canvas_item;
render_mode blend_premul_alpha;

// The orbiting Star summon (Miniature Star), drawn on its sprite's quad:
//   - a boiling surface, darker and redder at the rim, white-hot in the middle
//   - a corona of flickering flame tongues
//   - solar flares: every ~2.6 s an arc of flame loops off the rim and falls
//     back (two at a time, half a cycle apart, at random spots)
//   - a wide soft bloom that lights the ground around it
//   - a flash when it hits something (star.gd)
//   - a slow breathing pulse (was an AnimationPlayer on every star)
//   - colour by temperature, as real stars: each More Fusion makes the star
//     hotter, orange -> yellow -> white -> blue-white -> purple-blue at the
//     last pick (star_orbital.gd)
// Premultiplied alpha: everything outside the disc adds light, like a glow.
//
// The texture only gives the quad its size; the quad is grown by QUAD_GROW so
// the bloom fits. Light is kept upright on screen (the star and its orbit both
// spin), so flares don't whirl round with it.
//
// Per-star values come in through the sprite's modulate (star.gd):
//   r = the star's own phase (so stars don't flare in step), g = 1 - heat,
//   b = 1 - flash.
//
// Cost notes: everything that depends only on time (flicker, noise drift,
// flare picks) is worked out per vertex (4 per star) and passed flat, not per
// pixel. The hash has no sin(). Noise is only evaluated where it shows: the
// surface inside the disc, the corona in a ring around it; the bloom (most of
// the quad) is one exp2.

const float QUAD_GROW = 3.4;
const float EDGE = 3.4;          // quad edge, in disc radii (disc radius = 1)
const float CORONA_END = 2.4;    // corona and flares are worked out inside this

// Palettes at three temperatures; the star's heat (0..1) blends between them,
// once per vertex. Cool: an orange dwarf. Warm: a white-yellow sun. Hot:
// purple-blue (the full More Fusion).
const vec3 CORE_0 = vec3(1.0, 0.93, 0.55);
const vec3 SURF_0 = vec3(1.0, 0.72, 0.2);
const vec3 LIMB_0 = vec3(0.92, 0.27, 0.04);
const vec3 CORONA_0 = vec3(1.0, 0.5, 0.12);
const vec3 FLARE_0 = vec3(1.0, 0.82, 0.4);
const vec3 BLOOM_0 = vec3(1.0, 0.42, 0.08);

const vec3 CORE_1 = vec3(1.0, 1.0, 0.94);
const vec3 SURF_1 = vec3(1.0, 0.96, 0.8);
const vec3 LIMB_1 = vec3(1.0, 0.7, 0.3);
const vec3 CORONA_1 = vec3(1.0, 0.86, 0.55);
const vec3 FLARE_1 = vec3(1.0, 0.96, 0.8);
const vec3 BLOOM_1 = vec3(1.0, 0.78, 0.45);

const vec3 CORE_2 = vec3(0.93, 0.93, 1.0);
const vec3 SURF_2 = vec3(0.56, 0.6, 1.0);
const vec3 LIMB_2 = vec3(0.36, 0.18, 0.95);
const vec3 CORONA_2 = vec3(0.55, 0.48, 1.0);
const vec3 FLARE_2 = vec3(0.82, 0.78, 1.0);
const vec3 BLOOM_2 = vec3(0.42, 0.32, 1.0);

varying vec2 p;                        // disc space, screen-upright
varying flat vec4 corona_shift;        // noise drift
varying flat vec4 surface_shift;
varying flat vec4 flare_a;             // direction xy, life 0..1, 1 / half width
varying flat vec4 flare_b;
varying flat vec3 misc;                // flicker, flash, alpha
varying flat vec3 core_color;          // this star's palette, for its heat
varying flat vec3 surface_color;
varying flat vec3 limb_color;
varying flat vec3 corona_color;
varying flat vec3 flare_color;
varying flat vec3 bloom_color;
varying flat vec2 grain_mul;           // surface brightness from grain: base, depth

float hash(vec2 q) {                   // sin-free hash (Dave Hoskins)
	vec3 h = fract(q.xyx * 0.1031);
	h += dot(h, h.yzx + 33.33);
	return fract((h.x + h.y) * h.z);
}

float noise(vec2 q) {
	vec2 i = floor(q);
	vec2 f = q - i;
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
		mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

float hash1(float x) { return fract(sin(x * 91.3458) * 47453.5453); }

// One flare's settings for now: which way it points, how far through its life.
vec4 pick_flare(float t, float seed) {
	float c = t * 0.385 + seed;
	float id = floor(c);
	float ang = hash1(id + seed * 17.0) * TAU;
	float half_width = 0.45 + 0.25 * hash1(id + 5.3 + seed);
	return vec4(cos(ang), sin(ang), c - id, 1.0 / half_width);
}

// A flare's light at a point outside the disc: a loop rising off the rim.
// dir = unit direction from the centre, h = height above the rim.
float flare_light(vec2 dir, float h, vec4 f) {
	if (dot(dir, f.xy) < 0.72) {       // well away from it (cheap reject; cos of the widest half width)
		return 0.0;
	}
	float x = (dir.x * f.y - dir.y * f.x) * f.w;   // -1..1 across the loop
	float x2 = x * x;
	if (x2 >= 1.0) {
		return 0.0;
	}
	float life = f.z;
	float arch = sqrt(1.0 - x2);                    // 0 at the feet, 1 at the top
	float grow = 0.18 + 0.42 * life;                // the loop climbs as it lives
	float d = h - grow * arch;
	// Thick and bright where it leaves the surface, thinning towards the top.
	float th = (0.05 + 0.04 * life) * (1.4 - 0.7 * arch);
	float fade = 4.0 * life * (1.0 - life);        // 0 -> 1 -> 0, no sin()
	float glow_under = 0.25 * clamp(1.0 - h / (grow * arch + 0.01), 0.0, 1.0);   // faint fill under the arch
	return (exp2(-d * d / (th * th)) * (1.0 - 0.45 * arch) + glow_under) * fade;
}

void vertex() {
	float phase = COLOR.r;
	VERTEX *= QUAD_GROW;
	// Undo the star's own spin and its orbit's, so the light stays upright.
	vec2 ax = MODEL_MATRIX[0].xy;
	vec2 cs = ax * inversesqrt(max(dot(ax, ax), 1e-8));
	vec2 q = (UV - 0.5) * (2.0 * QUAD_GROW * 1.04);  // the art's circle stops a little short of the edge
	p = vec2(cs.x * q.x - cs.y * q.y, cs.y * q.x + cs.x * q.y);

	float t = TIME + phase * 37.0;
	// Breathing: the disc shrinks to 86% and back once a second, as the old
	// animation did (0.645 -> 0.556 -> 0.645 scale), by stretching disc space.
	float b = fract(t);
	b = b * (1.0 - b) * 4.0;                       // 0 -> 1 -> 0
	p *= 1.0 / (1.0 - 0.138 * b * b * (3.0 - 2.0 * b));
	misc = vec3(1.0 + 0.05 * sin(t * 17.0) + 0.04 * sin(t * 7.3), 1.0 - COLOR.b, COLOR.a);
	corona_shift = vec4(t * 0.9, -t * 0.6, -t * 1.7, t * 1.3);
	surface_shift = vec4(t * 0.5, t * 0.3, -t * 1.1, t * 0.8);
	// Palette for this star's heat: cool -> warm over the first half, warm ->
	// hot over the second. Branch-free: k blends within whichever half.
	float heat = 1.0 - COLOR.g;
	float w = step(0.5, heat);
	float k = heat * 2.0 - w;
	core_color = mix(mix(CORE_0, CORE_1, k), mix(CORE_1, CORE_2, k), w);
	surface_color = mix(mix(SURF_0, SURF_1, k), mix(SURF_1, SURF_2, k), w);
	limb_color = mix(mix(LIMB_0, LIMB_1, k), mix(LIMB_1, LIMB_2, k), w);
	corona_color = mix(mix(CORONA_0, CORONA_1, k), mix(CORONA_1, CORONA_2, k), w);
	flare_color = mix(mix(FLARE_0, FLARE_1, k), mix(FLARE_1, FLARE_2, k), w);
	bloom_color = mix(mix(BLOOM_0, BLOOM_1, k), mix(BLOOM_1, BLOOM_2, k), w);
	// Hotter stars boil more evenly and brighter: shallower dark granules, so a
	// white or blue star doesn't go grey.
	grain_mul = mix(vec2(0.72, 0.55), vec2(0.9, 0.22), heat);
	// Halfway from white to blue the plain mix goes grey; lift it there.
	float lift = 1.0 + 0.3 * w * (1.0 - abs(2.0 * k - 1.0));
	surface_color *= lift;
	limb_color *= lift;

	flare_a = pick_flare(t, phase);
	flare_b = pick_flare(t, phase + 0.5);
}

void fragment() {
	float r2 = dot(p, p);
	vec3 rgb = vec3(0.0);
	float a = 0.0;
	if (r2 < EDGE * EDGE) {
		float r = sqrt(r2);
		float flick = misc.x;
		float flash = misc.y;
		float out_r = max(r - 1.0, 0.0);
		float inside = clamp((1.0 - r) * 16.0, 0.0, 1.0);

		// Bloom: wide and soft, fading out before the quad's edge.
		float bloom = exp2(-out_r * 1.7) * 0.4 * (1.0 + 1.5 * flash) * flick
			* clamp((EDGE - r) * 1.2, 0.0, 1.0);
		rgb = bloom_color * bloom;
		a = bloom * 0.25;

		if (r > 0.94 && r < CORONA_END) {
			vec2 dir = p * (1.0 / r);
			float tongues = 0.6 * noise(dir * 2.6 + corona_shift.xy)
				+ 0.4 * noise(dir * 6.0 + corona_shift.zw);
			float reach = (0.18 + 0.55 * tongues * tongues) * (1.0 + 0.6 * flash);
			float flame = exp2(-out_r * 1.442695 / reach);
			float corona = (0.85 * flame + 0.3 * exp2(-out_r * 3.2)) * flick
				* clamp((CORONA_END - r) * 2.5, 0.0, 1.0);
			vec3 c_rgb = mix(corona_color, surface_color, flame * flame) * corona;
			float fl = flare_light(dir, out_r, flare_a) + flare_light(dir, out_r, flare_b);
			c_rgb += flare_color * (1.2 * fl);
			float o = 1.0 - inside;
			rgb += c_rgb * o;
			a += (0.45 * corona + 0.5 * fl) * o;
		}

		if (r < 1.0) {
			// Surface: sphere-mapped so the pattern bulges; boiling granules.
			float z = sqrt(1.0 - r2);
			vec2 s = p * (1.0 / (z + 0.6));
			float grain = 0.6 * noise(s * 3.5 + surface_shift.xy)
				+ 0.4 * noise(s * 8.0 + surface_shift.zw);
			vec3 disc = mix(limb_color, surface_color, smoothstep(0.05, 0.9, z));
			disc *= grain_mul.x + grain_mul.y * grain;
			float z2 = z * z;
			disc = mix(disc, core_color, z2 * z2 * 0.6);
			disc *= flick * (1.0 + 0.35 * flash);
			rgb = mix(rgb, disc, inside);   // opaque disc over the glow
			a = mix(a, 1.0, inside);
		}
	}
	COLOR = vec4(rgb, a) * misc.z;
}
