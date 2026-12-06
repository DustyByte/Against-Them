shader_type canvas_item;
render_mode blend_premul_alpha, unshaded;

// Nova Charge, blast layer (nova_charge.gd): over everything (z 20).
// Premultiplied alpha: colour adds light, alpha darkens (smoke). No screen
// read, so it costs a phone little; the ground under it (the light pool,
// the scorch) is nova_ground.gdshader, under Echo and the enemies.
//
// Fuse (arm 0 -> 1):
//   - a soft red glow over the area (with the ground layer's pool, the
//     "light" the charge throws), swelling and flickering
//   - streaks of energy sucked in from all around: it implodes first
//   - a crimson-white core swelling, its corona boiling, six spikes turning
//   - a faint, ragged red rim marking the blast's reach
// Detonation (blast 0 -> 1):
//   - a red-gold flash over the area
//   - the shockwave: white-hot front, crimson band behind, ragged with fire
//   - a fireball of churning flame (yellow -> orange -> crimson)
//   - rays, sparks flung outward, a magenta after-ring trailing the first
//   - smoke rolling in as the fire dies (thin, so Echo stays visible)
// Aftermath (scorch 0 -> 0.45): the smoke clearing; then this layer is hidden.
//
// Noise is one baked texture (soft) sampled a few times; each phase skips the
// others' work, and pixels outside the rim stop at once.

uniform sampler2D soft : repeat_enable, filter_linear;
uniform float arm = 0.0;
uniform float blast = 0.0;
uniform float scorch = 0.0;
uniform float edge = 1.15;           // quad half-size, in blast radii
uniform float seed = 0.0;

const vec3 HOT = vec3(1.0, 0.95, 0.86);
const vec3 YELLOW = vec3(1.0, 0.72, 0.32);
const vec3 ORANGE = vec3(1.0, 0.4, 0.12);
const vec3 CRIMSON = vec3(0.92, 0.09, 0.1);
const vec3 DEEP = vec3(0.38, 0.02, 0.05);
const vec3 MAGENTA = vec3(0.9, 0.16, 0.5);
const vec3 LIGHT_COL = vec3(1.0, 0.3, 0.16);

float hash1(float x) { return fract(sin(x * 91.3458 + seed) * 47453.5453); }

vec3 fire(float t) {
	t = clamp(t, 0.0, 1.0);
	vec3 c = mix(DEEP, CRIMSON, smoothstep(0.0, 0.3, t));
	c = mix(c, ORANGE, smoothstep(0.25, 0.55, t));
	c = mix(c, YELLOW, smoothstep(0.5, 0.8, t));
	return mix(c, HOT, smoothstep(0.88, 1.0, t));
}

