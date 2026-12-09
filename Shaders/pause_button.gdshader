shader_type canvas_item;
// HUD pause button, in the same language as the rest of the run HUD: no
// outlines, no glass, no glow. A flat dark disc with two light bars.
// One pass, no textures.

uniform vec4 frame_color : source_color = vec4(0.62, 0.88, 0.95, 1.0);

const float RADIUS = 0.58;         // disc radius, in UV * 2 space

float sd_round_box(vec2 p, vec2 half_size, float r) {
	vec2 q = abs(p) - half_size + r;
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float aa = fwidth(p.x) * 1.2;

	float d = length(p) - RADIUS;
	if (d > 0.05) {
		discard;
	}

	vec4 col = vec4(0.0);
	vec3 fc = frame_color.rgb;

	// the disc: flat and dark
	float inside = 1.0 - smoothstep(-aa, aa, d);
	vec3 body = vec3(0.035, 0.05, 0.08);
	col = mix(col, vec4(body, 0.78), inside);

	// the two pause bars
	vec2 bar_half = vec2(0.055, 0.2);
	float d_bars = min(sd_round_box(p - vec2(-0.105, 0.0), bar_half, 0.03),
	                   sd_round_box(p - vec2(0.105, 0.0), bar_half, 0.03));
	float bars = 1.0 - smoothstep(-aa, aa, d_bars);
	col.rgb = mix(col.rgb, mix(fc, vec3(1.0), 0.45), bars);

	COLOR = col;
}
