shader_type canvas_item;
render_mode unshaded;

// Sekaizan: a tear in space along the line where a Slash formed. Local px:
// origin where the slash was cast, +x its direction; the tear is a straight
// slit across that direction at x = `line_x`, `half_length` each side.
//
// Its outline is an eye-like lens: long knife-thin tails at both ends and a
// smooth bulge in the middle, the upper lip's bulge a little to one side of
// the lower's so it looks torn, not drawn with a compass. No border: the edge
// is sharp, and inside, the pale silver of the cut's lips falls away into deep
// space: faint drifting nebula, dust lanes, a few twinkling stars and a soft
// glow at its core.
//
// It rips along the line right behind the swinging blade (`grow`, from the end
// the swing started at), splits wide (`open`), and seals back to nothing.

uniform float line_x = 90.0;
uniform float half_length = 120.0;
uniform float max_half_width = 38.0;
uniform float grow = 0.0;        // 0..1 of the line ripped so far, following the swing
uniform float swing = 1.0;       // which end the swing (and so the rip) started from
uniform float open = 0.0;        // 0..1, how wide the tear has split
uniform float pulse = 0.0;       // slow breathing while it stays open
uniform float seed = 0.0;
uniform vec4 flesh_color : source_color = vec4(0.58, 0.62, 0.78, 1.0);
uniform vec4 deep_color : source_color = vec4(0.14, 0.15, 0.24, 1.0);
uniform vec4 void_color : source_color = vec4(0.02, 0.02, 0.04, 1.0);

varying vec2 lp;

// Perspective (mirrors Slash.warp / Slash.unwarp in slash.gd): the slit is
// drawn as if lying on the ground, warped around `pivot` (its middle). This
// turns a screen offset from where it was cast into the slit's own frame
// (+x along `dir`), or returns a far-away point if it's past the horizon.
uniform vec2 dir = vec2(1.0, 0.0);
uniform vec2 pivot = vec2(0.0);
uniform float persp_depth = 480.0;
uniform float persp_flat = 0.85;

vec2 to_frame(vec2 screen) {
	vec2 s = screen - pivot;
	float a = 1.0 - 2.0 * s.y / (persp_flat * persp_depth);
	if (a <= 0.0) {
		return vec2(1e6);
	}
	float dy = persp_depth * (sqrt(a) - 1.0);   // with down = negative
	vec2 g = pivot + vec2(s.x / (1.0 + dy / persp_depth), -dy);
	return vec2(dot(g, dir), dot(g, vec2(-dir.y, dir.x)));
}

void vertex() {
	lp = VERTEX;
}

float hash(float n) {
	return fract(sin(n * 127.1 + seed * 311.7) * 43758.5453);
}

float noise1(float x) {
	float i = floor(x);
	float f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(hash(i), hash(i + 1.0), f) * 2.0 - 1.0;
}