// The soft noise at a point in blast space (its own patch per blast).
float soft_at(vec2 q) {
	return texture(soft, q * 0.3 + vec2(fract(seed * 0.37), fract(seed * 0.71))).r;
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.0 * edge;      // 1.0 = the blast radius
	float r = length(p);
	vec3 emit = vec3(0.0);
	float dark = 0.0;
	float t = TIME;
	float fadeEdge = smoothstep(edge, edge - 0.1, r);

	if (r < edge) {
		vec2 dir = p / max(r, 0.0001);
		float ang = atan(p.y, p.x);

		if (blast <= 0.0 && scorch <= 0.0) {
			// --------------------------------------------------------- fuse
			float a = arm;
			float flick = 0.85 + 0.15 * sin(t * 31.0 + seed) * sin(t * 17.3);
			emit += LIGHT_COL * exp2(-r * r * 2.2) * (0.05 + 0.3 * a * a) * flick;
			// Rim: faint, ragged.
			if (abs(r - 1.0) < 0.1) {
				float rimN = soft_at(dir * 2.5 + vec2(t * 0.6, 0.0));
				float rimD = r - (1.0 + (rimN - 0.5) * 0.06);
				emit += CRIMSON * exp2(-rimD * rimD * 900.0) * (0.25 + 0.4 * rimN) * smoothstep(0.0, 0.3, a);
			}
			// Energy sucked inward along 48 lanes.
			float lanes = 48.0;
			float lane = floor((ang / TAU + 0.5) * lanes);
			float laneA = (lane + 0.5) / lanes * TAU - PI;
			float across = abs(sin(ang - laneA)) * r * 260.0;
			float head = 1.0 - fract(hash1(lane + 7.0) + t * (1.6 + hash1(lane) * 1.6));
			float along = r - head;
			float streak = smoothstep(0.0, 0.015, along) * smoothstep(0.22, 0.0, along)
				* exp2(-across * across * 0.5) * (1.0 - along / 0.22);
			emit += mix(ORANGE, HOT, 1.0 - head) * streak * a * 1.4 * step(0.08, r);
			// Core.
			float coreR = mix(0.03, 0.085, a) * (1.0 + 0.15 * sin(t * 40.0 * (0.5 + a)));
			float core = smoothstep(coreR, coreR * 0.4, r);
			float corona = 0.0;
			if (r < coreR + 0.35) {
				corona = soft_at(dir * 1.5 + vec2(r * 6.0 - t * 5.0, 0.0)) * exp2(-max(r - coreR, 0.0) * 18.0);
			}
			float spikes = pow(abs(cos(3.0 * (ang + t * 1.5))), 40.0) * exp2(-r * mix(14.0, 5.0, a)) * a;
			emit += HOT * core * 2.5 + fire(0.5 + 0.5 * corona) * corona * (0.8 + 1.6 * a) + mix(CRIMSON, HOT, 0.4) * spikes * 1.6;
		} else if (scorch <= 0.0) {
			// --------------------------------------------------- detonation
			float b = blast;
			float inv = 1.0 - b;
			float front = 1.0 - pow(inv, 12.0);   // reaches the rim fast (damage rides it)
			float ragged = 0.0;
			if (abs(r - front) < 0.25) {   // only the ring's edge is ragged
				ragged = (soft_at(dir * 2.2 + vec2(b * 2.0, 0.0)) - 0.5) * 0.09;
			}
			float rd = r - (front + ragged);
			// The ring: white-hot front, crimson band behind it.
			float frontLine = exp2(-rd * rd * 2500.0);
			float band = exp2(-pow(max(-rd, 0.0) * 9.0, 2.0)) * step(rd, 0.0);
			emit += mix(HOT, YELLOW, 0.4) * frontLine * 2.6 * inv;
			emit += mix(ORANGE, CRIMSON, b) * band * 1.6 * inv;
			// A faint glow just outside the ring (in place of the old heat
			// distortion).
			emit += CRIMSON * exp2(-max(rd, 0.0) * 30.0) * step(0.0, rd) * 0.25 * inv;
			// After-ring, magenta, lagging.
			float rd2 = r - front * 0.72;
			emit += MAGENTA * exp2(-rd2 * rd2 * 700.0) * 0.9 * inv * smoothstep(0.05, 0.2, b);
			float inside = smoothstep(front + 0.02, front - 0.15, r);
			if (inside > 0.0) {
				// Fireball: two samples of the soft noise flowing outward.
				vec2 flow = p * 1.1 - dir * b * 1.3;
				float n = soft_at(flow + vec2(0.0, t * 0.3));
				float n2 = soft_at(flow * 1.9 + vec2(4.1, 1.7) - vec2(t * 0.6, 0.0));
				float temp = (n * 1.2 - r * 0.6 + 0.05) * pow(inv, 0.9) + n2 * 0.25 * inv;
				emit += fire(temp) * inside * smoothstep(0.15, 0.55, temp) * 2.0;
				// Flash, red-gold, brief.
				float flash = pow(inv, 14.0);
				emit += mix(HOT, ORANGE, 0.35) * flash * inside * (1.3 - 0.7 * r);
				// The area glows red while it burns.
				emit += LIGHT_COL * 0.25 * inv * inv * exp2(-r * r * 1.2) * inside;
				// Rays.
				float rays = pow(soft_at(dir * 6.0), 5.0) * 1.6;
				emit += mix(ORANGE, CRIMSON, 0.5) * rays * exp2(-r * 1.6) * pow(inv, 2.0) * 4.0 * inside;
				// Smoke rolls in as the fire dies.
				if (b > 0.3) {
					dark += soft_at(p * 1.6 + vec2(t * 0.15, 0.0)) * smoothstep(0.3, 0.9, b) * inside * 0.3;
				}
			}
			// Sparks flung outward along 64 lanes.
			float lanes = 64.0;
			float lane = floor((ang / TAU + 0.5) * lanes);
			float laneA = (lane + 0.5) / lanes * TAU - PI;
			float across = abs(sin(ang - laneA)) * r * 320.0;
			float along = b * (0.9 + hash1(lane) * 0.7) - r;
			float spark = smoothstep(0.0, 0.008, along) * smoothstep(0.09, 0.0, along) * exp2(-across * across * 0.6);
			emit += mix(HOT, ORANGE, b) * spark * step(0.4, hash1(lane + 3.0)) * inv * 2.5;
		} else if (r < 1.02) {
			// ---------------------------------------------------- aftermath
			// The smoke from the blast clearing (as it ended there).
			// Gone by scorch 0.45 (nova_charge.gd then hides this layer).
			dark += soft_at(p * 1.6 + vec2(t * 0.15, 0.0)) * 0.3 * pow(max(1.0 - scorch / 0.45, 0.0), 2.0) * smoothstep(1.02, 0.85, r);
		}
	}

	COLOR = vec4(emit * fadeEdge, clamp(dark * fadeEdge, 0.0, 0.6));
}
