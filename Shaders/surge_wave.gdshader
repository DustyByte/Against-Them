shader_type canvas_item;
render_mode blend_add, unshaded;

// Surge's shockwave: a bright arc of a ring rolling out from the muzzle, inside
// a cone. Drawn on one rect that covers the cone; `radius` grows from 0.

uniform float radius = 0.0;        // px, the wave front
uniform float half_angle = 0.5;    // radians
uniform float fade = 1.0;
uniform float thickness = 38.0;    // px
uniform vec4 edge_color : source_color = vec4(0.38, 0.78, 1.0, 1.0);
uniform vec4 core_color : source_color = vec4(0.9, 0.98, 1.0, 1.0);

varying vec2 lp;

void vertex() {
	lp = VERTEX;   // local px, origin at the muzzle, +x along the shot
}

void fragment() {
	float d = length(lp);
	float a = abs(atan(lp.y, lp.x));
	// The arc frays a little (so it isn't a perfect compass line) and thins
	// towards the cone's edges.
	float wob = sin(atan(lp.y, lp.x) * 14.0 + d * 0.04) * 1.6;
	float ang = 1.0 - smoothstep(half_angle * 0.55, half_angle, a);
	float x = (d + wob - radius) / thickness;   // 0 at the front
	float front = x > 0.0 ? exp(-x * x * 10.0) : exp(-x * x * 0.9);
	float core = exp(-x * x * 45.0);
	// A fainter ring trailing behind.
	float x2 = (d - radius * 0.72) / (thickness * 0.6);
	float echo = exp(-x2 * x2 * 6.0) * 0.35;
	// A faint wash over the ground the wave has already crossed.
	float wash = (1.0 - step(radius + wob, d)) * smoothstep(0.0, radius + 1.0, d) * 0.12;
	float alpha = (front * 0.8 + echo + wash) * ang * fade;
	vec3 col = edge_color.rgb * alpha + core_color.rgb * core * ang * fade;
	COLOR = vec4(col, clamp(alpha + core * ang * fade, 0.0, 1.0));
}
