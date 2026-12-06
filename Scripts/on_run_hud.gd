extends Control

signal optionChosen

@onready var expBar: ProgressBar = $ProgressBar
@onready var fireButton: TextureButton = $FireButton
@onready var pauseButtonPanel: Panel =  $PauseButtonMarginContainer/Panel
@onready var _runTimer: Label = $RunTimer
@onready var _fireCenter: Control = $Control
@onready var _fireMat: ShaderMaterial = $Control/FireVisual.material
var _firePressTween: Tween
var _firePressed: float = 0.0     # current "pushed in" amount, mirrored to the shader
var _fireRippleTween: Tween

## Fire stick. A tap shoots once, right away, as a button. Dragging the knob
## aims by hand (the weapon and Echo point where it is pushed); pulled past the
## ring it keeps shooting at the weapon's own rate. Letting go returns to auto
## aim. Its look is fire_button.gdshader.
const FIRE_TOUCH_RADIUS: float = 86.0   # where a touch picks it up (as the old button)
const FIRE_RING_RADIUS: float = 82.0    # the ring (the shader's radius); past it = firing
## While aiming the ring widens by this share (the shader's aim_grow), giving
## the knob more room before it fires.
const FIRE_AIM_RING_GROW: float = 0.35
const FIRE_AIM_DEADZONE: float = 14.0   # drag this far before it aims instead of tapping
var _fireFinger: int = -1
var _fireAiming: bool = false
var _fireShooting: bool = false
var _fireAimTween: Tween
var _fireAim: float = 0.0               # current aim look, mirrored to the shader
var _fireShootTween: Tween
var _fireShootLook: float = 0.0
## Run clock under the EXP bar: counts down to the finish in Standard and
## Quickplay, counts up in Endless. Its text changes only once a second.
const TIMER_WARN_SECONDS: int = 60   # countdown turns amber for the last minute
const TIMER_COLOR: Color = Color(0.9, 0.95, 1, 0.95)
const TIMER_WARN_COLOR: Color = Color(0.95, 0.72, 0.35, 1)
var _timerShown: int = -1
var optionCardBluePrint: PackedScene = preload("res://Scenes/HUD/option_card.tscn")
var pauseMenu: Control = null
var activeOptionDisplay: OptionDisplay = null
var pendingOptionChoices: Array = []

## Played when a level-up choice opens ("overclock": a servo whirr, a glitch,
## a lock-in click over a dark chord). Its own player keeps running while the
## game is paused for the choice.
const LEVEL_UP_SOUND: AudioStream = preload("res://Assets/SFX/LevelUp.wav")
const LEVEL_UP_VOLUME_DB: float = -4.0
var _levelUpPlayer: AudioStreamPlayer = null


func _play_level_up_sound() -> void:
	if not global.SFX_TYPES_PERM["game_world"]:
		return
	if _levelUpPlayer == null:
		_levelUpPlayer = AudioStreamPlayer.new()
		_levelUpPlayer.stream = LEVEL_UP_SOUND
		_levelUpPlayer.volume_db = LEVEL_UP_VOLUME_DB
		_levelUpPlayer.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(_levelUpPlayer)
	_levelUpPlayer.play()


func show_options(options: Array[Option]) -> void:
	if activeOptionDisplay != null:
		pendingOptionChoices.append(options)
		return
	
	get_tree().paused = true
	_play_level_up_sound()
	
	var optionDisplay: OptionDisplay = load("res://Scenes/HUD/option_display.tscn").instantiate()
	activeOptionDisplay = optionDisplay
	optionDisplay.on_select = send_selection_signal
	add_sibling(optionDisplay)
	optionDisplay.present_options(options)


func send_selection_signal(option: Option) -> void:
	optionChosen.emit(option)
	
	if activeOptionDisplay != null and is_instance_valid(activeOptionDisplay):
		activeOptionDisplay.queue_free()
	activeOptionDisplay = null
	
	if pendingOptionChoices.is_empty():
		get_tree().paused = false
		return
	
	var nextOptions: Array[Option] = pendingOptionChoices.pop_front()
	show_options(nextOptions)


func _ready() -> void:
	global.ON_RUN_HUD = self
	add_child(preload("res://Scripts/utility_tray.gd").new())   # Nova Charges etc., bottom right
	
	# Fire stick look (fire_button.gdshader); touches are handled in _input.
	_fireMat.set_shader_parameter("rect_size", $Control/FireVisual.size)
	
	var pauseButtonMinSize: Vector2 = Vector2.ONE * get_viewport_rect().size.y * 0.13
	pauseButtonPanel.custom_minimum_size = pauseButtonMinSize
	pauseButtonPanel.gui_input.connect(func(event: InputEvent):
		if event is InputEventScreenTouch and event.is_pressed():
			pauseMenu = preload("res://Scenes/HUD/pause_menu.tscn").instantiate()
			add_child(pauseMenu)
			get_tree().paused = true
	)


