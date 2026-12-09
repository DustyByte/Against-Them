shader_type canvas_item;
// Weapon hanger card, in the HP bulb's language: no outlines. A soft dark
// panel with an ammo / reload bar, and the weapon in a soft disc on the
// right, its silhouette lit with the weapon's accent. The selected weapon's
// orb lights up and glows; the other sits back, dim.
// One pass per card; the picture is only read inside the orb.

uniform vec2 rect_size = vec2(300.0, 86.0);
uniform sampler2D icon_tex : source_color, filter_linear;
uniform vec4 accent : source_color = vec4(0.62, 0.88, 0.95, 1.0);
uniform float selected : hint_range(0.0, 1.0) = 1.0;
uniform float bar_value : hint_range(0.0, 1.0) = 1.0;   // ammo left, or reload progress
uniform float reloading : hint_range(0.0, 1.0) = 0.0;
uniform float ult_ready : hint_range(0.0, 1.0) = 1.0;

const vec3 ULT = vec3(0.58, 0.93, 0.56);
const float ORB_R = 33.0;
const float BODY_HALF_H = 24.0;
const float BODY_ROUND = 18.0;

float sd_round_box(vec2 p, vec2 half_size, float r) {
	vec2 q = abs(p) - half_size + r;
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

void fragment() {
	vec2 px = UV * rect_size;
	float cy = rect_size.y * 0.5;
	float aa = 1.0;

	vec2 orb_c = vec2(rect_size.x - ORB_R - 8.0, cy);
	float body_x0 = 8.0;
	float body_x1 = orb_c.x;
	vec2 body_c = vec2((body_x0 + body_x1) * 0.5, cy);
	vec2 body_half = vec2((body_x1 - body_x0) * 0.5, BODY_HALF_H);

	float d_orb = length(px - orb_c) - ORB_R;
	float d_body = sd_round_box(px - body_c, body_half, BODY_ROUND);
	float d_any = min(d_orb, d_body);
	if (d_any > 18.0) {
		discard;
	}

	float sel = selected;
	vec3 acc = accent.rgb;
	vec4 col = vec4(0.0);

	// ---- panel: dark, a soft accent wash toward the orb when selected ----
	float in_body = 1.0 - smoothstep(-aa, aa, d_body);
	float along = smoothstep(body_x0, body_x1, px.x);
	vec3 body = vec3(0.025, 0.035, 0.06) + acc * (0.05 + 0.1 * along) * sel;
	// fades out softly toward its left end instead of stopping at an edge
	float body_a = (0.62 + 0.2 * sel) * mix(0.35, 1.0, smoothstep(body_x0, body_x0 + 70.0, px.x));
	col = mix(col, vec4(body, body_a), in_body);

	// ---- ammo / reload bar ----
	float bx0 = 34.0;
	float bx1 = orb_c.x - ORB_R - 12.0;
	float by = cy + 15.0;
	float bar_h = 2.0;
	float d_track = sd_round_box(vec2(px.x - (bx0 + bx1) * 0.5, px.y - by), vec2((bx1 - bx0) * 0.5, bar_h), bar_h);
	float in_track = 1.0 - smoothstep(-aa, aa, d_track);
	float edge = mix(bx0, bx1, clamp(bar_value, 0.0, 1.0));
	float in_fill = in_track * (1.0 - smoothstep(edge - 0.5, edge + 0.5, px.x));
	vec3 bar_rgb = mix(acc, vec3(1.0), 0.15);
	bar_rgb = mix(bar_rgb, vec3(0.95, 0.98, 1.0) * (0.8 + 0.2 * sin(px.x * 0.12 - TIME * 9.0)), reloading);
	col.rgb = mix(col.rgb, vec3(0.07, 0.09, 0.13), in_track * 0.8);
	col.rgb = mix(col.rgb, bar_rgb * (0.6 + 0.4 * sel), in_fill);
	// a faint glow off the filled part
	float bar_glow = exp(-max(d_track, 0.0) * 0.5) * step(0.0, d_track) * step(px.x, edge) * in_body;
	col.rgb += bar_rgb * bar_glow * 0.12 * (0.4 + 0.6 * sel);

	// ---- ultimate: a small glowing dot at the left ----
	float d_pip = length(px - vec2(24.0, cy - 2.0)) - 3.5;
	float in_pip = (1.0 - smoothstep(-aa, aa, d_pip)) * ult_ready;
	col.rgb = mix(col.rgb, mix(ULT, vec3(1.0), 0.3), in_pip * (0.6 + 0.4 * sel));
	col.rgb += ULT * exp(-max(d_pip, 0.0) * 0.3) * 0.25 * ult_ready * in_body;

	// ---- weapon orb ----
	// halo, only around the selected weapon
	float halo = exp(-max(d_orb, 0.0) * 0.12) * step(0.0, d_orb) * sel;
	col.rgb = mix(col.rgb, acc, halo * (1.0 - col.a * 0.5));
	col.a = max(col.a, halo * 0.3);

	float in_orb = 1.0 - smoothstep(-aa, aa, d_orb);
	if (in_orb > 0.0) {
		float on = clamp(length(px - orb_c) / ORB_R, 0.0, 1.0);
		float inner = pow(1.0 - on, 1.3);
		vec3 dark = vec3(0.035, 0.05, 0.08);
		vec3 lit = acc * (0.12 + 0.3 * inner);
		vec3 orb = mix(dark, lit, (0.25 + 0.75 * sel) * (0.6 + 0.3 * inner));   // soft and flat, not glassy
		vec2 iuv = (px - orb_c) / (ORB_R * 2.0 * 0.92) + 0.5;
		vec4 t = texture(icon_tex, iuv);
		float lum = dot(t.rgb, vec3(0.299, 0.587, 0.114));
		// the weapon is the dark shape on the pastel circle
		float weapon = (1.0 - smoothstep(0.32, 0.5, lum)) * t.a;
		vec3 weapon_rgb = mix(acc, vec3(1.0), 0.55);
		weapon_rgb = mix(vec3(dot(weapon_rgb, vec3(0.333))) * 0.7, weapon_rgb, 0.3 + 0.7 * sel);
		orb = mix(orb, weapon_rgb, weapon);
		col = mix(col, vec4(orb, 0.92), in_orb);
	}

	// deselected cards sit back
	col.a *= 0.7 + 0.3 * sel;
	COLOR = col;
}
