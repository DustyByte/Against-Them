shader_type canvas_item;
render_mode blend_add, unshaded;

// Charged Magazine: a quick burst of electricity over a weapon card's ammo
// number when lightning puts rounds back in the gun (hanger_weapon_card.gd).
//   - three jagged arcs crackle across the number, re-forming ~30 times a
//     second like real sparks, and thin out as the burst fades
//   - a soft charge glow behind the number that flashes and dies away
// Additive: only adds light, nothing to hide. Runs only while the burst plays
// (the node is freed after), one small quad.

uniform float progress = 0.0;      // 0 -> 1 over the burst
uniform float seed = 0.0;          // a new one per burst, so no two look alike
uniform vec2 rect_size = vec2(130.0, 60.0);

const vec3 CORE = vec3(0.92, 0.97, 1.0);
const vec3 GLOW = vec3(0.45, 0.7, 1.0);
const int NODES = 7;               // kinks per arc

float hash(float x) { return fract(sin(x * 91.3458 + seed * 17.13) * 47453.5453); }

// Height of arc `k` at x (0..1), for this flicker frame: a polyline through
// NODES random points, pinned towards the middle at both ends.
float arc_y(float x, float k, float frame, float base, float amp) {
	float fx = x * float(NODES - 1);
	float i = floor(fx);
	float f = fx - i;
	float a = hash(i + k * 13.0 + frame * 7.0) - 0.5;
	float b = hash(i + 1.0 + k * 13.0 + frame * 7.0) - 0.5;
	float edge = sin(x * PI);               // calmer at the ends
	return base + mix(a, b, f) * amp * (0.35 + 0.65 * edge);
}

void fragment() {
	vec2 p = UV;
	float t = progress;
	float fade = 1.0 - t;
	float frame = floor(TIME * 30.0);
	// A stutter, as sparks do: some frames almost dark.
	float flick = 0.55 + 0.45 * step(0.25, hash(frame + 3.0));

	vec3 rgb = vec3(0.0);
	// Arcs fade and stop one by one: three at first, one at the end.
	for (int k = 0; k < 3; k++) {
		float kf = float(k);
		float alive = clamp((1.0 - t) * 3.0 - kf * 0.6, 0.0, 1.0);
		if (alive <= 0.0) {
			continue;
		}
		float base = 0.5 + (kf - 1.0) * 0.16;
		float y = arc_y(p.x, kf, frame, base, 0.55);
		float d = abs(p.y - y) * rect_size.y;          // px from the arc
		float core = exp2(-d * d * 0.9);
		float halo = exp2(-d * 0.35) * 0.35;
		// Arcs reach across the number but not the whole card.
		float span = smoothstep(0.0, 0.12, p.x) * smoothstep(1.0, 0.88, p.x);
		rgb += (CORE * core + GLOW * halo) * span * alive;
	}

	// Charge glow behind the number: a flash that swells and dies.
	vec2 c = (p - 0.5) * vec2(rect_size.x / rect_size.y, 1.0);
	float glow = exp2(-dot(c, c) * 7.0) * pow(fade, 1.5) * 0.9;
	rgb += GLOW * glow;

	COLOR = vec4(rgb * flick * (0.4 + 0.6 * fade), 1.0);
}
