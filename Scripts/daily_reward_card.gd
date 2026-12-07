extends Control

## Daily Reward: today's reward on a 7-day calendar of tiles
## (daily_reward_track.gd) and a Claim button, which shows the time to the
## next reward once claimed. Opens by itself once a day from the Home screen,
## and any time from Echo's ship circling Umbra. When closed it shrinks into
## the ship, so the player learns where to find it.

const FLY_TIME: float = 0.5
const GOLD := Color(0.87, 0.73, 0.4)

@onready var _dim: ColorRect = $Dim
@onready var _dialog: PanelContainer = $Center/Dialog
@onready var _track: Control = $Center/Dialog/VBox/Track
@onready var _close_btn: Panel = $Center/Dialog/VBox/Header/CloseButton
@onready var _claim_btn: Panel = $Center/Dialog/VBox/ClaimButton
@onready var _claim_label: Label = $Center/Dialog/VBox/ClaimButton/Label

var _home: Node   # home.gd: its tap handler and the ship
var _closing := false
var _claim_style: StyleBoxFlat
var _claimed_style: StyleBoxFlat


func _ready() -> void:
	_home = $"../.."
	var on_tap: Callable = _home._check_if_touch_then_execute
	_close_btn.gui_input.connect(on_tap.bind(_close_btn, _close))
	_claim_btn.gui_input.connect(on_tap.bind(_claim_btn, _claim))
	_dim.gui_input.connect(_on_backdrop_input)
	_close_btn.draw.connect(_draw_close)
	# Gold while it waits; once claimed, dark with the countdown in muted text.
	_claim_style = _claim_btn.get_theme_stylebox("panel") as StyleBoxFlat
	_claimed_style = _claim_style.duplicate()
	_claimed_style.bg_color = Color(1, 1, 1, 0.06)

	# The countdown only needs minutes; one cheap tick a second while open.
	var timer := Timer.new()
	timer.wait_time = 1.0
	timer.autostart = true
	timer.timeout.connect(_refresh)
	add_child(timer)

	_refresh()
	_play_entrance()


func _refresh() -> void:
	var waiting: bool = MetaProgression.can_claim_daily_reward()
	var day: int = MetaProgression.daily_reward_day()
	_track.today = day
	_track.waiting = waiting
	_track.queue_redraw()
	if waiting:
		_claim_label.text = "Claim"
		_claim_label.add_theme_color_override("font_color", Color(0.1, 0.08, 0.04))
		_claim_label.add_theme_font_size_override("font_size", 26)
		_claim_btn.add_theme_stylebox_override("panel", _claim_style)
	else:
		var seconds: int = MetaProgression.seconds_until_echo_ad_reset()   # local midnight
		_claim_label.text = tr("Next reward in %dh %02dm") % [seconds / 3600, (seconds / 60) % 60]
		_claim_label.add_theme_color_override("font_color", Color(0.66, 0.7, 0.76))
		_claim_label.add_theme_font_size_override("font_size", 20)
		_claim_btn.add_theme_stylebox_override("panel", _claimed_style)


## The close button's cross.
func _draw_close() -> void:
	var c: Vector2 = _close_btn.size * 0.5
	var d: float = 9.0
	var color := Color(0.8, 0.84, 0.9, 0.9)
	_close_btn.draw_line(c + Vector2(-d, -d), c + Vector2(d, d), color, 2.5, true)
	_close_btn.draw_line(c + Vector2(-d, d), c + Vector2(d, -d), color, 2.5, true)


func _claim() -> void:
	if _closing:
		return
	var day: int = MetaProgression.daily_reward_day()
	var amount: int = MetaProgression.claim_daily_reward()
	if amount <= 0:
		return
	_home.collect_echoes(_track.tile_global_center(day), amount)
	_refresh()
	var tween := create_tween()
	tween.tween_property(_track, "pop", 1.0, 0.35).from(0.0)
	tween.parallel().tween_method(func(_v: float): _track.queue_redraw(), 0.0, 1.0, 0.35)


# --- Opening and closing ------------------------------------------------------

## The backdrop swallows every touch (so nothing behind reacts) and closes on a tap.
func _on_backdrop_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		accept_event()
	_home._check_if_touch_then_execute(event, _dim, _close)


## Shrinks and fades the card into Echo's ship (following it as it moves),
## which then gives a little flash.
func _close() -> void:
	if _closing:
		return
	_closing = true
	var start: Vector2 = _dialog.position + _dialog.size * 0.5
	_dialog.pivot_offset = _dialog.size * 0.5
	var tween := create_tween().set_parallel()
	tween.tween_property(_dim, "modulate:a", 0.0, FLY_TIME * 0.8)
	tween.tween_method(func(t: float):
		var target: Vector2 = _home.ship_position()
		var centre: Vector2 = start.lerp(target, t * t)               # speeding up into it
		var shrink: float = 1.0 - (1.0 - t) * (1.0 - t)                  # shrinking fast at first
		_dialog.position = centre - _dialog.size * 0.5
		_dialog.scale = Vector2.ONE * lerpf(1.0, 0.03, shrink)
		_dialog.modulate.a = 1.0 - smoothstep(0.5, 1.0, t)
	, 0.0, 1.0, FLY_TIME)
	await tween.finished
	_home.ship_received()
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
