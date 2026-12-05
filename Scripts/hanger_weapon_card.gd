class_name HangerWeaponCard
extends Control
## One weapon in the run HUD's hanger: ammo count (or reload progress), the
## weapon in a hexagon, and a highlight when it's the selected weapon.
## Drawn by weapon_card.gdshader; the weapon's accent color is taken from the
## pastel circle behind its hanger picture.

const STATE_TIME := 0.2
const FALLBACK_ACCENT := Color(0.62, 0.88, 0.95)

@onready var _visual: ColorRect = $Visual
@onready var _status: Label = $Status
@onready var ammoCountIndicator: Label = $AmmoIndicator
var _mat: ShaderMaterial
var displayingWeapon: Weapon = null
var _accent: Color = FALLBACK_ACCENT
var _selected: float = 0.0
var _selectTween: Tween
var _isSelected: bool = false


func _ready() -> void:
	_mat = _visual.material
	_mat.set_shader_parameter("rect_size", size)
	_mat.set_shader_parameter("selected", _selected)
	get_parent().set_hanger_on_screen_pivot_center_right(1.0, 0.3)


func set_weapon_ref(ref: Weapon) -> void:
	displayingWeapon = ref


func set_avatar(avatarTexture: Texture) -> void:
	_mat.set_shader_parameter("icon_tex", avatarTexture)
	_accent = _accent_from(avatarTexture)
	_mat.set_shader_parameter("accent", _accent)
	if _isSelected:
		_share_accent()


func switch_state_reload() -> void:
	_status.text = "RELOAD"
	ammoCountIndicator.modulate.a = 0.35
	_mat.set_shader_parameter("reloading", 1.0)
	_mat.set_shader_parameter("bar_value", 0.0)


func switch_state_ammo() -> void:
	_status.text = "AMMO"
	ammoCountIndicator.modulate.a = 1.0
	_mat.set_shader_parameter("reloading", 0.0)


func set_ammo_count(count: int) -> void:
	ammoCountIndicator.text = str(count)
	var maxAmmo: int = displayingWeapon.stats.maxAmmo if displayingWeapon else 0
	_mat.set_shader_parameter("bar_value", float(count) / maxAmmo if maxAmmo > 0 else 1.0)


## Charged Magazine: electricity crackles over the ammo number as rounds come
## back, the number flashes electric blue and pops, and "+N" floats off it.
## The overlay exists only while it plays (one small additive quad).
const CHARGE_SHADER: Shader = preload("res://Shaders/ammo_charge.gdshader")
const CHARGE_TIME: float = 0.5
const CHARGE_TINT: Color = Color(0.62, 0.85, 1.6)   # above 1: glows on the light number
var _chargeOverlay: ColorRect = null
var _chargeTween: Tween = null

func play_charge(added: int) -> void:
	if _chargeTween:
		_chargeTween.kill()
	if not is_instance_valid(_chargeOverlay):
		_chargeOverlay = ColorRect.new()
		_chargeOverlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var mat := ShaderMaterial.new()
		mat.shader = CHARGE_SHADER
		_chargeOverlay.material = mat
		add_child(_chargeOverlay)
	# Over the number (right-aligned in its label), a little past it each side.
	var font: Font = ammoCountIndicator.get_theme_font(&"font")
	var fsize: int = ammoCountIndicator.get_theme_font_size(&"font_size")
	var textWidth: float = font.get_string_size(ammoCountIndicator.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x
	var labelRect := Rect2(ammoCountIndicator.position, ammoCountIndicator.size)
	# Stops short on the right, where the weapon's hexagon starts.
	var r := Rect2(labelRect.end.x - textWidth - 22.0, labelRect.position.y - 6.0, textWidth + 30.0, labelRect.size.y + 12.0)
	_chargeOverlay.position = r.position
	_chargeOverlay.size = r.size
	var mat: ShaderMaterial = _chargeOverlay.material
	mat.set_shader_parameter("rect_size", r.size)
	mat.set_shader_parameter("seed", randf() * 100.0)

	ammoCountIndicator.pivot_offset = Vector2(labelRect.size.x - textWidth * 0.5, labelRect.size.y * 0.5)
	_chargeTween = create_tween().set_parallel()
	_chargeTween.tween_method(func(v: float): mat.set_shader_parameter("progress", v), 0.0, 1.0, CHARGE_TIME)
	_chargeTween.tween_property(ammoCountIndicator, "self_modulate", Color.WHITE, CHARGE_TIME * 0.8) 			.from(CHARGE_TINT).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	_chargeTween.tween_property(ammoCountIndicator, "scale", Vector2.ONE, 0.3) 			.from(Vector2(1.28, 1.28)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_chargeTween.chain().tween_callback(_chargeOverlay.queue_free)

	# "+N" rising off the number.
	var plus := Label.new()
	plus.text = "+%d" % added
	plus.add_theme_font_override(&"font", font)
	plus.add_theme_font_size_override(&"font_size", 16)
	plus.add_theme_color_override(&"font_color", Color(0.75, 0.9, 1.0))
	plus.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(plus)
	var start := Vector2(labelRect.end.x - textWidth - 6.0, labelRect.position.y + 2.0) - Vector2(plus.get_minimum_size().x, 0.0)
	plus.position = start
	var rise := create_tween().set_parallel()
	rise.tween_property(plus, "position:y", start.y - 18.0, 0.6).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	rise.tween_property(plus, "modulate:a", 0.0, 0.35).set_delay(0.25)
	rise.chain().tween_callback(plus.queue_free)


func set_reload_bar_values(val: float, maxVal: float) -> void:
	_mat.set_shader_parameter("bar_value", clampf(val / maxVal, 0.0, 1.0) if maxVal > 0.0 else 0.0)


func switch_state_selected() -> void:
	_isSelected = true
	_animate_selected(1.0)
	_share_accent()


func switch_state_deselected() -> void:
	_isSelected = false
	_animate_selected(0.0)


## The fire button takes the selected weapon's color.
func _share_accent() -> void:
	if global.ON_RUN_HUD:
		global.ON_RUN_HUD.set_fire_accent(_accent)


func _animate_selected(target: float) -> void:
	if _selectTween:
		_selectTween.kill()
	_selectTween = create_tween()
	_selectTween.tween_method(func(v: float):
		_selected = v
		_mat.set_shader_parameter("selected", v)
		_status.modulate.a = 0.6 + 0.4 * v
	, _selected, target, STATE_TIME)


## The hanger pictures are weapons on a pastel circle; that circle's color
## becomes the weapon's accent. Read once, when the card is set up.
func _accent_from(tex: Texture) -> Color:
	var img: Image = tex.get_image() if tex else null
	if img == null:
		return FALLBACK_ACCENT
	if img.is_compressed():
		img.decompress()
	var c: Color = img.get_pixel(int(img.get_width() * 0.5), int(img.get_height() * 0.12))
	if c.a < 0.5:
		return FALLBACK_ACCENT
	# The circles are soft pastels; push the saturation so the glow reads.
	return Color.from_hsv(c.h, clampf(c.s * 2.2, 0.35, 0.75), clampf(c.v * 1.05, 0.8, 1.0))


func _on_touch_screen_button_released() -> void:
	global.PLAYERS_WEAPON_SYSTEM.select_weapon(displayingWeapon)
