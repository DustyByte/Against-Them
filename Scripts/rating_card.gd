extends Control

## Opens once on the Home screen after a few finished descends
## (MetaProgression.should_show_rating_prompt) and asks for a rating on Google
## Play. Not rewarded: Play policy forbids paying for ratings or reviews.

const STORE_APP_URL: String = "market://details?id=com.against_them"
const STORE_WEB_URL: String = "https://play.google.com/store/apps/details?id=com.against_them"

@onready var _dim: ColorRect = $Dim
@onready var _dialog: PanelContainer = $Center/Dialog
@onready var _later_btn: Panel = $Center/Dialog/VBox/Buttons/LaterButton
@onready var _rate_btn: Panel = $Center/Dialog/VBox/Buttons/RateButton

var _on_tap: Callable   # home.gd's tap handler: plays the menu sound, then runs the action
var _closing := false


func _ready() -> void:
	_on_tap = $"../.."._check_if_touch_then_execute
	_later_btn.gui_input.connect(_on_tap.bind(_later_btn, _close))
	_rate_btn.gui_input.connect(_on_tap.bind(_rate_btn, _rate))
	_dim.gui_input.connect(_on_backdrop_input)
	_play_entrance()


## Opens the game's Play Store page: the Play Store app on Android, the web
## page anywhere else (or if the app can't be opened).
func _rate() -> void:
	if OS.get_name() != "Android" or OS.shell_open(STORE_APP_URL) != OK:
		OS.shell_open(STORE_WEB_URL)
	_close()


## The backdrop swallows every touch (so nothing behind reacts) and closes on a tap.
func _on_backdrop_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		accept_event()
	_on_tap.call(event, _dim, _close)


func _close() -> void:
	if _closing:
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
