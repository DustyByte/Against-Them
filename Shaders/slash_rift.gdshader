shader_type canvas_item;
render_mode unshaded;

// Sekaizan: a tear in space along the line where a Slash formed. Local px:
// origin where the slash was cast, +x its direction; the tear is a straight
// slit across that direction at x = `line_x`, `half_length` each side.
//
// Its outline is an eye-like lens: long knife-thin tails at both ends and a
// smooth bulge in the middle, the upper lip's bulge a little to one side of
// the lower's so it looks torn, not drawn with a compass. No border: the edge
// is sharp, and inside, the pale silver of the cut's lips falls away into a
// black void with a few drifting specks.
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

float hash2(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233)) + seed) * 43758.5453);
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
	float u = (lp.y + half_length) / (2.0 * half_length);   // 0..1 along the tear

	vec4 col = vec4(0.0);
	if (u >= 0.0 && u <= 1.0) {
		// Ripped so far, behind the blade.
		float fromStart = swing > 0.0 ? u : 1.0 - u;
		float along = 1.0 - smoothstep(grow - 0.06, grow, fromStart);
		float size = max_half_width * open * (1.0 + pulse * 0.06) * along;
		// A slight waviness along the lips, so they look torn.
		float wav = 1.0 + 0.10 * noise1(u * 14.0);
		float d = lp.x - line_x;
		// Far lip and near lip, bulging at slightly different places.
		float h = d >= 0.0 ? lip(u, 0.47) * size * wav : lip(u, 0.53) * size * (2.0 - wav);
		float ad = abs(d);
		float aa = 1.0;
		float inside = 1.0 - smoothstep(h - aa, h + aa, ad);
		if (inside > 0.0) {
			float depth = 1.0 - ad / max(h, 0.001);       // 0 at the lips, 1 at the middle
			vec3 v = mix(flesh_color.rgb, deep_color.rgb, smoothstep(0.0, 0.35, depth));
			v = mix(v, void_color.rgb, smoothstep(0.3, 0.75, depth));
			// Sparse specks drifting in the void.
			vec2 cell = floor((lp + vec2(TIME * 6.0, TIME * -3.0)) / 5.0);
			float star = step(0.986, hash2(cell)) * smoothstep(0.5, 0.9, depth);
			v += vec3(0.85, 0.92, 1.0) * star * 0.8;
			col = vec4(v, inside);
		}
	}
	COLOR = col;
}
