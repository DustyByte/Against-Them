shader_type canvas_item;
// Run EXP bar, in the HP bulb's language: no outlines. A small glowing orb
// holds the level, and a soft rounded trough fills with flowing
// violet-to-cyan energy that glows. One pass, pixel units.

uniform vec2 rect_size = vec2(840.0, 76.0);
uniform float fill : hint_range(0.0, 1.0) = 0.5;
uniform float gain_pulse = 0.0;    // 0..1, brightens the leading edge on pickup
uniform float level_flash = 0.0;   // 0..1, flash on level up
uniform vec4 frame_color : source_color = vec4(0.62, 0.88, 0.95, 1.0);
uniform vec4 energy_from : source_color = vec4(0.58, 0.45, 1.0, 1.0);
uniform vec4 energy_to : source_color = vec4(0.5, 0.92, 1.0, 1.0);

const float ORB_R = 22.0;
const float BAR_HALF_H = 8.0;
const float BAR_GAP = 12.0;        // space between orb and trough
const float INSET = 2.5;           // fill inset inside the trough

// Capsule from x0 to x1 (centres of its round ends), half height h.
float sd_capsule(vec2 p, float x0, float x1, float cy, float h) {
	vec2 q = vec2(p.x - clamp(p.x, x0, x1), p.y - cy);
	return length(q) - h;
}

void fragment() {
	vec2 px = UV * rect_size;
	float cy = rect_size.y * 0.5;
	float aa = 1.0;

	vec2 orb_c = vec2(ORB_R + 7.0, cy);
	float bar_x0 = orb_c.x + ORB_R + BAR_GAP + BAR_HALF_H;
	float bar_x1 = rect_size.x - 10.0 - BAR_HALF_H;

	float d_bar = sd_capsule(px, bar_x0, bar_x1, cy, BAR_HALF_H);
	float d_orb = length(px - orb_c) - ORB_R;
	float d_any = min(d_bar, d_orb);
	if (d_any > 18.0) {
		discard;
	}

	vec4 col = vec4(0.0);

	// ---- trough: a dark, softly shaded groove ----
	float in_bar = 1.0 - smoothstep(-aa, aa, d_bar);
	float vy = (px.y - cy) / BAR_HALF_H;     // -1 top .. 1 bottom
	vec3 trough = mix(vec3(0.015, 0.02, 0.04), vec3(0.04, 0.05, 0.08), smoothstep(-1.0, 1.0, vy));
	col = mix(col, vec4(trough, 0.7), in_bar);

	// fill: the same capsule, inset, cut at the fill level
	float fh = BAR_HALF_H - INSET;
	float d_fill_area = sd_capsule(px, bar_x0, bar_x1, cy, fh);
	float in_fill_area = 1.0 - smoothstep(-aa, aa, d_fill_area);
	float fx0 = bar_x0 - fh;
	float fx1 = bar_x1 + fh;
	float t_x = clamp((px.x - fx0) / (fx1 - fx0), 0.0, 1.0);
	float edge_x = mix(fx0, fx1, clamp(fill, 0.0, 1.0));
	// the leading edge is rounded too
	float d_front = length(vec2(max(px.x - (edge_x - fh), 0.0), px.y - cy)) - fh;
	float filled = (1.0 - smoothstep(-aa, aa, d_front)) * in_fill_area * step(0.001, fill);

	// energy: gradient along the bar, flowing bands, lit from above
	vec3 energy = mix(energy_from.rgb, energy_to.rgb, t_x);
	float flow = sin((px.x - TIME * 140.0) * 0.045 + sin(px.x * 0.013 + TIME) * 1.5);
	energy *= 0.86 + 0.14 * flow;
	float fy = (px.y - cy) / fh;
	energy *= 1.0 - 0.3 * smoothstep(0.1, 1.0, fy);
	energy += vec3(0.22) * smoothstep(-0.2, -0.95, fy);
	col.rgb = mix(col.rgb, energy, filled);
	col.a = max(col.a, filled);

	// bright leading edge with a glow that swells on pickup
	float edge_d = abs(px.x - edge_x);
	float edge_glow = exp(-edge_d * (0.16 - 0.08 * gain_pulse)) * in_bar * step(0.001, fill);
	vec3 edge_rgb = mix(energy_to.rgb, vec3(1.0), 0.6);
	col.rgb += edge_rgb * edge_glow * (0.22 + 0.45 * gain_pulse);

	// ---- level orb ----
	float in_orb = 1.0 - smoothstep(-aa, aa, d_orb);
	float on = clamp(length(px - orb_c) / ORB_R, 0.0, 1.0);
	float inner = pow(1.0 - on, 1.3);
	vec3 mid = mix(energy_from.rgb, energy_to.rgb, 0.5);
	vec3 orb = mix(vec3(0.05, 0.05, 0.1), mid, 0.35 + 0.25 * inner);   // soft and flat, not glassy
	col = mix(col, vec4(orb, 0.95), in_orb);

	// level-up flash over everything lit
	col.rgb = mix(col.rgb, vec3(1.0), level_flash * 0.55 * max(filled, in_orb));

	// soft glow around the energy and the orb
	float glow_fill = exp(-max(d_bar, 0.0) * 0.28) * step(0.0, d_bar) * step(px.x, edge_x + 6.0) * step(0.001, fill);
	float glow_orb = exp(-max(d_orb, 0.0) * 0.22) * step(0.0, d_orb);
	vec3 glow_rgb = mix(energy_from.rgb, energy_to.rgb, t_x);
	float glow_a = glow_fill * (0.16 + 0.3 * level_flash) + glow_orb * (0.22 + 0.4 * level_flash);
	col.rgb = mix(col.rgb, mix(glow_rgb, mid, glow_orb), glow_a * (1.0 - col.a));
	col.a = max(col.a, glow_a);

	COLOR = col;
}
