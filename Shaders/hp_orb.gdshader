shader_type canvas_item;
// Echo's HP: a glass bulb lit like Echo's eye, sitting in a dark socket.
// As HP drops the light dims (and flickers when low) and cracks spread
// across the glass from an impact point. At 0 HP the bulb is shattered:
// shards are missing and the light is out. One pass, one draw call.

uniform float health : hint_range(0.0, 1.0) = 1.0;   // shown HP ratio
uniform float flash = 0.0;     // 0..1, a hit
uniform float danger = 0.0;    // 0..1, low-HP flicker strength
uniform float broken = 0.0;    // 0..1, shattered (death)
uniform vec2 impact = vec2(0.34, 0.30);   // where the cracks start (q space, y up)

const vec3 EYE_CORE = vec3(0.78, 0.91, 0.99);   // #c7e8fc, Echo's eye
const vec3 EYE_GLOW = vec3(0.62, 0.86, 1.0);    // #9fdbff
const vec3 HOOD = vec3(0.067, 0.094, 0.11);     // #11181c
const vec3 HOOD_RIM = vec3(0.19, 0.24, 0.32);   // #313d52
// Sizes are in units of the old 90 px half-size; the quad is now larger
// (QUAD) so the halo has room to spread at high HP.
const float QUAD = 1.4;      // quad half-size in those units
const float R = 0.66;        // bulb radius
const float SOCKET = 0.80;   // socket outer radius

vec2 hash2(vec2 p) {
	p = vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)));
	return fract(sin(p) * 43758.5453);
}

// Voronoi: x = distance to the nearest cell edge, y = that cell's random id.
vec2 voronoi(vec2 x) {
	vec2 n = floor(x);
	vec2 f = fract(x);
	vec2 mg;
	vec2 mr;
	float md = 8.0;
	for (int j = -1; j <= 1; j++)
	for (int i = -1; i <= 1; i++) {
		vec2 g = vec2(float(i), float(j));
		vec2 o = hash2(n + g);
		vec2 r = g + o - f;
		float d = dot(r, r);
		if (d < md) { md = d; mr = r; mg = g; }
	}
	float id = hash2(n + mg + 17.0).x;
	md = 8.0;
	for (int j = -2; j <= 2; j++)
	for (int i = -2; i <= 2; i++) {
		vec2 g = mg + vec2(float(i), float(j));
		vec2 o = hash2(n + g);
		vec2 r = g + o - f;
		if (dot(mr - r, mr - r) > 0.00001)
			md = min(md, dot(0.5 * (mr + r), normalize(r - mr)));
	}
	return vec2(md, id);
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.0 * QUAD;
	vec2 q = vec2(p.x, -p.y);                  // y up
	float r = length(q);
	float aa = fwidth(p.x) * 1.2;
	if (r > QUAD) {
		discard;
	}

	// How lit the eye is: follows HP, flickers when low, out when broken.
	float flick = danger * (0.5 + 0.5 * sin(TIME * 23.0) * sin(TIME * 7.3 + 1.7));
	float light = mix(0.22, 1.0, pow(health, 0.8)) * (1.0 - 0.45 * flick) * (1.0 - broken);
	light = max(light, 0.0);
	float damage = 1.0 - health;

	vec4 col = vec4(0.0);

	// ---- halo of eye light around the socket ----
	// Glow strength follows HP all the way down: widest and brightest at
	// full, shrinking and fading with every lost point, gone when broken.
	float full = health * (1.0 - broken) * (1.0 - 0.45 * flick);
	float halo = exp(-max(r - SOCKET, 0.0) * mix(16.0, 5.8, full)) * step(SOCKET, r);
	halo *= 1.0 - smoothstep(QUAD - 0.15, QUAD, r);   // fade before the quad edge
	col = vec4(mix(EYE_GLOW, EYE_CORE, full * 0.4), halo * 0.55 * full);

	// ---- socket (Echo's hood around the eye) ----
	float in_socket = 1.0 - smoothstep(SOCKET - aa, SOCKET + aa, r);
	// a soft hood-blue ring, lighter toward its outer edge, no dark lines
	vec3 socket = mix(HOOD_RIM * 0.7, HOOD_RIM, smoothstep(R, SOCKET, r));
	// eye light spilling onto the socket
	socket += EYE_GLOW * exp(-max(r - R, 0.0) * 10.0) * (0.08 * light + 0.35 * full);
	col = mix(col, vec4(socket, 1.0), in_socket);

	// ---- the bulb ----
	float in_bulb = 1.0 - smoothstep(R - aa, R + aa, r);
	if (in_bulb > 0.0) {
		float rn = r / R;                       // 0 centre .. 1 edge

		// glass shards: small near the impact, larger farther away
		vec2 rel = q - impact;
		float dist = length(rel);
		float scale = 0.07 + 0.42 * dist;       // cell size grows with distance
		vec2 v = voronoi(rel / scale + 3.7);
		float edge_px = v.x * scale;            // edge distance in q units

		// a shard knocked out of the socket (only once shattered)
		float missing = step(v.y, broken * 0.42) * step(0.001, broken);

		// lit glass: bright core falling off to the rim
		float inner = pow(max(1.0 - rn, 0.0), 1.4);   // rn passes 1 on the anti-aliased edge
		vec3 lit = mix(EYE_GLOW, EYE_CORE, inner) * (0.35 + 0.85 * inner) * (0.55 + 0.35 * full);
		vec3 dark = vec3(0.05, 0.065, 0.085) + vec3(0.03, 0.04, 0.05) * inner;
		vec3 glass = mix(dark, lit, light);
		// soft inner shadow at the glass edge
		glass *= mix(1.0, 0.86, smoothstep(0.8, 1.0, rn));

		// cracks: spread from the impact as HP drops, everywhere once broken
		float reach = mix(damage * 1.9, 3.0, broken);
		float front = 1.0 - smoothstep(reach - 0.12, reach, dist);
		float w = 0.0035 + 0.003 * damage;
		float line = (1.0 - smoothstep(w, w + aa, edge_px)) * front * step(0.02, damage + broken);
		// a crack is a dark seam with a glint of light along it
		vec3 seam = mix(vec3(0.02, 0.03, 0.045), EYE_CORE * 1.15, 0.25 + 0.55 * light);
		glass = mix(glass, seam, line * 0.85);
		// light catching the broken facets near the impact
		glass += EYE_CORE * front * (1.0 - smoothstep(0.0, 0.05, edge_px)) * 0.12 * light;

		// glass highlight (top-left), always there while the glass is whole
		vec2 hl = (q - vec2(-0.26, 0.3)) * vec2(1.0, 1.7);
		float spec = (1.0 - smoothstep(0.08, 0.2, length(hl))) * (1.0 - missing);
		glass += vec3(0.9, 0.97, 1.0) * spec * 0.35;

		// hit flash
		glass = mix(glass, vec3(1.0), flash * 0.5);

		// shards still in place: dead grey glass with a faint sheen
		vec3 shard = vec3(0.1, 0.125, 0.16) + vec3(0.05, 0.06, 0.07) * inner + vec3(0.9, 0.97, 1.0) * spec * 0.25;
		shard = mix(shard, vec3(0.3, 0.36, 0.42), line * 0.8);
		glass = mix(glass, shard, broken * (1.0 - missing));
		// knocked-out shards: the empty socket shows through, darkest at its back
		vec3 hole = HOOD * 0.12 * (0.6 + 0.4 * rn);
		glass = mix(glass, hole, missing);

		col.rgb = mix(col.rgb, glass, in_bulb);
		col.a = max(col.a, in_bulb);
	}

	COLOR = col;
}
