shader_type canvas_item;

// Lightning sparks (lightning_sparks.gd), one MultiMesh instance each.
// INSTANCE_CUSTOM = (launch angle, speed / 100, spawn time, size).
// Matches the old per-flash GPUParticles2D: flown at speed scale 2 under
// gravity 300, coloured (0.79, 0.979, 1) times its colour ramp.

uniform float now;
uniform float lifetime = 0.5;
const float CLOCK_WRAP = 8.0;
const float SPEED_SCALE = 2.0;
const vec2 GRAVITY = vec2(0.0, 300.0);
const vec4 TINT = vec4(0.79, 0.979, 1.0, 1.0);
const vec4 RAMP_A = vec4(0.7882353, 0.98039216, 1.0, 1.0);
const vec4 RAMP_B = vec4(0.38070002, 0.76707, 0.81, 0.0);
const float RAMP_FROM = 0.5351682;

varying float life;

void vertex() {
	float age = mod(now - INSTANCE_CUSTOM.z + CLOCK_WRAP, CLOCK_WRAP);
	life = age / lifetime;
	if (INSTANCE_CUSTOM.w <= 0.0 || age > lifetime) {
		VERTEX = vec2(0.0);   // unused, expired or not yet started: collapsed
	} else {
		float t = age * SPEED_SCALE;   // the particle's own clock
		vec2 velocity = vec2(cos(INSTANCE_CUSTOM.x), sin(INSTANCE_CUSTOM.x)) * INSTANCE_CUSTOM.y * 100.0;
		VERTEX = VERTEX * INSTANCE_CUSTOM.w + velocity * t + 0.5 * GRAVITY * t * t;
	}
}

void fragment() {
	vec4 ramp = mix(RAMP_A, RAMP_B, clamp((life - RAMP_FROM) / (1.0 - RAMP_FROM), 0.0, 1.0));
	COLOR = texture(TEXTURE, UV) * ramp * TINT;
}
