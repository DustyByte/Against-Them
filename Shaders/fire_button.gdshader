shader_type canvas_item;
// Fire button, in the HP bulb's language: no outlines. A soft, flat disc lit
// from inside with the selected weapon's accent, a glowing bullet in it and a soft
// halo. Pressing pushes it in, brightens it and sends out a soft wave of light.
//
// It is also an aim stick (on_run_hud.gd): dragged, the face shrinks into a
// knob (a smaller orb) that follows the finger inside a dark pool, its bullet
// turning to point the way it aims; pulled past the pool's edge (firing) the
// edge fills with light. At aim = 0 it looks exactly like the plain button.

uniform vec2 rect_size = vec2(300.0, 300.0);
uniform float radius = 82.0;
uniform vec4 accent : source_color = vec4(0.62, 0.88, 0.95, 1.0);
uniform float pressed : hint_range(0.0, 1.0) = 0.0;   // held-down look
uniform float ripple : hint_range(0.0, 1.0) = 1.0;    // 0 = just pressed .. 1 = gone
uniform float aim : hint_range(0.0, 1.0) = 0.0;       // 0 = button .. 1 = aim stick
uniform vec2 knob_offset = vec2(0.0);                 // px from the centre, within the ring
uniform float bullet_angle = 0.0;                     // radians the bullet turns (0 = up)
uniform float firing : hint_range(0.0, 1.0) = 0.0;    // knob pulled past the ring
uniform float aim_grow = 0.35;                        // the pool is this much bigger while aiming

float sd_round_box(vec2 p, vec2 half_size, float r) {
	vec2 q = abs(p) - half_size + r;
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

// Bullet pointing up: a body with a rounded (ogive) tip and a rim at the base.
float sd_bullet(vec2 p, float s) {
	float body = sd_round_box(p - vec2(0.0, 0.18 * s), vec2(0.17 * s, 0.3 * s), 0.02 * s);
	vec2 tp = (p - vec2(0.0, -0.12 * s)) / vec2(0.17 * s, 0.42 * s);
	float tip = (length(tp) - 1.0) * 0.17 * s;
	tip = max(tip, p.y - (-0.12 * s));                 // keep the top half only
	float base_rim = sd_round_box(p - vec2(0.0, 0.5 * s), vec2(0.2 * s, 0.04 * s), 0.015 * s);
	return min(min(body, tip), base_rim);
}

vec2 rotated(vec2 v, float a) {
	float c = cos(a);
	float s = sin(a);
	return vec2(c * v.x - s * v.y, s * v.x + c * v.y);
}

void fragment() {
	vec2 p = UV * rect_size - rect_size * 0.5;
	float rad = radius * (1.0 - 0.05 * pressed * (1.0 - aim)) * (1.0 + aim_grow * aim);
	float r = length(p);
	float ripple_r = mix(rad, rad + 34.0, ripple);
	vec2 kc = knob_offset * aim;
	float kr = mix(rad, radius * 0.5, aim);
	vec2 pk = p - kc;
	float rk = length(pk);
	if (r > max(rad + 30.0, ripple_r + 16.0) && rk > kr + 30.0) {
		discard;
	}

	vec3 acc = accent.rgb;
	vec4 col = vec4(0.0);
	float lit = max(pressed * (1.0 - aim), firing);

	// ---- aiming: a dark pool under the knob, its edge filling with light when firing ----
	if (aim > 0.0) {
		float rn = r / rad;
		float pool = (1.0 - smoothstep(0.6, 1.05, rn)) * 0.32 * aim;
		col = vec4(0.02, 0.035, 0.06, pool);
		// a wide, soft wash of light inside the edge (no ring), only while firing
		float band = exp(-pow((r - rad * 0.82) / (rad * 0.26), 2.0)) * (1.0 - smoothstep(rad * 0.95, rad * 1.12, r));
		float edge_light = band * aim * firing;
		col.rgb = mix(col.rgb, acc, edge_light * 0.8);
		col.a = max(col.a, edge_light * 0.18);
	}

	// ---- the orb (the whole button, or the knob while aiming) ----
	float glow_k = 0.32 + 0.3 * lit;
	// halo around the orb, brighter when pressed / firing
	float halo = exp(-max(rk - kr, 0.0) * 0.08) * step(kr, rk);
	col.rgb = mix(col.rgb, acc, halo * (1.0 - col.a * 0.6));
	col.a = max(col.a, halo * (0.04 + 0.13 * lit));

	float in_orb = 1.0 - smoothstep(kr - 1.2, kr + 1.2, rk);
	float kn = clamp(rk / kr, 0.0, 1.0);
	float inner = pow(1.0 - kn, 1.3);
	vec3 dark = vec3(0.045, 0.065, 0.1);
	vec3 light = acc * (0.4 + 0.3 * inner);
	vec3 orb = mix(dark, light, glow_k * (0.35 + 0.25 * inner));   // soft and flat, not glassy
	col = mix(col, vec4(orb, 0.72 + 0.2 * lit), in_orb);

	// bullet icon, glowing inside the orb, turned towards the aim
	float s = kr * 0.95;
	vec2 pb = rotated(pk, -bullet_angle * aim);
	float d_b = sd_bullet(pb, s);
	float bullet = 1.0 - smoothstep(-1.0, 1.0, d_b);
	vec3 bullet_rgb = mix(acc, vec3(1.0), 0.45 + 0.35 * lit);
	float b_glow = exp(-max(d_b, 0.0) * 0.18) * in_orb;
	col.rgb += acc * b_glow * (0.08 + 0.12 * lit);
	col.rgb = mix(col.rgb, bullet_rgb, bullet);
	col.a = max(col.a, bullet);
	// a softer band where the casing meets the tip
	float seam = (1.0 - smoothstep(0.0, 1.5, abs(pb.y - (-0.12 * s)) - 0.5)) * bullet;
	col.rgb = mix(col.rgb, acc * 0.6, seam * 0.45);

	// press / shot flash
	col.rgb = mix(col.rgb, vec3(1.0), (1.0 - ripple) * 0.25 * in_orb);

	// a soft wave of light moving outward after a press or shot
	float wave = exp(-pow((r - ripple_r) / 9.0, 2.0)) * (1.0 - ripple);
	col.rgb = mix(col.rgb, mix(acc, vec3(1.0), 0.3), wave * (1.0 - col.a * 0.5));
	col.a = max(col.a, wave * 0.3);

	COLOR = col;
}
