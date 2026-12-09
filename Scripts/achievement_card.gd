extends Panel

## Emitted when the player taps CLAIM on a completed, unclaimed achievement.
signal claim_requested(achievement_id: String)

# Card fill per state (no borders): plain navy while in progress, tinted
# gold once it can be claimed, faintly cyan once claimed.
const TINT_DONE := Color(0.95, 0.8, 0.42, 0.14)
const TINT_CLAIMED := Color(0.62, 0.88, 0.95, 0.05)
const GOLD := Color(0.95, 0.8, 0.42, 1)
const CYAN := Color(0.62, 0.88, 0.95, 1)

@onready var _name_label: Label = $Margin/HBox/Info/NameLabel
@onready var _progress_bar: ProgressBar = $Margin/HBox/Info/ProgressRow/ProgressBar
@onready var _progress_label: Label = $Margin/HBox/Info/ProgressRow/ProgressLabel
@onready var _reward_amount: Label = $Margin/HBox/Reward/RewardVBox/RewardAmount
@onready var _type_badge: PanelContainer = $Margin/HBox/Info/ProgressRow/TypeBadge
@onready var _type_label: Label = $Margin/HBox/Info/ProgressRow/TypeBadge/TypeLabel
@onready var _claim_button: Panel = $Margin/HBox/ClaimButton
@onready var _claim_label: Label = $Margin/HBox/ClaimButton/ClaimLabel

var achievement_id: String = ""
var _current: int = 0
var _target: int = 1
var _claimed: bool = false

# Styles are made once and shared by every card (there are ~150 of them):
# one panel style per state (only the fill tint differs), claim button
# styles and the two type badges.
static var _style_panel_locked: StyleBoxFlat
static var _style_panel_done: StyleBoxFlat
static var _style_panel_claimed: StyleBoxFlat
static var _style_claim_disabled: StyleBoxFlat
static var _style_claim_ready: StyleBoxFlat
static var _style_claim_done: StyleBoxFlat
static var _style_badge_run: StyleBoxFlat
static var _style_badge_lifetime: StyleBoxFlat
const TINT_RUN := Color(0.95, 0.55, 0.35, 1)        # must happen inside one descend
const TINT_LIFETIME := Color(0.72, 0.6, 0.95, 1)    # adds up across descends


func _ready() -> void:
	if _style_panel_locked == null:
		var base: StyleBoxFlat = get_theme_stylebox("panel")
		_style_panel_locked = base
		_style_panel_done = _panel_style(base, TINT_DONE)
		_style_panel_claimed = _panel_style(base, TINT_CLAIMED)
		_style_claim_disabled = _make_claim_style(Color(CYAN, 0.08))
		_style_claim_ready = _make_claim_style(Color(GOLD, 0.32))
		_style_claim_done = _make_claim_style(Color(CYAN, 0.1))
		_style_badge_run = _badge_style(TINT_RUN)
		_style_badge_lifetime = _badge_style(TINT_LIFETIME)

	_claim_button.gui_input.connect(_on_claim_gui_input)


func setup(id: String, title: String, is_lifetime: bool, current: int, target: int, reward: int, claimed: bool) -> void:
	achievement_id = id
	_set_type_badge(is_lifetime)
	_target = maxi(target, 1)
	_current = clampi(current, 0, _target)
	_claimed = claimed

	_name_label.text = title
	_reward_amount.text = str(reward)
	_progress_bar.max_value = _target
	_progress_bar.value = _current
	_progress_label.text = "%d/%d" % [_current, _target]
	_refresh_state()


func is_completed() -> bool:
	return _current >= _target


## Where the reward amount is drawn (claimed Echoes fly from here).
func reward_center() -> Vector2:
	return _reward_amount.get_global_rect().get_center()


func set_claimed(claimed: bool) -> void:
	_claimed = claimed
	_refresh_state()


func _refresh_state() -> void:
	if _claimed:
		_claim_label.text = "CLAIMED"
		_claim_label.add_theme_color_override("font_color", Color(CYAN, 0.75))
		_claim_button.add_theme_stylebox_override("panel", _style_claim_done)
		add_theme_stylebox_override("panel", _style_panel_claimed)
		modulate = Color(1, 1, 1, 0.75)
	elif is_completed():
		_claim_label.text = "CLAIM"
		_claim_label.add_theme_color_override("font_color", Color(1.0, 0.9, 0.6, 1))
		_claim_button.add_theme_stylebox_override("panel", _style_claim_ready)
		add_theme_stylebox_override("panel", _style_panel_done)
		modulate = Color.WHITE
	else:
		_claim_label.text = "CLAIM"
		_claim_label.add_theme_color_override("font_color", Color(0.45, 0.58, 0.64, 0.8))
		_claim_button.add_theme_stylebox_override("panel", _style_claim_disabled)
		add_theme_stylebox_override("panel", _style_panel_locked)
		modulate = Color.WHITE


func _can_claim() -> bool:
	return is_completed() and not _claimed


func _on_claim_gui_input(event: InputEvent) -> void:
	if Tap.is_tap(_claim_button, event) and _can_claim():
		claim_requested.emit(achievement_id)


func _set_type_badge(is_lifetime: bool) -> void:
	_type_label.text = "LIFETIME" if is_lifetime else "RUN"
	_type_label.add_theme_color_override("font_color", TINT_LIFETIME if is_lifetime else TINT_RUN)
	_type_badge.add_theme_stylebox_override("panel", _style_badge_lifetime if is_lifetime else _style_badge_run)


## The base card with its fill tinted towards tint.rgb by tint.a.
static func _panel_style(base: StyleBoxFlat, tint: Color) -> StyleBoxFlat:
	var style: StyleBoxFlat = base.duplicate()
	var a: float = style.bg_color.a
	style.bg_color = style.bg_color.lerp(Color(tint, 1.0), tint.a)
	style.bg_color.a = a
	return style


static func _badge_style(tint: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(tint, 0.16)
	style.set_corner_radius_all(4)
	style.content_margin_left = 8
	style.content_margin_right = 8
	style.content_margin_top = 2
	style.content_margin_bottom = 2
	return style


static func _make_claim_style(bg: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.set_corner_radius_all(6)
	return style
