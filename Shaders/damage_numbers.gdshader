shader_type canvas_item;

// Every floating damage number of the run, one MultiMesh instance per glyph
// (damage_numbers.gd). The instance transform is where the glyph's atlas cell
// goes (top-left); INSTANCE_CUSTOM holds (spawn time, glyph index, row (0
// normal, 1 crit), 1 = in use); the instance colour is the number's colour.
// The glyph rises by `rise` while fading in over `fade_in`, and is gone at
// `lifetime`, all from its age here, so the CPU only writes it once.
//
// The atlas (TEXTURE) holds outline coverage in red and fill in green, fill
// drawn over outline (see damage_numbers.gd): the fill is tinted with the
// number's colour, what's left of the outline with outline_color.

uniform float now = 0.0;            // damage_numbers.gd's clock, wrapped
uniform float clock_wrap = 8.0;
uniform float lifetime = 0.4;
uniform float fade_in = 0.3;
uniform float rise = 50.0;
uniform vec2 atlas_size = vec2(1.0);
uniform int glyph_count = 17;       // the digits, '.', '-', the reaction icons and the crit star
uniform float cell_u[34];           // row * glyph_count + glyph
uniform float cell_w[34];
uniform vec2 row_top = vec2(0.0);
uniform vec2 row_height = vec2(1.0);
uniform vec4 outline_color : source_color = vec4(0.02, 0.03, 0.06, 0.85);

varying float fade;
varying vec4 tint;

void vertex() {
	float age = mod(now - INSTANCE_CUSTOM.x + clock_wrap, clock_wrap);
	int row = int(INSTANCE_CUSTOM.z + 0.5);
	int idx = row * glyph_count + int(INSTANCE_CUSTOM.y + 0.5);
	float t = min(age / fade_in, 1.0);
	fade = t;
	tint = COLOR;
	if (INSTANCE_CUSTOM.w < 0.5 || age >= lifetime) {
		VERTEX = vec2(0.0);   // unused or expired: collapsed, draws nothing
	} else {
		vec2 q = VERTEX + 0.5;   // 0..1 across the quad, y down
		float top = row == 0 ? row_top.x : row_top.y;
		float h = row == 0 ? row_height.x : row_height.y;
		vec2 size = vec2(cell_w[idx], h);
		// VERTEX is still local here; the glyph's position is added after.
		VERTEX = q * size + vec2(0.0, -rise * t);
		UV = (vec2(cell_u[idx], top) + q * size) / atlas_size;
	}
}

void fragment() {
	vec4 s = texture(TEXTURE, UV);
	float fill = s.g;
	float rim = s.r;   // outline still showing around the fill
	vec3 pm = tint.rgb * fill + outline_color.rgb * outline_color.a * rim;
	float a = fill + outline_color.a * rim;
	COLOR = vec4(pm / max(a, 0.0001), a * fade);
}
