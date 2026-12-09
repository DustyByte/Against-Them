extends Control

## Pops up from the Home screen's Echoes notch: every way to gather Echoes as a
## column in one row, which scrolls sideways once there are more than fit.
## To add a way, make an EchoOffer scene and list it in OFFERS.

const OFFERS: Array[PackedScene] = [
	preload("res://Scenes/HUD/EchoOffers/ad_offer.tscn"),
	preload("res://Scenes/HUD/EchoOffers/account_offer.tscn"),
	preload("res://Scenes/HUD/EchoOffers/discord_offer.tscn"),
]
## Every column is this wide; the row shows two before it scrolls.
const COLUMN_WIDTH: float = 516.0
const VISIBLE_COLUMNS: int = 2
const DIVIDER_COLOR := Color(1, 1, 1, 0.08)

@onready var _dim: ColorRect = $Dim
@onready var _dialog: PanelContainer = $Center/Dialog
@onready var _owned_value: Label = $Center/Dialog/VBox/Owned/OwnedValue
@onready var _scroll: ScrollContainer = $Center/Dialog/VBox/Scroll
@onready var _row: HBoxContainer = $Center/Dialog/VBox/Scroll/Pad/Row
@onready var _close_btn: Panel = $Center/Dialog/VBox/Header/CloseButton

var _on_tap: Callable   # home.gd's tap handler: plays the menu sound, then runs the action
var _offers: Array[EchoOffer] = []
var _closing := false


func _ready() -> void:
	_on_tap = home()._check_if_touch_then_execute
	_build_row()
	_style_scroll_bar()
	connect_tap(_close_btn, _close)
	_close_btn.draw.connect(_draw_close)
	_dim.gui_input.connect(_on_backdrop_input)
	MetaProgression.echoes_changed.connect(_on_echoes_changed)
	_owned_value.text = str(MetaProgression.echoes)
	_play_entrance()


## One column per offer, a thin divider between neighbours.
func _build_row() -> void:
	var gap: int = _row.get_theme_constant(&"separation")
	var divider := StyleBoxFlat.new()
	divider.bg_color = DIVIDER_COLOR
	var columns: int = mini(OFFERS.size(), VISIBLE_COLUMNS)
	_scroll.custom_minimum_size.x = columns * COLUMN_WIDTH + (columns - 1) * (gap * 2 + 1)
	for scene: PackedScene in OFFERS:
		if not _offers.is_empty():
			var split := Panel.new()
			split.custom_minimum_size = Vector2(1, 0)
			split.mouse_filter = Control.MOUSE_FILTER_IGNORE
			split.add_theme_stylebox_override(&"panel", divider)
			_row.add_child(split)
		var offer: EchoOffer = scene.instantiate()
		offer.card = self
		offer.custom_minimum_size.x = COLUMN_WIDTH
		_row.add_child(offer)
		_offers.append(offer)


## A thin pale bar in place of the default grey one (it only shows once the
## row is wider than the card).
func _style_scroll_bar() -> void:
	var bar: HScrollBar = _scroll.get_h_scroll_bar()
	var track := StyleBoxFlat.new()
	track.bg_color = Color(DIVIDER_COLOR, 0.08)
	track.content_margin_top = 2
	track.content_margin_bottom = 2
	track.set_corner_radius_all(2)
	var grabber := track.duplicate()
	grabber.bg_color = Color(DIVIDER_COLOR, 0.5)
	bar.add_theme_stylebox_override(&"scroll", track)
	bar.add_theme_stylebox_override(&"scroll_focus", track)
	for state: StringName in [&"grabber", &"grabber_highlight", &"grabber_pressed"]:
		bar.add_theme_stylebox_override(state, grabber)


# --- For the offers -------------------------------------------------------------

func home() -> Node:
	return $"../.."   # the card always opens on the Home screen


## Taps on `button` run `action` (with the menu sound). Buttons let drags
## through, so the row can be scrolled from anywhere on it.
func connect_tap(button: Control, action: Callable) -> void:
	button.mouse_filter = Control.MOUSE_FILTER_PASS
	button.gui_input.connect(_on_tap.bind(button, action))


func pulse_owned() -> void:
	_owned_value.pivot_offset = _owned_value.size * 0.5
	var tween := create_tween()
	tween.tween_property(_owned_value, "scale", Vector2(1.35, 1.35), 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(_owned_value, "scale", Vector2.ONE, 0.25)


func _on_echoes_changed(total: int) -> void:
	_owned_value.text = str(total)


# --- Closing -----------------------------------------------------------------

## The × in the header's round button (as on the Daily Reward card).
func _draw_close() -> void:
	var c: Vector2 = _close_btn.size * 0.5
	var d: float = 9.0
	var color := Color(0.8, 0.84, 0.9, 0.9)
	_close_btn.draw_line(c + Vector2(-d, -d), c + Vector2(d, d), color, 2.5, true)
	_close_btn.draw_line(c + Vector2(-d, d), c + Vector2(d, -d), color, 2.5, true)


## The backdrop swallows every touch (so nothing behind reacts) and closes on a tap.
func _on_backdrop_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		accept_event()
	_on_tap.call(event, _dim, _close)


func _close() -> void:
	if _closing:
		return
	for offer: EchoOffer in _offers:
		if offer.is_busy():
			return
	_closing = true
	var tween := create_tween().set_parallel()
	tween.tween_property(self, "modulate:a", 0.0, 0.14)
	tween.tween_property(_dialog, "scale", Vector2(0.97, 0.97), 0.14)
	await tween.finished
	queue_free()


func _play_entrance() -> void:
	_dim.modulate.a = 0.0
	_dialog.modulate.a = 0.0
	await get_tree().process_frame   # let the panel lay out first
	_dialog.pivot_offset = _dialog.size * 0.5
	_dialog.scale = Vector2(0.96, 0.96)
	var tween := create_tween().set_parallel()
	tween.tween_property(_dim, "modulate:a", 1.0, 0.2)
	tween.tween_property(_dialog, "modulate:a", 1.0, 0.18)
	tween.tween_property(_dialog, "scale", Vector2.ONE, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
