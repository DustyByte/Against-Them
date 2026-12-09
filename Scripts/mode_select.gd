extends Control

## Descend screen: a full screen opened from Home (like Shop), with
## the planet still in view on the right. Tabs across the top pick the mode;
## below them the mode's rules, then the two weapons to carry (any two the
## player owns; saved as InventoryManager.equipped_weapons). Home owns the descend animation; this screen only reports the choice
## (modeSelected) or that the player backed out (returnPressed).

signal returnPressed
signal modeSelected(mode: int)

const INTRO_SLIDE: float = 24.0
const INTRO_STAGGER: float = 0.06
const WeaponData = preload("res://Scripts/weapon_data.gd")
const CHIP_HEIGHT: float = 72.0
const CHIP_ICON: float = 52.0

## Per-mode look and copy: Quickplay green, Standard amber, Endless red, Waveless deep blood red. Built at runtime: the enum lives on an autoload.
var _modes: Dictionary = {
	global.GAME_MODE.QUICKPLAY: {
		"color": Color(0.56, 0.9, 0.62),
		"stat": "07:00  ·  2X EXP",
		"bullets": [
			"Survive 7 minutes to finish the match.",
			"All EXP gained is doubled.",
			"Results are not ranked on the leaderboard.",
		],
	},
	global.GAME_MODE.STANDARD: {
		"color": Color(0.87, 0.73, 0.4),
		"stat": "15:00",
		"bullets": [
			"Survive 15 minutes to complete the descent.",
			"The full experience at a steady pace.",
			"Results are not ranked on the leaderboard.",
		],
	},
	global.GAME_MODE.ENDLESS: {
		"color": Color(0.95, 0.42, 0.4),
		"stat": "NO LIMIT",
		"bullets": [
			"No finish line. The waves never stop.",
			"Push for more kills, more waves and longer survival.",
			"Ranked: your descend is submitted to the leaderboard.",
		],
	},
	global.GAME_MODE.WAVELESS: {
		"color": Color(0.62, 0.04, 0.07),
		"stat": "NO WAVES",
		"bullets": [
			"No waves, no breaks. They never stop coming.",
			"The horde grows thicker and stronger the longer you last.",
			"Ranked: your survival time is submitted to the Waveless leaderboard.",
		],
	},
}

@onready var _column: VBoxContainer = $Column
@onready var _tabs: Dictionary = {
	global.GAME_MODE.QUICKPLAY: $Column/Tabs/Quickplay,
	global.GAME_MODE.STANDARD: $Column/Tabs/Standard,
	global.GAME_MODE.ENDLESS: $Column/Tabs/Endless,
	global.GAME_MODE.WAVELESS: $Column/Tabs/Waveless,
}
@onready var _info: VBoxContainer = $Column/Info
@onready var _name: Label = $Column/Info/Head/Name
@onready var _stat: Label = $Column/Info/Head/Stat
@onready var _bullets: VBoxContainer = $Column/Info/Bullets
@onready var _loadout_row: HBoxContainer = $Column/Loadout/Row
@onready var _pick_label: Label = $Column/Loadout/Head/Pick
@onready var _back: Panel = $Column/Actions/Back
@onready var _confirm: Panel = $Column/Actions/Confirm

var _selected: int = -1
var _chosen: bool = false
## Styles and label settings are made once and swapped on selection: no
## per-frame cost.
var _tab_idle: StyleBoxFlat
var _tab_on: Dictionary = {}
var _confirm_style: StyleBoxFlat
var _stat_settings: LabelSettings
var _pick_settings: LabelSettings
## Weapon chips by id, and the picked two in hanger order.
var _chips: Dictionary = {}
var _loadout: Array[String] = []
var _chip_idle: StyleBoxFlat
var _chip_on: StyleBoxFlat


