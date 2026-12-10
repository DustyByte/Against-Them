class_name DamageNumbers
extends MultiMeshInstance2D

## Draws every floating damage and heal number of a run from this one node.
## Each number fades in while rising for FADE_IN_TIME, then disappears at
## LIFETIME. Created by world.gd; global.add_damage_text() adds to it.
##
## Same look as drawing the text with draw_string (same font, sizes, colours
## and dark outline), but on the GPU: every glyph is a quad in one MultiMesh,
## cut out of a small atlas the font is rendered into once (a SubViewport,
## updated once). The shader (damage_numbers.gdshader) moves and fades each
## glyph from its spawn time, so GDScript only writes a number's glyphs when
## it appears and clears them when it expires. Before, every live number was
## redrawn from GDScript every frame (outline + fill per glyph): with a few
## hundred hits a second that cost ~7 ms a frame.
##
## The atlas keeps outline and fill apart, so one atlas serves every colour:
## outline coverage goes in red, fill in green (fill drawn over the outline,
## so red is the outline still showing around it). The shader tints the fill
## with the number's colour and the outline with OUTLINE_COLOR.
##
## Elemental reactions put their icon left of the number (ICONS), and other
## crits the crit star (CRIT_ICON): the icons are extra glyphs in the same
## atlas, so they take the number's colour and outline too.

const RISE: float = 50.0
const FADE_IN_TIME: float = 0.3
const LIFETIME: float = 0.4
## Sizes are in world pixels; the run camera's 0.6 zoom shows them at about
## 22 px (normal) and 34 px (crit) on screen.
const FONT_SIZE: int = 36
const CRIT_FONT_SIZE: int = 56
## A dark rim under every number so it reads over the ground and enemies alike.
const OUTLINE_SIZE: int = 8
const OUTLINE_COLOR := Color(0.02, 0.03, 0.06, 0.85)
## Glyph slots, reused oldest first (about 300 numbers' worth). When full, new
## glyphs replace the oldest ones still showing.
const CAPACITY: int = 2400
## The shader's clock wraps every this many seconds (spawn times are stored
## at reduced precision on some renderers, so they're kept small).
const CLOCK_WRAP: float = 8.0
const GLYPHS: String = "0123456789.-"
const PAD: int = OUTLINE_SIZE   # room for the outline around each glyph in the atlas
## Reaction icons (white silhouettes), by damage type. Their glyph index
## follows GLYPHS, in this order.
var ICONS: Dictionary = {   # (a var: its keys come from the global autoload)
	global.DAMAGE_TYPES.MELT: preload("res://Assets/HUD Elements/ReactionIcons/melt.png"),
	global.DAMAGE_TYPES.OVERLOAD: preload("res://Assets/HUD Elements/ReactionIcons/overload.png"),
	global.DAMAGE_TYPES.SUPERCONDUCT: preload("res://Assets/HUD Elements/ReactionIcons/superconduct.png"),
	global.DAMAGE_TYPES.WILD_FIRE: preload("res://Assets/HUD Elements/ReactionIcons/wild_fire.png"),
}
## On crits that aren't a reaction (reactions use the crit size too).
const CRIT_ICON: Texture2D = preload("res://Assets/HUD Elements/ReactionIcons/crit.png")
## An icon is this many times the font size, with ICON_GAP px before the number.
const ICON_SCALE: float = 0.86
const ICON_GAP: float = 2.0
const EMPTY_TRANSFORM := Transform2D(Vector2.ZERO, Vector2.ZERO, Vector2.ZERO)

var _font: Font = ThemeDB.fallback_font
var _rid: RID
var _mat: ShaderMaterial
var _now: float = 0.0
var _clock: float = 0.0          # _now wrapped to CLOCK_WRAP, for the shader
var _next_slot: int = 0
# Glyphs are written in ring order, so they also expire in that order.
var _oldest: int = 0
var _live: int = 0
var _born: PackedFloat32Array = []
# Per atlas row (0 normal, 1 crit): each glyph's advance, and where its cell is.
var _advance: Array[PackedFloat32Array] = [PackedFloat32Array(), PackedFloat32Array()]
var _ascent: PackedFloat32Array = [0.0, 0.0]
var _glyph_index: Dictionary = {}   # character -> index in GLYPHS
var _icon_index: Dictionary = {}    # damage type -> glyph index of its icon
var _crit_index: int                # glyph index of CRIT_ICON (after ICONS)


