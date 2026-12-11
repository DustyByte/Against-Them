shader_type canvas_item;
// Touch joystick, in the HP bulb's language: no outlines. The base is a soft
// dark pool that fades out at its edge; the knob is a soft, flat disc lit
// from inside. While held the knob brightens, light pools toward the push
// and a thin crisp line joins the centre to the knob. Pixel units, one pass.

uniform vec2 rect_size = vec2(320.0, 320.0);
uniform float base_radius = 135.0;
uniform float knob_radius = 67.0;
uniform vec2 knob_offset = vec2(0.0);   // knob center relative to base center, px
uniform float held : hint_range(0.0, 1.0) = 0.0;
uniform vec4 frame_color : source_color = vec4(0.62, 0.88, 0.95, 1.0);

const vec3 CORE = vec3(0.78, 0.91, 0.99);

void fragment() {
	vec2 p = UV * rect_size - rect_size * 0.5;   // px from base center
	float r = length(p);
	vec2 kp = p - knob_offset;
	float kr = length(kp);
	float pad = 24.0;
	if (r > base_radius + pad && kr > knob_radius + pad) {
		discard;
	}

	vec3 fc = frame_color.rgb;
	vec4 col = vec4(0.0);

	// ---- base: a dark pool, densest in the middle, fading away at its edge ----
	float rb = r / base_radius;
	float pool = (1.0 - smoothstep(0.55, 1.05, rb)) * (0.3 + 0.12 * held);
	col = vec4(0.02, 0.035, 0.06, pool);

	// light gathering toward the push, just inside the edge (no rim line)
	float push = clamp(length(knob_offset) / base_radius, 0.0, 1.0);
	vec2 dir = push > 0.001 ? normalize(knob_offset) : vec2(0.0);
	float facing = r > 0.0 ? dot(p / r, dir) : 0.0;
	float arc = smoothstep(0.2, 0.9, facing) * push * held;
	float band = exp(-pow((r - base_radius * 0.92) / (base_radius * 0.14), 2.0));
	float lit = band * arc;
	col.rgb = mix(col.rgb, fc, lit * 0.6);
	col.a = max(col.a, lit * 0.3);

	// a crisp line from the centre to the knob while held: BEAM_HALF_WIDTH px
	// either side, with a one-pixel soft edge so it isn't jagged
	float tl = clamp(dot(p, knob_offset) / max(dot(knob_offset, knob_offset), 1.0), 0.0, 1.0);
	float td = length(p - knob_offset * tl);
	const float BEAM_HALF_WIDTH = 1.5;
	float beam = (1.0 - smoothstep(BEAM_HALF_WIDTH - 0.6, BEAM_HALF_WIDTH + 0.6, td)) * held * push * step(knob_radius * 0.8, kr);
	col.rgb = mix(col.rgb, fc, beam * 0.6);
	col.a = max(col.a, beam * 0.3);

	// ---- knob: a soft disc lit from inside ----
	float glow_k = 0.25 + 0.4 * held;
	// soft halo around the orb
	float halo = exp(-max(kr - knob_radius, 0.0) * 0.09) * step(knob_radius, kr);
	col.rgb = mix(col.rgb, fc, halo * (1.0 - col.a * 0.6));
	col.a = max(col.a, halo * (0.03 + 0.09 * held));

	float in_knob = 1.0 - smoothstep(knob_radius - 1.2, knob_radius + 1.2, kr);
	float kn = clamp(kr / knob_radius, 0.0, 1.0);
	float inner = pow(1.0 - kn, 1.4);
	vec3 dark = vec3(0.05, 0.075, 0.11);
	vec3 light = mix(fc, CORE, inner * 0.5) * (0.45 + 0.35 * inner);
	vec3 knob_rgb = mix(dark, light, glow_k * (0.4 + 0.25 * inner));
	col = mix(col, vec4(knob_rgb, 0.78 + 0.17 * held), in_knob);

	COLOR = col;
}