func _ready() -> void:
	_build_styles()
	_build_loadout()
	for mode: int in _tabs:
		_wire(_tabs[mode], _select.bind(mode))
	_wire(_back, func():
		_play_sfx()
		returnPressed.emit()
	)
	_wire(_confirm, _on_confirm)
	# Reopen on the mode used last time this session.
	_select(global.gameMode, false)
	_play_intro()


func _build_styles() -> void:
	_tab_idle = StyleBoxFlat.new()
	_tab_idle.bg_color = Color(0, 0, 0, 0)
	_tab_idle.border_width_bottom = 1
	_tab_idle.border_color = Color(1, 1, 1, 0.14)
	for mode: int in _modes:
		var c: Color = _modes[mode]["color"]
		var s := StyleBoxFlat.new()
		s.bg_color = Color(c, 0.09)
		s.border_width_bottom = 3
		s.border_color = Color(c, 0.9)
		_tab_on[mode] = s
	_confirm_style = (_confirm.get_theme_stylebox(&"panel") as StyleBoxFlat).duplicate()
	_confirm.add_theme_stylebox_override(&"panel", _confirm_style)
	_stat_settings = _stat.label_settings.duplicate()
	_stat.label_settings = _stat_settings
	_pick_settings = _pick_label.label_settings.duplicate()
	_pick_settings.font_size = 15
	_pick_label.label_settings = _pick_settings
	_chip_idle = StyleBoxFlat.new()
	_chip_idle.bg_color = Color(1, 1, 1, 0.04)
	_chip_idle.set_corner_radius_all(8)
	_chip_on = StyleBoxFlat.new()
	_chip_on.set_corner_radius_all(8)
	_chip_on.border_width_bottom = 3


func _select(mode: int, with_sound: bool = true) -> void:
	if mode == _selected:
		return
	if with_sound:
		_play_sfx()
	_selected = mode
	var data: Dictionary = _modes[mode]
	var c: Color = data["color"]
	for m: int in _tabs:
		var tab: Panel = _tabs[m]
		var on: bool = m == mode
		tab.add_theme_stylebox_override(&"panel", _tab_on[m] if on else _tab_idle)
		tab.get_node(^"Label").modulate.a = 1.0 if on else 0.5

	_name.text = _tabs[mode].get_node(^"Label").text
	_stat.text = data["stat"]
	_stat_settings.font_color = c
	var lines: Array = data["bullets"]
	for i in _bullets.get_child_count():
		var row: Control = _bullets.get_child(i)
		row.visible = i < lines.size()
		if row.visible:
			row.get_node(^"Mark/Dot").color = c   # the dash before each line
			row.get_node(^"Text").text = lines[i]

	_confirm_style.bg_color = Color(c, 0.1)
	_confirm_style.border_color = Color(c, 0.5)
	_chip_on.bg_color = Color(c, 0.1)
	_chip_on.border_color = Color(c, 0.9)
	_pick_settings.font_color = Color(c, 0.8)
	_refresh_loadout()

	if with_sound:
		_info.modulate.a = 0.0
		create_tween().tween_property(_info, "modulate:a", 1.0, 0.2)


# --- Weapons ------------------------------------------------------------------

