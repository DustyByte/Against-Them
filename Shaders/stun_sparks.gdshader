shader_type canvas_item;

// Stun sparks (stun_system.gd): one instance per stunned enemy, a box over its
// head. Three gold dots circle on a flat ellipse, the nearer ones bigger and
// brighter. INSTANCE_CUSTOM = (phase 0-1, fade 0-1, -, -).

const vec2 BOX = vec2(88.0, 36.0);     // stun_system.gd's BOX
const vec2 ORBIT = vec2(36.0, 11.0);
const float SPIN = 7.0;                // radians a second
const vec3 GOLD = vec3(1.0, 0.95, 0.62);

varying float phase;
varying float fade;

void vertex() {
	phase = INSTANCE_CUSTOM.x;
	fade = INSTANCE_CUSTOM.y;
	if (fade <= 0.0) {
		VERTEX = vec2(0.0);   // unused slot: collapsed, draws nothing
	}
}

void fragment() {
	vec2 p = (UV - 0.5) * BOX;
	float a = 0.0;
	for (int k = 0; k < 3; k++) {
		float t = phase * 6.2831853 + TIME * SPIN + 6.2831853 * float(k) / 3.0;
		vec2 c = vec2(cos(t) * ORBIT.x, sin(t) * ORBIT.y);
		float front = 0.55 + 0.45 * sin(t);
		float r = 4.5 + 3.0 * front;
		float dot_a = 1.0 - smoothstep(r - 1.2, r, length(p - c));
		a = max(a, dot_a * (0.5 + 0.5 * front));
	}
	COLOR = vec4(GOLD, a * fade);
}
