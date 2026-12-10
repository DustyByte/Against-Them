class_name Slash
extends Node2D

## One Slash: a flat moon-silver blade-arc that forms in front of Echo like a sword
## swing (tip to tip), then breaks off and blasts forward, braking hard and
## drifting to a stop as it fades, with a speed trail behind it. Every enemy
## the blade passes over is hit once: Physical damage and a bleed. Drawn by
## Shaders/slash.gdshader on one rect that follows the blade; owned and reused
## by SlashManager (slash_manager.gd).

const SHADER: Shader = preload("res://Shaders/slash.gdshader")
## The arc is part of a big circle, so it is shallow, not a round crescent.
const RADIUS: float = 230.0
const HALF_SPAN: float = deg_to_rad(30.0)   # about 230 px tip to tip
const WIDTH: float = 22.0           # px, the blade at its thickest
## The middle of the blade's back edge forms this far in front of Echo.
const FRONT: float = 95.0
const GROWTH: float = 0.35          # the arc grows this much (x) in flight
const FORM_TIME: float = 0.15
const HOLD_TIME: float = 0.05       # the finished blade, before it breaks off
## Flight: travel = range * (1 - e^(-BRAKE k)) / (1 - e^(-BRAKE)) over the
## flight time (k 0..1). It leaves at about BRAKE x the average speed and has
## shed ~97% of it by half way: a blast, then a long drift.
const FLY_TIME: float = 0.75        # at the base range; longer ranges take a bit longer
const BRAKE: float = 7.0
const BASE_RANGE: float = 420.0
const TRAIL_TIME: float = 0.045     # the trail is as long as the last 45 ms of travel
const TRAIL_MAX: float = 170.0
const PAD: float = 12.0

var manager: SlashManager
var _mat: ShaderMaterial
var _t: float = 0.0
var _dir: Vector2 = Vector2.RIGHT
var _swing: float = 1.0
var _range: float = BASE_RANGE
var _flyTime: float = FLY_TIME
var _damage: float = 0.0
var _bleed: float = 0.0
var _travel: float = 0.0
var _r: float = RADIUS
var _trail: float = 0.0
var _hit: Array[RID] = []
var active: bool = false


func _init() -> void:
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	_mat.set_shader_parameter(&"radius", RADIUS)
	_mat.set_shader_parameter(&"width", WIDTH)
	_mat.set_shader_parameter(&"half_span", HALF_SPAN)
	material = _mat
	z_index = 2
	visible = false
	set_process(false)


func cast(at: Vector2, dir: Vector2, swing: float, stats: Dictionary) -> void:
	global_position = at
	_dir = dir
	rotation = dir.angle()
	_swing = swing
	_range = stats.range
	_flyTime = FLY_TIME * sqrt(_range / BASE_RANGE)
	_damage = stats.damage
	_bleed = stats.bleedDamage
	_t = 0.0
	_travel = 0.0
	_r = RADIUS
	_trail = 0.0
	_hit.clear()
	_mat.set_shader_parameter(&"swing", swing)
	active = true
	visible = true
	set_process(true)
	_update()


func _process(delta: float) -> void:
	_t += delta
	_update()


## Travel at flight progress k (0..1).
func _travel_at(k: float) -> float:
	return _range * (1.0 - exp(-BRAKE * k)) / (1.0 - exp(-BRAKE))


func _update() -> void:
	var formed: float = 1.0
	var flash: float = 0.0
	var smear: float = 0.0
	var fade: float = 1.0
	var prevTravel: float = _travel
	if _t < FORM_TIME:
		var k: float = _t / FORM_TIME
		formed = 1.0 - pow(1.0 - k, 2.0)   # quick start, easing into the end of the swing
		smear = 1.0
	elif _t < FORM_TIME + HOLD_TIME:
		var k: float = (_t - FORM_TIME) / HOLD_TIME
		smear = 1.0 - k
		flash = k
	else:
		var k: float = clampf((_t - FORM_TIME - HOLD_TIME) / _flyTime, 0.0, 1.0)
		if k >= 1.0:
			_finish()
			return
		_travel = _travel_at(k)
		_r = RADIUS * (1.0 + GROWTH * _travel / _range)
		var before: float = _travel_at(maxf(k - TRAIL_TIME / _flyTime, 0.0))
		_trail = minf(_travel - before, TRAIL_MAX)
		flash = maxf(1.0 - k * 5.0, 0.0)
		fade = 1.0 - smoothstep(0.35, 1.0, k)

	var centerX: float = _travel + FRONT - _r
	_mat.set_shader_parameter(&"formed", formed)
	_mat.set_shader_parameter(&"smear", smear)
	_mat.set_shader_parameter(&"flash", flash)
	_mat.set_shader_parameter(&"trail", _trail)
	_mat.set_shader_parameter(&"fade", fade)
	_mat.set_shader_parameter(&"center_x", centerX)
	_mat.set_shader_parameter(&"radius", _r)
	_sweep(formed, centerX, _travel - prevTravel)
	queue_redraw()


## Hits enemies the blade has reached: the swept part of the arc while forming,
## the band it moved through since last frame while flying.
func _sweep(formed: float, centerX: float, moved: float) -> void:
	if _damage <= 0.0:
		return
	var center: Vector2 = global_position + _dir * centerX
	var enemies: Array[CharacterBody2D] = global.DETECTOR.get_all_enemies_from(center, _hit, _r + WIDTH + 40.0)
	var head: float = formed if _swing > 0.0 else 1.0 - formed
	var lo: float = 0.0 if _swing > 0.0 else head
	var hi: float = head if _swing > 0.0 else 1.0
	for enemy in enemies:
		if not is_instance_valid(enemy) or enemy.get("dead") == true:
			continue
		var to: Vector2 = enemy.global_position - center
		var d: float = to.length()
		var cr = enemy.get("crowdRadius")
		var slack: float = cr if cr != null else 20.0
		if d < _r - slack - moved or d > _r + WIDTH + slack:
			continue
		var angSlack: float = asin(clampf(slack / maxf(d, 1.0), 0.0, 1.0))
		var u: float = (_dir.angle_to(to) + HALF_SPAN) / (2.0 * HALF_SPAN)
		var uSlack: float = angSlack / (2.0 * HALF_SPAN)
		if u < lo - uSlack or u > hi + uSlack:
			continue
		_hit.append(enemy.get_rid())
		global.add_damage_text(enemy.global_position, _damage, global.DAMAGE_TYPES.PHYSICAL)
		global.ON_RUN_FEATURES.bleed_inflict(enemy, _bleed)
		AchievementManager.hit(enemy, _damage, &"slash")


func _finish() -> void:
	active = false
	visible = false
	set_process(false)
	manager.slash_done(self)


func _draw() -> void:
	# A box around the blade, its swing smear and its speed trail.
	var centerX: float = _travel + FRONT - _r
	var x0: float = centerX + (_r - 50.0) * cos(HALF_SPAN) - _trail - PAD
	var x1: float = _travel + FRONT + WIDTH + PAD
	var h: float = (_r + WIDTH) * sin(HALF_SPAN) + PAD
	draw_rect(Rect2(x0, -h, x1 - x0, h * 2.0), Color.WHITE)
