shader_type canvas_item;

// A lightning bolt's glow. Its size flickers every frame around flickerSlider,
// worked out here from TIME and a per-bolt seed (it used to be a script per
// bolt setting it from FastNoiseLite every frame: a fresh value each frame,
// centred on 0 with a spread of ~0.25 and within ~+-0.65, times 0.5).

uniform float flickerSlider : hint_range(0.0, 1.0, 0.01) = 0.2;
uniform vec4 color : source_color;
uniform float flicker_seed = 0.0;

float hash(float n) {
	return fract(sin(n) * 43758.5453);
}

void fragment() {
	// Average of three per-frame randoms: bell-shaped like the old noise.
	float frame = floor(TIME * 60.0) + flicker_seed * 1000.0;
	float noise = (hash(frame) + hash(frame + 17.31) + hash(frame + 41.77)) / 3.0 * 2.0 - 1.0;
	float radius = flickerSlider + noise * 0.75 * 0.5;
	COLOR = vec4(1.0, 1.0, 1.0, 0.0);
	float r = distance(UV, vec2(0.5));
	if (r < radius) {
		COLOR = vec4(color.rgb, -2.0 * (r - radius));
	}
}