## One chip per owned weapon: its round hanger icon and name.
func _build_loadout() -> void:
	_loadout = InventoryManager.equipped_weapons.duplicate()
	var font: FontVariation = _pick_label.label_settings.font
	for weapon: Dictionary in WeaponData.WEAPONS:
		var id: String = weapon["id"]
		if not InventoryManager.owns_weapon(id):
			continue
		var chip := Panel.new()
		chip.custom_minimum_size = Vector2(0, CHIP_HEIGHT)
		chip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var highlight := ColorRect.new()
		highlight.name = "Highlight"
		highlight.color = Color(0.62, 0.88, 0.95, 0)
		highlight.mouse_filter = Control.MOUSE_FILTER_IGNORE
		highlight.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		chip.add_child(highlight)
		var box := HBoxContainer.new()
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_theme_constant_override(&"separation", 12)
		box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		box.offset_left = 10
		box.offset_right = -12
		chip.add_child(box)
		var icon := TextureRect.new()
		icon.name = "Icon"
		icon.texture = load(weapon["icon"])
		icon.custom_minimum_size = Vector2(CHIP_ICON, CHIP_ICON)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(icon)
		var label := Label.new()
		label.name = "Name"
		label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		label.text = String(weapon["name"]).to_upper()
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.clip_text = true
		label.add_theme_font_override(&"font", font)
		label.add_theme_font_size_override(&"font_size", 17)
		box.add_child(label)
		var slot := Label.new()   # 1 or 2: its place in the hanger
		slot.name = "Slot"
		slot.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		slot.add_theme_font_override(&"font", font)
		slot.add_theme_font_size_override(&"font_size", 17)
		box.add_child(slot)
		_loadout_row.add_child(chip)
		_chips[id] = chip
		_wire(chip, _toggle_weapon.bind(id))


## Picking a third weapon drops the one picked longest ago. A picked weapon
## stays picked (there are always two).
func _toggle_weapon(id: String) -> void:
	if id in _loadout:
		return
	_play_sfx()
	_loadout.pop_front()
	_loadout.append(id)
	InventoryManager.equip_weapons(_loadout)
	_refresh_loadout()


func _refresh_loadout() -> void:
	if _chip_on == null:
		return
	var c: Color = _modes[_selected]["color"] if _selected in _modes else Color(0.62, 0.88, 0.95)
	for id: String in _chips:
		var chip: Panel = _chips[id]
		var at: int = _loadout.find(id)
		var on: bool = at >= 0
		chip.add_theme_stylebox_override(&"panel", _chip_on if on else _chip_idle)
		var box: Control = chip.get_child(1)
		box.get_node(^"Icon").modulate.a = 1.0 if on else 0.45
		var label: Label = box.get_node(^"Name")
		label.add_theme_color_override(&"font_color", Color(0.9, 0.97, 1, 1) if on else Color(0.72, 0.8, 0.88, 0.55))
		var slot: Label = box.get_node(^"Slot")
		slot.text = str(at + 1) if on else ""
		slot.add_theme_color_override(&"font_color", c)


func _on_confirm() -> void:
	_chosen = true
	modeSelected.emit(_selected)


## Taps register on release; finger-down shows a faint highlight.
func _wire(button: Control, action: Callable) -> void:
	var highlight: ColorRect = button.get_node(^"Highlight")
	button.gui_input.connect(func(event: InputEvent):
		if _chosen:
			return
		var was_held := Tap.is_held(button)
		if Tap.is_tap(button, event):
			highlight.color.a = 0.2
			create_tween().tween_property(highlight, "color:a", 0.0, 0.35).set_trans(Tween.TRANS_SINE)
			action.call()
		elif Tap.is_held(button) and not was_held:
			highlight.color.a = 0.1
		elif was_held and not Tap.is_held(button):
			highlight.color.a = 0.0
	)


## Home owns the UI click sound; Confirm gets its sound from Home's handler.
func _play_sfx() -> void:
	var home := get_tree().current_scene
	if home and home.has_method(&"play_ui_sfx"):
		home.play_ui_sfx()


## Same entrance as the Home menu: items fade in one by one, sliding from the left.
func _play_intro() -> void:
	await get_tree().process_frame   # let the column lay out first
	var delay: float = 0.0
	for item: Control in _column.get_children():
		var target_x: float = item.position.x
		item.modulate.a = 0.0
		item.position.x = target_x - INTRO_SLIDE
		var tween := create_tween().set_parallel()
		tween.tween_property(item, "modulate:a", 1.0, 0.4).set_delay(delay)
		tween.tween_property(item, "position:x", target_x, 0.5).set_delay(delay) \
				.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		delay += INTRO_STAGGER
