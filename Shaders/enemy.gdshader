shader_type canvas_item;

// Shared by every enemy part: one material (Material/enemy.tres, or
// enemy_boss.tres for bosses) and one texture (Assets/Enemies/EnemyAtlas.png),
// so the renderer can draw all enemies in a few batches instead of one draw per
// sprite.
//
// It also does the body bob that enemies 1 and 4 used to animate with their
// own AnimationPlayer. A part is recognised by the atlas region it shows (the
// rects below are in atlas pixels: x, y, width, height); keep them in sync with
// the atlas if it is ever rebuilt. Enemy 6's walk (legs sliding and
// stretching, body bobbing) is here too, matching its old AnimationPlayer.
//
// enemy_time is advanced by world.gd and stops while the game is paused. Each
// enemy stores its own phase (0..1) once in its Wrapper's modulate.r, read in
// vertex() and then reset to white.

global uniform float enemy_time;
uniform bool outline = false;   // boss outline
uniform vec4 outline_color : source_color = vec4(1.0, 0.47, 0.47, 1.0);

const vec2 ATLAS_SIZE = vec2(512.0, 288.0);
const vec4 E1_HEAD = vec4(317.0, 4.0, 99.0, 95.0);
const vec4 E1_TENTACLES = vec4(4.0, 4.0, 91.0, 156.0);
const vec4 E4_BODY = vec4(4.0, 164.0, 86.0, 70.0);
const vec4 E4_HEAD = vec4(420.0, 4.0, 85.0, 95.0);
const vec4 E6_BODY_BEHIND = vec4(99.0, 4.0, 120.0, 115.0);
const vec4 E6_BODY_FRONT = vec4(223.0, 4.0, 90.0, 96.0);
const vec4 E6_LEG_BEHIND0 = vec4(4.0, 238.0, 64.0, 44.0);
const vec4 E6_LEG_BEHIND1 = vec4(150.0, 238.0, 78.0, 35.0);
const vec4 E6_LEG_FRONT0 = vec4(94.0, 164.0, 67.0, 64.0);
const vec4 E6_LEG_FRONT1 = vec4(165.0, 164.0, 39.0, 61.0);
const vec4 E6_LEG_FRONT2 = vec4(334.0, 164.0, 34.0, 51.0);
const vec4 E6_LEG_FRONT3 = vec4(372.0, 164.0, 75.0, 46.0);
// Enemy 6's walk loop, in the old animation's time: 0.6 long, played at 0.65
// speed (0.923 s). Each leg goes back and forth twice a loop.
const float E6_LOOP = 0.6;
const float E6_SPEED = 0.65;

varying float outlined;   // 1 on the parts a boss gets an outline on

bool shows(vec2 px, vec4 r) {
	return px.x > r.x - 1.0 && px.y > r.y - 1.0 && px.x < r.x + r.z + 1.0 && px.y < r.y + r.w + 1.0;
}

// 0 -> 1 -> 0 over one cycle, linear like the old keyframes.
float bob(float cycles) {
	return 1.0 - abs(1.0 - 2.0 * fract(cycles));
}

// One enemy 6 leg: from (x_a, scale_a) at loop time t_a to (x_b, scale_b)
// 0.15 later and back, every 0.3. rest_x is where the scene puts the leg.
// Slides and stretches it sideways around its own centre.
vec2 e6_leg(vec2 v, float t, float t_a, float rest_x, float x_a, float x_b, float s_a, float s_b) {
	float k = 1.0 - abs(1.0 - 2.0 * fract((t - t_a) / 0.3));
	v.x = v.x * mix(s_a, s_b, k) + mix(x_a, x_b, k) - rest_x;
	return v;
}

void vertex() {
	float phase = COLOR.r;
	COLOR.rgb = vec3(1.0);
	outlined = 0.0;
	vec2 px = UV * ATLAS_SIZE;
	// Each part moves by the difference from its rest pose (the scene position)
	// and is squashed around its centre, as its keyframes did.
	if (shows(px, E1_HEAD)) {              // enemy 1: 1 s cycle
		float k = bob(enemy_time + phase);
		VERTEX.y = VERTEX.y * (1.0 - 0.125 * k) + 3.75 * k;
		outlined = 1.0;
	} else if (shows(px, E1_TENTACLES)) {
		VERTEX.y -= 18.25 * bob(enemy_time + phase);
		outlined = 1.0;
	} else if (shows(px, E4_BODY)) {       // enemy 4: 0.8 s cycle, in step with its hops
		float k = bob(enemy_time / 0.8 + phase);
		VERTEX.y = VERTEX.y * (1.0 - 0.18309 * k) - 6.62486 * k;
		outlined = 1.0;
	} else if (shows(px, E4_HEAD)) {
		float k = bob(enemy_time / 0.8 + phase);
		VERTEX.y = VERTEX.y * (1.0 - 0.10443 * k) + 7.0 * k;
		outlined = 1.0;
	} else if (px.y < 120.0 && (shows(px, E6_BODY_BEHIND) || shows(px, E6_BODY_FRONT))) {
		float t = fract(enemy_time * E6_SPEED / E6_LOOP + phase) * E6_LOOP;
		VERTEX.y += 4.0 * bob(t / E6_LOOP);   // both halves sink 4 px mid-loop
	} else if (px.y > 160.0) {
		float t = fract(enemy_time * E6_SPEED / E6_LOOP + phase) * E6_LOOP;
		if (shows(px, E6_LEG_FRONT0)) {
			VERTEX = e6_leg(VERTEX, t, 0.0, -59.5, -59.5, -79.0, 1.0, 1.5820895);
		} else if (shows(px, E6_LEG_FRONT1)) {
			VERTEX = e6_leg(VERTEX, t, 0.1, -28.5, -28.5, -36.0, 1.0, 1.3846154);
		} else if (shows(px, E6_LEG_FRONT2)) {
			VERTEX = e6_leg(VERTEX, t, 0.075, 13.25, 24.125, 13.25, 1.6397059, 1.0);
		} else if (shows(px, E6_LEG_FRONT3)) {
			VERTEX = e6_leg(VERTEX, t, 0.05, 53.5, 53.5, 39.5, 1.0, 0.62666667);
		} else if (shows(px, E6_LEG_BEHIND0)) {
			VERTEX = e6_leg(VERTEX, t, 0.1, -48.0, -48.0, -63.0, 1.0, 1.46875);
		} else if (shows(px, E6_LEG_BEHIND1)) {
			VERTEX = e6_leg(VERTEX, t, 0.05, 55.0, 64.0, 55.0, 1.2307693, 1.0);
		}
	}
}

void fragment() {
	// COLOR arrives as the texture colour times the vertex colour.
	if (outline && outlined > 0.5 && COLOR.a == 0.0) {
		vec2 s = TEXTURE_PIXEL_SIZE;
		float around = texture(TEXTURE, UV + vec2(0.0, -s.y)).a + texture(TEXTURE, UV + vec2(0.0, s.y)).a
			+ texture(TEXTURE, UV + vec2(-s.x, 0.0)).a + texture(TEXTURE, UV + vec2(s.x, 0.0)).a;
		if (around > 0.0) {
			COLOR = outline_color;
		}
	}
}
