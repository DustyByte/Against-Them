extends Node2D
## Echo's HP readout: a glass bulb lit like Echo's eye (hp_orb.gdshader).
## As HP drops the light dims and cracks spread across the glass; it flickers
## when HP runs low, flashes on hits, and shatters with its light out at 0 HP
## (a revive restores it).
## Idle bulbs cost nothing on the CPU: _process only runs while the flash,
## flicker strength, shatter or level is changing, and shader values are only
## sent then. (The flicker itself runs on the shader's own clock.)

const DANGER_BELOW := 0.3        # HP ratio where the flicker starts
const LEVEL_TIME := 0.35
const SHATTER_TIME := 0.45

@export_range(0.0, 1.0, 0.001) var screenPositionX: float
@export_range(0.0, 1.0, 0.001) var screenPositionY: float

var playerStats: PlayerStats = null
@onready var _bulb: ColorRect = $Vessel
@onready var _value: Label = $Readout/Value
@onready var _max: Label = $Readout/Max
var _mat: ShaderMaterial

var _health: float = 1.0         # shown ratio, eases toward the real one
var _lastHP: float = -1.0
var _flash: float = 0.0
var _danger: float = 0.0
var _broken: float = 0.0
var _levelTween: Tween


func _ready() -> void:
	# Death pauses the game (the death card) on the same frame HP hits 0: keep
	# animating so the bulb still shatters, and un-breaks on a revive.
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Viewport units, so it sits in the same spot on every screen size.
	position = get_viewport_rect().size * Vector2(screenPositionX, screenPositionY)
	_mat = _bulb.material

	var player: Player = $"../../Player"
	playerStats = player.stats
	player.hp_changed.connect(update_indicator)
	_lastHP = playerStats.currentHP
	_health = _ratio(playerStats.currentHP, playerStats.maxHP)
	_broken = 1.0 if _lastHP <= 0.0 else 0.0
	_apply_level(_health)
	_update_text(playerStats.currentHP, playerStats.maxHP)
	_danger = _wanted_danger()
	_send_effects()
	set_process(false)


func update_indicator(currentHP: float, maxHP: float) -> void:
	var target: float = _ratio(currentHP, maxHP)
	if currentHP < _lastHP:
		_flash = 1.0
	_lastHP = currentHP
	_update_text(currentHP, maxHP)

	if _levelTween:
		_levelTween.kill()
	_levelTween = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_levelTween.tween_method(_apply_level, _health, target, LEVEL_TIME).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	set_process(true)


func _process(delta: float) -> void:
	_flash = move_toward(_flash, 0.0, delta * 4.0)
	var wantDanger: float = _wanted_danger()
	_danger = move_toward(_danger, wantDanger, delta * 2.0)
	# Shatters fast at 0 HP; a revive puts the glass back a little slower.
	var wantBroken: float = 1.0 if _lastHP <= 0.0 else 0.0
	_broken = move_toward(_broken, wantBroken, delta / (SHATTER_TIME if wantBroken > 0.0 else SHATTER_TIME * 2.0))
	_send_effects()

	# Everything has arrived: nothing left to animate here, so go idle.
	var levelMoving: bool = _levelTween != null and _levelTween.is_running()
	if _flash == 0.0 and _danger == wantDanger and _broken == wantBroken and not levelMoving:
		set_process(false)


func _wanted_danger() -> float:
	return 1.0 if (_health < DANGER_BELOW and _lastHP > 0.0) else 0.0


func _send_effects() -> void:
	_mat.set_shader_parameter("flash", _flash)
	_mat.set_shader_parameter("danger", _danger)
	_mat.set_shader_parameter("broken", _broken)


func _apply_level(level: float) -> void:
	_health = level
	_mat.set_shader_parameter("health", level)


func _update_text(currentHP: float, maxHP: float) -> void:
	_value.text = str(ceili(currentHP))
	_max.text = "/ %d" % ceili(maxHP)


func _ratio(currentHP: float, maxHP: float) -> float:
	return clampf(currentHP / maxHP, 0.0, 1.0) if maxHP > 0.0 else 0.0