// No sin() of big numbers: on mobile GPUs that loses precision and the noise
// turns blocky. Kept to a small range with mod() too.
float hash2(vec2 p) {
	p = mod(p + seed * 7.0, 1024.0);
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash2(i);
	float b = hash2(i + vec2(1.0, 0.0));
	float c = hash2(i + vec2(0.0, 1.0));
	float d = hash2(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float amp = 0.5;
	for (int i = 0; i < 4; i++) {
		v += vnoise(p) * amp;
		p = p * 2.03 + vec2(17.1, 9.3);
		amp *= 0.5;
	}
	return v;
}

// A star layer: one possible star per `cell` px square, `density` of the cells
// lit, each a soft point that twinkles at its own rate.
float stars(vec2 p, float cell, float density, float size) {
	vec2 id = floor(p / cell);
	vec2 f = fract(p / cell) - 0.5;
	float h = hash2(id + 3.7);
	if (h < 1.0 - density) {
		return 0.0;
	}
	vec2 offset = vec2(hash2(id + 1.3), hash2(id + 8.9)) - 0.5;
	float dist = length((f - offset * 0.6) * cell);
	float twinkle = 0.6 + 0.4 * sin(TIME * (1.5 + h * 4.0) + h * 40.0);
	return exp(-dist * dist / (size * size)) * twinkle * (0.5 + 0.5 * fract(h * 13.7));
}

// What's on the other side: deep space, fixed to the tear itself (it moves
// with the tear, not with the camera), drifting very slowly.
vec3 cosmos(vec2 local, float u, float depth) {
	vec2 drift = vec2(TIME * 2.0, TIME * -1.0);
	vec2 p = mod(local + drift + seed * 37.0, 4096.0);
	vec3 space = vec3(0.012, 0.012, 0.045);
	// Nebula: two clouds of colour over each other, with darker dust lanes.
	float n1 = fbm(p / 90.0);
	float n2 = fbm(p / 55.0 + 5.2);
	float dust = fbm(p / 40.0 + 11.0);
	vec3 violet = vec3(0.36, 0.20, 0.70);
	vec3 teal = vec3(0.12, 0.52, 0.72);
	vec3 rose = vec3(0.62, 0.22, 0.55);
	space += violet * smoothstep(0.44, 0.80, n1) * 0.56;
	space += teal * smoothstep(0.49, 0.84, n2) * 0.44;
	space += rose * smoothstep(0.62, 0.85, n1 * n2 * 1.6) * 0.28;
	space *= mix(1.0, 0.35, smoothstep(0.55, 0.8, dust));
	// A soft bright core glowing out of the middle of the slit.
	float core = exp(-pow((u - 0.5) / 0.16, 2.0)) * smoothstep(0.35, 1.0, depth);
	space += vec3(0.55, 0.58, 0.85) * core * 0.24;
	// Stars: many faint ones and a few bright ones.
	float s = stars(p * 1.0, 6.0, 0.23, 0.7) * 0.6 + stars(p * 0.6 + 50.0, 15.0, 0.15, 1.2) * 1.05;
	space += vec3(0.88, 0.92, 1.0) * s;
	return space;
}

// One lip's distance from the line at position u (0..1): a bell-shaped bulge
// centred at `mid`, over thin tails tapering to a point at both ends.
float lip(float u, float mid) {
	float m = abs(u - 0.5) * 2.0;                 // 0 middle, 1 ends
	float tail = pow(clamp(1.0 - m, 0.0, 1.0), 0.8);   // the thin tails taper to points
	float bell = exp(-pow((u - mid) / 0.26, 2.0));      // the rounded bulge
	return 0.07 * tail + 0.93 * bell * (1.0 - pow(m, 4.0));
}

void fragment() {
	vec2 bp = to_frame(lp);   // this pixel in the slit's own frame
	float u = (bp.y + half_length) / (2.0 * half_length);   // 0..1 along the tear

	vec4 col = vec4(0.0);
	if (u >= 0.0 && u <= 1.0) {
		// Ripped so far, behind the blade.
		float fromStart = swing > 0.0 ? u : 1.0 - u;
		float along = 1.0 - smoothstep(grow - 0.06, grow, fromStart);
		float size = max_half_width * open * (1.0 + pulse * 0.06) * along;
		// A slight waviness along the lips, so they look torn.
		float wav = 1.0 + 0.10 * noise1(u * 14.0);
		float d = bp.x - line_x;
		// Far lip and near lip, bulging at slightly different places.
		float h = d >= 0.0 ? lip(u, 0.47) * size * wav : lip(u, 0.53) * size * (2.0 - wav);
		float ad = abs(d);
		float aa = 1.0;
		float inside = 1.0 - smoothstep(h - aa, h + aa, ad);
		if (inside > 0.0) {
			float depth = 1.0 - ad / max(h, 0.001);       // 0 at the lips, 1 at the middle
			vec3 v = cosmos(bp, u, depth);
			// The silver lips fall away into it.
			vec3 lipCol = mix(flesh_color.rgb, deep_color.rgb, smoothstep(0.0, 0.18, depth));
			v = mix(lipCol, v, smoothstep(0.06, 0.30, depth));
			col = vec4(v, inside);
		}
	}
	COLOR = col;
}
