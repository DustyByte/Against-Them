shader_type canvas_item;

// Home screen backdrop, in two rects so the nebula sprites (home_space.gd)
// can sit between them, back to front:
//   part 0 (Space):  the deep-space gradient and a soft vignette;
//   (the nebulas: sprites, the farthest things, drifting slowest)
//   part 1 (Stars):  the star clusters, then the stray stars over them,
//                    drawn as light over what's behind (transparent elsewhere).
// Drift speeds go with distance: nebulas slowest, then clusters, then the
// stray stars.
//
// The clusters only switch on inside a few soft areas. home_space.gd moves
// them: cluster_n is where each is now, and cluster_shift_n how far it has
// drifted, so its stars move with it.

uniform int part = 0;
uniform vec4 top_color : source_color = vec4(0.020, 0.032, 0.062, 1.0);
uniform vec4 bottom_color : source_color = vec4(0.004, 0.007, 0.016, 1.0);
uniform vec4 star_tint : source_color = vec4(0.80, 0.90, 1.0, 1.0);
uniform float vignette_strength : hint_range(0.0, 1.0) = 0.55;

// Star clusters: xy = centre on screen (0..1), z = radius (share of screen
// height), w = density. Set every frame by home_space.gd.
uniform vec4 cluster_1 = vec4(0.30, 0.20, 0.02, 1.0);
uniform vec4 cluster_2 = vec4(0.60, 0.55, 0.026, 0.85);
uniform vec4 cluster_3 = vec4(0.85, 0.85, 0.022, 0.95);
uniform vec2 cluster_shift_1 = vec2(0.0);
uniform vec2 cluster_shift_2 = vec2(0.0);
uniform vec2 cluster_shift_3 = vec2(0.0);
uniform float cluster_brightness : hint_range(0.0, 4.0) = 2.2;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

// One layer of stars on a grid: each cell may hold one star at a random spot.
// `halo` adds a soft glow around the brighter ones.
float star_layer(vec2 px, float cell, float chance, float radius, vec2 drift, float twinkle_speed, float halo) {
	vec2 p = px + drift * TIME;
	vec2 id = floor(p / cell);
	vec2 local = fract(p / cell) * cell;

	float h = hash(id);
	if (h > chance) {
		return 0.0;
	}

	vec2 star_pos = vec2(hash(id + 13.7), hash(id + 71.3)) * (cell - 2.0 * radius) + radius;
	float d = length(local - star_pos);
	float core = smoothstep(radius, 0.0, d);
	float twinkle = 0.65 + 0.35 * sin(TIME * twinkle_speed + h * 40.0);
	float brightness = mix(0.35, 1.0, hash(id + 5.1));
	float glow = halo * smoothstep(radius * 5.0, 0.0, d) * brightness * brightness;
	return (core + glow) * twinkle * brightness;
}

void fragment() {
	vec2 px = FRAGCOORD.xy;
	vec2 v = UV - 0.5;
	float vignette = clamp(1.0 - dot(v, v) * 2.2 * vignette_strength, 0.0, 1.0);

	if (part == 0) {
		COLOR = vec4(mix(top_color.rgb, bottom_color.rgb, UV.y) * vignette, 1.0);
	} else {
		vec3 light = vec3(0.0);

		// Star clusters: far-off patches of small, whiter stars over a faint
		// glow, each drifting at its own speed.
		float aspect = SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x;
		vec2 q = vec2(UV.x * aspect, UV.y);
		vec4 cl[3] = vec4[3](cluster_1, cluster_2, cluster_3);
		vec2 sh[3] = vec2[3](cluster_shift_1, cluster_shift_2, cluster_shift_3);
		for (int i = 0; i < 3; i++) {
			vec2 d = q - vec2(cl[i].x * aspect, cl[i].y);
			float cm = cl[i].w * exp(-dot(d, d) / (cl[i].z * cl[i].z));
			if (cm > 0.02) {
				// FRAGCOORD's y runs the other way in some renderers; the drift is sideways only.
				vec2 p = px + vec2(sh[i].x, 0.0) + float(i) * 257.0;
				float cs = star_layer(p + 977.0, 6.0, min(cm * 0.5, 0.5), 0.8, vec2(0.0), 1.7, 0.0);
				cs += star_layer(p + 433.0, 15.0, min(cm * 0.4, 0.45), 1.05, vec2(0.0), 1.1, 0.18) * 1.3;
				light += mix(star_tint.rgb, vec3(1.0), 0.45) * cs * cluster_brightness;
				light += vec3(0.32, 0.5, 0.72) * min(cm, 1.0) * 0.05;   // light of stars too faint to see
			}
		}

		// Stray stars, nearest of all: three layers, the closer ones faster. A
		// positive drift samples further right as time goes on, so the stars move
		// left, the same way as the clusters and nebulas.
		float stars = star_layer(px + 59.0, 26.0, 0.22, 0.8, vec2(3.0, 0.0), 1.6, 0.0) * 0.35;
		stars += star_layer(px, 38.0, 0.40, 1.1, vec2(3.6, 0.0), 1.3, 0.0) * 0.55;
		stars += star_layer(px + 311.0, 95.0, 0.32, 1.7, vec2(5.0, 0.0), 0.8, 0.0);
		light += star_tint.rgb * stars;

		// Light over what's behind: the brighter, the more it covers.
		float a = clamp(max(light.r, max(light.g, light.b)), 0.0, 1.0);
		COLOR = vec4(light / max(a, 0.0001), a * vignette);
	}
}