## Renders the glyphs into the atlas once: per row, each glyph in a cell PAD
## wider than it on every side, its baseline PAD + ascent from the row's top.
## Then the reaction icons, their outline drawn as copies around them.
class AtlasDrawer extends Node2D:
	var font: Font
	var rows: Array = []   # [font size, row top] per row
	var icons: Array = []  # textures, in glyph order after GLYPHS

	func _draw() -> void:
		for row in rows:
			var size: int = row[0]
			var x: float = 0.0
			var baseline: float = row[1] + DamageNumbers.PAD + font.get_ascent(size)
			for c in DamageNumbers.GLYPHS:
				var at := Vector2(x + DamageNumbers.PAD, baseline)
				draw_string_outline(font, at, c, HORIZONTAL_ALIGNMENT_LEFT, -1, size, DamageNumbers.OUTLINE_SIZE, Color(1.0, 0.0, 0.0, 1.0))
				draw_string(font, at, c, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(0.0, 1.0, 0.0, 1.0))
				x += font.get_char_size(c.unicode_at(0), size).x + DamageNumbers.PAD * 2
			var side: float = DamageNumbers.icon_size(size)
			# Centred on the digits: about half their height above the baseline.
			var iconTop: float = baseline - font.get_ascent(size) * 0.36 - side * 0.5
			var r: float = DamageNumbers.OUTLINE_SIZE * 0.5
			for tex: Texture2D in icons:
				var rect := Rect2(x + DamageNumbers.PAD, iconTop, side, side)
				for k in 16:   # the outline: the silhouette dilated by r
					draw_texture_rect(tex, Rect2(rect.position + Vector2.from_angle(TAU * k / 16.0) * r, rect.size), false, Color(1.0, 0.0, 0.0, 1.0))
				draw_texture_rect(tex, rect, false, Color(0.0, 1.0, 0.0, 1.0))
				x += side + DamageNumbers.PAD * 2


func _init() -> void:
	z_index = 1
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_2D
	multimesh.use_colors = true
	multimesh.use_custom_data = true
	multimesh.mesh = quad
	# Never cull: glyphs are written straight to the RenderingServer (same as
	# the bleed drops and EXP drops).
	multimesh.custom_aabb = AABB(Vector3(-50000, -50000, 0), Vector3(100000, 100000, 1))
	multimesh.instance_count = CAPACITY
	_rid = multimesh.get_rid()
	for i in CAPACITY:
		RenderingServer.multimesh_instance_set_transform_2d(_rid, i, EMPTY_TRANSFORM)
		RenderingServer.multimesh_instance_set_color(_rid, i, Color(0.0, 0.0, 0.0, 0.0))
		RenderingServer.multimesh_instance_set_custom_data(_rid, i, Color(0.0, 0.0, 0.0, 0.0))
	multimesh.visible_instance_count = -1
	_born.resize(CAPACITY)
	for i in GLYPHS.length():
		_glyph_index[GLYPHS[i]] = i
	var k: int = GLYPHS.length()
	for type in ICONS:
		_icon_index[type] = k
		k += 1
	_crit_index = k


static func icon_size(font_size: int) -> float:
	return roundf(font_size * ICON_SCALE)


func _ready() -> void:
	set_process(false)
	_build_atlas()