## Tints the fire button with the selected weapon's accent.
func set_fire_accent(color: Color) -> void:
	_fireMat.set_shader_parameter("accent", color)


# --- Fire stick ----------------------------------------------------------------

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			if _fireFinger == -1 and not get_tree().paused 					and event.position.distance_to(_fire_center()) <= FIRE_TOUCH_RADIUS:
				_fireFinger = event.index
				_on_fire_pressed()
				global.PLAYERS_WEAPON_SYSTEM.shoot()   # a tap shoots right away, as before
		elif event.index == _fireFinger:
			_end_fire_stick()
	elif event is InputEventScreenDrag and event.index == _fireFinger:
		if get_tree().paused:
			_end_fire_stick()   # a choice screen opened mid-drag
			return
		var offset: Vector2 = event.position - _fire_center()
		var dist: float = offset.length()
		if not _fireAiming and dist < FIRE_AIM_DEADZONE:
			return
		if not _fireAiming:
			_fireAiming = true
			_tween_fire_aim(1.0, 0.12)
		var direction: Vector2 = offset / dist
		global.PLAYERS_WEAPON_SYSTEM.set_manual_aim(direction)
		var ring: float = FIRE_RING_RADIUS * (1.0 + FIRE_AIM_RING_GROW)
		_fireMat.set_shader_parameter("knob_offset", direction * minf(dist, ring))
		_fireMat.set_shader_parameter("bullet_angle", direction.angle() + PI * 0.5)
		_set_fire_shooting(dist > ring)


func _process(_delta: float) -> void:
	_update_run_timer()
	# Pulled past the ring: shoot whenever the weapon is ready (cooldown and
	# reloading are the weapon's own; shoot() reloads an empty magazine).
	if not _fireShooting or get_tree().paused:
		return
	var weaponSystem = global.PLAYERS_WEAPON_SYSTEM
	var w: Weapon = weaponSystem.weapon
	if w.cdRemainig or w.isReloading:
		return
	_fire_ripple()
	weaponSystem.shoot()


func _update_run_timer() -> void:
	var world = global.WORLD
	if world == null:
		return
	var goal: float = world.survivalGoal
	var seconds: int
	if goal > 0.0:
		seconds = ceili(maxf(goal - world.elapsedTime, 0.0))
	else:
		seconds = int(world.elapsedTime)
	if seconds == _timerShown:
		return
	_timerShown = seconds
	_runTimer.text = "%02d:%02d" % [seconds / 60, seconds % 60]
	var warn: bool = goal > 0.0 and seconds <= TIMER_WARN_SECONDS
	_runTimer.add_theme_color_override(&"font_color", TIMER_WARN_COLOR if warn else TIMER_COLOR)


func _fire_center() -> Vector2:
	return _fireCenter.global_position


func _end_fire_stick() -> void:
	_fireFinger = -1
	_on_fire_released()
	_set_fire_shooting(false)
	if _fireAiming:
		_fireAiming = false
		_tween_fire_aim(0.0, 0.18)   # the knob eases back into the button
		global.PLAYERS_WEAPON_SYSTEM.clear_manual_aim()


func _set_fire_shooting(on: bool) -> void:
	if on == _fireShooting:
		return
	_fireShooting = on
	if _fireShootTween:
		_fireShootTween.kill()
	_fireShootTween = create_tween()
	_fireShootTween.tween_method(func(v: float):
		_fireShootLook = v
		_fireMat.set_shader_parameter("firing", v)
	, _fireShootLook, 1.0 if on else 0.0, 0.08 if on else 0.2)


func _tween_fire_aim(target: float, duration: float) -> void:
	if _fireAimTween:
		_fireAimTween.kill()
	_fireAimTween = create_tween()
	_fireAimTween.tween_method(func(v: float):
		_fireAim = v
		_fireMat.set_shader_parameter("aim", v)
	, _fireAim, target, duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _on_fire_pressed() -> void:
	_tween_fire_pressed(1.0, 0.06)
	_fire_ripple()


## Flash and ripple: on a press, and on every shot while the stick is firing.
func _fire_ripple() -> void:
	if _fireRippleTween:
		_fireRippleTween.kill()
	_fireRippleTween = create_tween()
	_fireRippleTween.tween_method(func(v: float): _fireMat.set_shader_parameter("ripple", v),
		0.0, 1.0, 0.45).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)


func _on_fire_released() -> void:
	_tween_fire_pressed(0.0, 0.18)


func _tween_fire_pressed(target: float, duration: float) -> void:
	if _firePressTween:
		_firePressTween.kill()
	_firePressTween = create_tween()
	_firePressTween.tween_method(func(v: float):
		_firePressed = v
		_fireMat.set_shader_parameter("pressed", v)
	, _firePressed, target, duration)
