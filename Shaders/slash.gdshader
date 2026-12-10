shader_type canvas_item;
render_mode unshaded;

// Slash: a flat moon-silver blade-arc drawn on one rect (slash.gd sizes the rect
// to it every frame). Local px: origin where the slash was cast, +x the
// direction it flies.
//
// The blade is a shallow arc of a large circle centred at (center_x, 0): its
// inner (back) edge lies on `radius`, its front bulges out by up to `width`
// in the middle and thins to knife points at both tips. No outline: the edges
// are sharp, and the colour is a gradient through the blade (white at the
// cutting front, cool steel-blue to the back), with faint lengthwise streaks.
//
// Forming: the blade is swept tip to tip like a sword swing (`formed` 0 -> 1,
// `swing` picks the side it starts from), leaving a fading smear behind the
// tip. Flying: it moves out along +x and smears into a speed trail `trail` px
// long behind it, long while it's fast, shrinking as it slows.

uniform float center_x = 0.0;
uniform float radius = 230.0;
uniform float width = 22.0;
uniform float half_span = 0.52;    // radians each side of +x
uniform float formed = 1.0;        // 0..1 of the arc swept so far
uniform float swing = 1.0;         // +1 sweeps from -y to +y, -1 the other way
uniform float smear = 1.0;         // the swing's smear while forming
uniform float trail = 0.0;         // px of speed trail behind it in flight
uniform float flash = 0.0;         // brightens the blade at the break-off
uniform float fade = 1.0;
uniform vec4 back_color : source_color = vec4(0.32, 0.36, 0.48, 1.0);
uniform vec4 body_color : source_color = vec4(0.78, 0.83, 0.94, 1.0);
uniform vec4 front_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);

varying vec2 lp;

// Perspective (mirrors Slash.warp / Slash.unwarp in slash.gd): the blade is
// drawn as if lying on the ground, warped around `pivot` (its middle). This
// turns a screen offset from where it was cast into the blade's own frame
// (+x along `dir`), or returns a far-away point if it's past the horizon.
uniform vec2 dir = vec2(1.0, 0.0);
uniform vec2 pivot = vec2(0.0);
uniform float persp_depth = 480.0;
uniform float persp_flat = 0.85;

vec2 to_frame(vec2 screen) {
	vec2 s = screen - pivot;
	float a = 1.0 - 2.0 * s.y / (persp_flat * persp_depth);
	if (a <= 0.0) {
		return vec2(1e6);
	}
	float dy = persp_depth * (sqrt(a) - 1.0);   // with down = negative
	vec2 g = pivot + vec2(s.x / (1.0 + dy / persp_depth), -dy);
	return vec2(dot(g, dir), dot(g, vec2(-dir.y, dir.x)));
}

void vertex() {
	lp = VERTEX;
}

float hash(float n) {
	return fract(sin(n * 91.345) * 47453.5453);
}

float noise1(float x) {
	float i = floor(x);
	float f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(hash(i), hash(i + 1.0), f);
}

// Thickness along the arc: knife-thin tips, full in the middle.
float profile(float u) {
	return width * pow(clamp(sin(3.14159 * u), 0.0, 1.0), 1.5);
}

void fragment() {
	vec2 bp = to_frame(lp);   // this pixel in the blade's own frame
	vec2 q = bp - vec2(center_x, 0.0);
	float r = length(q);
	float u = (atan(q.y, q.x) + half_span) / (2.0 * half_span);   // 0..1 along the arc
	float aa = 1.2;   // px of edge softening: crisp, but not jagged

	// Which part of the arc exists yet, and where the swing's tip is.
	float head = swing > 0.0 ? formed : 1.0 - formed;
	float lo = swing > 0.0 ? 0.0 : head;
	float hi = swing > 0.0 ? head : 1.0;

	float a = 0.0;
	vec3 col = body_color.rgb;

	// The blade.
	if (u >= lo && u <= hi) {
		float w = profile(u);
		float s = (r - radius) / max(w, 0.001);   // 0 back edge, 1 front edge
		float inside = smoothstep(-aa, aa, r - radius) * smoothstep(-aa, aa, radius + w - r);
		// Fainter towards the back, so the blade reads as moving forward.
		float body = inside * mix(0.55, 1.0, smoothstep(0.0, 0.7, s));
		float streak = 0.82 + 0.18 * noise1(s * 7.0 + floor(u * 3.0) * 13.0);
		a = body * streak;
		col = mix(back_color.rgb, body_color.rgb, smoothstep(0.0, 0.5, s));
		col = mix(col, front_color.rgb, smoothstep(0.45, 1.0, s) * (0.55 + 0.45 * flash));
	}

	// While forming: a smear behind the swinging tip, just inside the arc.
	if (smear > 0.0 && a < 0.01 && u >= lo && u <= hi) {
		float behind = abs(u - head);
		float band = smoothstep(radius - 46.0, radius, r) * step(r, radius);
		float sm = exp(-behind * 6.0) * band * 0.5 * smear * pow(sin(3.14159 * u), 0.6);
		if (sm > a) {
			a = sm;
			col = mix(back_color.rgb, body_color.rgb, 0.5);
		}
	}

	// In flight: the speed trail, the band the blade has swept through in the
	// last `trail` px of travel, fading out behind it.
	if (trail > 0.0 && a < 0.01 && abs(bp.y) < radius) {
		// How far the arc would have to move back for its back edge to reach here.
		float dx = (bp.x - center_x) - sqrt(radius * radius - bp.y * bp.y);
		float back = -dx;
		if (back > 0.0 && back < trail) {
			float ut = (asin(clamp(bp.y / radius, -1.0, 1.0)) + half_span) / (2.0 * half_span);
			if (ut >= 0.0 && ut <= 1.0) {
				float t = back / trail;
				float tr = pow(1.0 - t, 1.6) * pow(sin(3.14159 * ut), 1.2) * 0.6;
				// Lengthwise streaks in the trail too.
				tr *= 0.85 + 0.15 * noise1(ut * 26.0);
				a = tr;
				col = mix(body_color.rgb, back_color.rgb, t);
			}
		}
	}

	COLOR = vec4(col, clamp(a, 0.0, 1.0) * fade);
}