func _build_atlas() -> void:
	var sizes: Array[int] = [FONT_SIZE, CRIT_FONT_SIZE]
	var width: float = 0.0
	var rowTop: PackedFloat32Array = [0.0, 0.0]
	var rowHeight: PackedFloat32Array = [0.0, 0.0]
	var glyphCount: int = GLYPHS.length() + ICONS.size() + 1   # + CRIT_ICON
	var cellU := PackedFloat32Array()   # row-major: row * glyphCount + glyph
	var cellW := PackedFloat32Array()
	var top: float = 0.0
	for r in 2:
		var size: int = sizes[r]
		_ascent[r] = _font.get_ascent(size)
		rowTop[r] = top
		rowHeight[r] = _font.get_height(size) + PAD * 2
		var x: float = 0.0
		for c in GLYPHS:
			var adv: float = _font.get_char_size(c.unicode_at(0), size).x
			_advance[r].append(adv)
			cellU.append(x)
			cellW.append(adv + PAD * 2)
			x += adv + PAD * 2
		for icon in ICONS.size() + 1:
			var side: float = icon_size(size)
			_advance[r].append(side + ICON_GAP)
			cellU.append(x)
			cellW.append(side + PAD * 2)
			x += side + PAD * 2
		width = maxf(width, x)
		top += rowHeight[r]

	var viewport := SubViewport.new()
	viewport.size = Vector2i(ceili(width) + 2, ceili(top) + 2)
	viewport.transparent_bg = true
	viewport.disable_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	var drawer := AtlasDrawer.new()
	drawer.font = _font
	drawer.rows = [[FONT_SIZE, rowTop[0]], [CRIT_FONT_SIZE, rowTop[1]]]
	drawer.icons = ICONS.values() + [CRIT_ICON]
	drawer.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	viewport.add_child(drawer)
	add_child(viewport)
	texture = viewport.get_texture()

	_mat = ShaderMaterial.new()
	_mat.shader = preload("res://Shaders/damage_numbers.gdshader")
	_mat.set_shader_parameter(&"atlas_size", Vector2(viewport.size))
	_mat.set_shader_parameter(&"cell_u", cellU)
	_mat.set_shader_parameter(&"cell_w", cellW)
	_mat.set_shader_parameter(&"row_top", Vector2(rowTop[0], rowTop[1]))
	_mat.set_shader_parameter(&"row_height", Vector2(rowHeight[0], rowHeight[1]))
	_mat.set_shader_parameter(&"glyph_count", glyphCount)
	_mat.set_shader_parameter(&"rise", RISE)
	_mat.set_shader_parameter(&"fade_in", FADE_IN_TIME)
	_mat.set_shader_parameter(&"lifetime", LIFETIME)
	_mat.set_shader_parameter(&"clock_wrap", CLOCK_WRAP)
	_mat.set_shader_parameter(&"outline_color", OUTLINE_COLOR)
	material = _mat


func add(globalPos: Vector2, damage: float, damageType: int, isCrit: bool = false) -> void:
	var text: String = str(snapped(damage, 0.1))
	var row: int = 1 if isCrit else 0
	var color: Color = global.DAMAGE_TYPE_COLORS[damageType]
	# The text's top-left is at globalPos (as Labels placed it); each glyph's
	# cell starts PAD before and above its spot. A reaction's icon goes left
	# of the number, so the number stays where it would have been.
	var glyphs: Array = []
	var icon = _icon_index.get(damageType)
	if icon == null and isCrit:
		icon = _crit_index
	if icon != null:
		glyphs.append(icon)
	for c in text:
		var g = _glyph_index.get(c)
		if g != null:
			glyphs.append(g)
	var x: float = globalPos.x - (_advance[row][icon] if icon != null else 0.0)
	for g in glyphs:
		var slot: int = _next_slot
		_next_slot = (_next_slot + 1) % CAPACITY
		if _live == CAPACITY:   # full: this overwrites the oldest glyph still showing
			_oldest = (_oldest + 1) % CAPACITY
			_live -= 1
		_live += 1
		_born[slot] = _now
		RenderingServer.multimesh_instance_set_transform_2d(_rid, slot, Transform2D(0.0, Vector2(x - PAD, globalPos.y - PAD)))
		RenderingServer.multimesh_instance_set_color(_rid, slot, color)
		RenderingServer.multimesh_instance_set_custom_data(_rid, slot, Color(_clock, g, row, 1.0))
		x += _advance[row][g]
	set_process(true)


func _process(delta: float) -> void:
	_now += delta
	_clock = fmod(_clock + delta, CLOCK_WRAP)
	_mat.set_shader_parameter(&"now", _clock)
	# Clear expired glyphs, so the wrapping clock can never bring one back.
	while _live > 0 and _now - _born[_oldest] >= LIFETIME:
		RenderingServer.multimesh_instance_set_transform_2d(_rid, _oldest, EMPTY_TRANSFORM)
		_oldest = (_oldest + 1) % CAPACITY
		_live -= 1
	if _live == 0:
		set_process(false)
