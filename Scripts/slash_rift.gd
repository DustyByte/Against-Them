class_name SlashRift
extends Node2D

## Sekaizan: where a Slash formed, space is cut and splits open along the
## blade's line, into an eye-shaped slit (Shaders/slash_rift.gdshader).
## The tear stays where it was made for LIFETIME seconds, then seals. Every
## TICK seconds while it is open, enemies near the cut take Exotic damage.
## Drawn by Shaders/slash_rift.gdshader; owned and reused by SlashManager.

const SHADER: Shader = preload("res://Shaders/slash_rift.gdshader")
## A straight slit across the slash's direction, through where the blade
## formed (between its middle and its tips), as long as the blade.
const LINE_X: float = Slash.FRONT - 6.0
const HALF_LENGTH: float = (Slash.RADIUS + Slash.WIDTH * 0.5) * sin(Slash.HALF_SPAN)
## Widest the slit splits, on each side of the line.
const HALF_WIDTH: float = 38.0
## The rip follows the blade's head while the slash forms, then splits wide.
const RIP_TIME: float = Slash.FORM_TIME
const OPEN_TIME: float = Slash.FORM_TIME + 0.25
const LIFETIME: float = 2.5          # open, before it starts to seal
const CLOSE_TIME: float = 0.35
const TICK: float = 0.5
const REACH: float = 48.0            # px from the cut that still gets hit
const PAD: float = 8.0

var manager: SlashManager
var _mat: ShaderMaterial
var _t: float = 0.0
var _nextTick: float = 0.0
var _dir: Vector2 = Vector2.RIGHT
var _damage: float = 0.0
var _perp: Vector2 = Vector2.DOWN
var _pivot: Vector2 = Vector2.ZERO   # the slit's middle, from where it was cast
var active: bool = false


func _init() -> void:
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	_mat.set_shader_parameter(&"line_x", LINE_X)
	_mat.set_shader_parameter(&"half_length", HALF_LENGTH)
	_mat.set_shader_parameter(&"max_half_width", HALF_WIDTH)
	_mat.set_shader_parameter(&"persp_depth", Slash.PERSP_DEPTH)
	_mat.set_shader_parameter(&"persp_flat", Slash.PERSP_FLAT)
	material = _mat
	z_index = -1   # on the ground, like the gravity zone: enemies stand over it
	visible = false
	set_process(false)


func open_at(at: Vector2, dir: Vector2, swing: float, damage: float) -> void:
	global_position = at
	_dir = dir
	# In the same perspective as its slash (Slash.warp), around its own middle.
	_perp = Vector2(-dir.y, dir.x)
	_pivot = dir * LINE_X
	_mat.set_shader_parameter(&"dir", dir)
	_mat.set_shader_parameter(&"pivot", _pivot)
	_damage = damage
	_t = 0.0
	_nextTick = OPEN_TIME
	_mat.set_shader_parameter(&"seed", randf() * 100.0)   # every tear rips differently
	_mat.set_shader_parameter(&"open", 0.0)
	_mat.set_shader_parameter(&"grow", 0.0)
	_mat.set_shader_parameter(&"swing", swing)
	active = true
	visible = true
	set_process(true)
	queue_redraw()


func _process(delta: float) -> void:
	_t += delta
	var openAmount: float
	if _t < OPEN_TIME:
		# Same easing as the blade's swing, so the rip keeps right behind it.
		var g: float = minf(_t / RIP_TIME, 1.0)
		_mat.set_shader_parameter(&"grow", 1.0 - pow(1.0 - g, 2.0))
		var k: float = _t / OPEN_TIME
		openAmount = 0.25 + 0.75 * (1.0 - pow(1.0 - k, 3.0))   # a thin cut first, then it splits
	elif _t < OPEN_TIME + LIFETIME:
		openAmount = 1.0
		_mat.set_shader_parameter(&"grow", 1.0)
	else:
		var k: float = (_t - OPEN_TIME - LIFETIME) / CLOSE_TIME
		if k >= 1.0:
			_finish()
			return
		openAmount = 1.0 - k * k
	_mat.set_shader_parameter(&"open", openAmount)
	_mat.set_shader_parameter(&"pulse", 0.5 + 0.5 * sin(_t * 5.0))

	if _t >= _nextTick and _t < OPEN_TIME + LIFETIME:
		_nextTick += TICK
		_tick()


func _tick() -> void:
	if _damage <= 0.0:
		return
	# Query around the slit's middle, then keep those near the slit itself.
	var middle: Vector2 = global_position + _pivot
	var enemies: Array[CharacterBody2D] = global.DETECTOR.get_all_enemies_from(middle, [], (HALF_LENGTH + REACH + 40.0) * 1.4)
	for enemy in enemies:
		if not is_instance_valid(enemy) or enemy.get("dead") == true:
			continue
		# Into the slit's own frame: undo the perspective, then turn.
		var g: Vector2 = Slash.unwarp(enemy.global_position - middle)
		var cr = enemy.get("crowdRadius")
		var slack: float = cr if cr != null else 20.0
		if absf(g.dot(_dir)) > REACH + slack * 0.5 or absf(g.dot(_perp)) > HALF_LENGTH + slack:
			continue
		global.add_damage_text(enemy.global_position, _damage, global.DAMAGE_TYPES.EXOTIC)
		AchievementManager.hit(enemy, _damage, &"slash")


func _finish() -> void:
	active = false
	visible = false
	set_process(false)
	manager.rift_done(self)


func _draw() -> void:
	# The box around the slit at its widest, in its own frame, warped onto the
	# screen; draw the screen box around that.
	var w: float = HALF_WIDTH + PAD
	var h: float = HALF_LENGTH + PAD
	var box := Rect2()
	var first: bool = true
	for fx in [-1.0, 0.0, 1.0]:
		for fy in [-1.0, -0.5, 0.0, 0.5, 1.0]:
			var g: Vector2 = _dir * (LINE_X + w * fx) + _perp * (h * fy)
			var p: Vector2 = _pivot + Slash.warp(g - _pivot)
			if first:
				box = Rect2(p, Vector2.ZERO)
				first = false
			else:
				box = box.expand(p)
	draw_rect(box.grow(PAD), Color.WHITE)
