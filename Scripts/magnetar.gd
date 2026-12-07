class_name Magnetar
extends Node2D
## A Magnetar used from the run HUD's utility tray (utility_tray.gd): every
## EXP drop on the field flies to Echo. A magnetic wave sweeps out from Echo
## across the whole field, and each drop it passes is pulled in
## (ExpDrops.pull_magnet), accelerating, so the far ones arrive too. Where it
## was dropped doesn't matter: it always pulls to Echo.
##
## Drawn with _draw (arcs, additive), no shader or texture; the wave only
## draws while it's near enough to be on screen.

## The wave crosses the field in WAVE_TIME_MIN..MAX seconds, depending on how
## far the farthest drop is.
const WAVE_TIME_MIN: float = 0.45
const WAVE_TIME_MAX: float = 1.1
const WAVE_SPEED: float = 5000.0                  # px/s, before the clamp above
const SCREEN_REACH: float = 2400.0               # past this the wave isn't drawn
## Rings collapsing into Echo as it fires (the pull).
const IMPLODE_TIME: float = 0.55
const IMPLODE_RINGS: int = 4
const IMPLODE_FROM: float = 420.0
const COLOR := Color(0.5, 1.0, 0.78)
const HOT := Color(0.88, 1.0, 0.95)
const SOUND: AudioStream = preload("res://Assets/SFX/Magnetar.wav")

var _age: float = 0.0
var _waveTime: float = WAVE_TIME_MIN
var _reach: float = 0.0
var _wave: float = 0.0          # the wave's radius now


func _ready() -> void:
	z_as_relative = false
	z_index = 15                 # over Echo and the enemies, under the HUD
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material = mat
	var center: Vector2 = _center()
	global_position = center
	# Out a little past the farthest drop (and at least past the screen).
	_reach = maxf(global.WORLD.expDrops.farthest_resting(center), SCREEN_REACH * 0.6) + 200.0
	_waveTime = clampf(_reach / WAVE_SPEED, WAVE_TIME_MIN, WAVE_TIME_MAX)
	global.WORLD.audio_2d_play_owned(SOUND, center, "game_world")
	global.vibrate_handheld(60, 0.3)


func _center() -> Vector2:
	return global.PLAYER.global_position if is_instance_valid(global.PLAYER) else global_position


func _process(delta: float) -> void:
	_age += delta
	global_position = _center()   # it's Echo's pull: the wave stays centred on Echo
	var x: float = minf(_age / _waveTime, 1.0)
	_wave = _reach * (1.0 - (1.0 - x) * (1.0 - x))   # fast out, easing
	global.WORLD.expDrops.pull_magnet(global_position, _wave)
	# Drops landing from a boss spray just after the wave passed: one last
	# sweep at the end catches them.
	if _age >= maxf(_waveTime, IMPLODE_TIME) + 0.35:
		global.WORLD.expDrops.pull_magnet(global_position, _reach)
		queue_free()
	queue_redraw()


func _draw() -> void:
	# The wave: a bright thin front with a soft band trailing inside it,
	# fading as it goes out.
	var x: float = minf(_age / _waveTime, 1.0)
	if _wave < SCREEN_REACH and x < 1.0:
		var fade: float = (1.0 - _wave / SCREEN_REACH) * minf(_age / 0.06, 1.0)
		var segs: int = 128
		for k in 5:
			var r: float = _wave - k * 26.0
			if r > 4.0:
				draw_arc(Vector2.ZERO, r, 0.0, TAU, segs, Color(COLOR, 0.16 * fade * (1.0 - k / 5.0)), 22.0, true)
		draw_arc(Vector2.ZERO, _wave, 0.0, TAU, segs, Color(HOT, 0.85 * fade), 5.0, true)
		# Field lines: short ticks on the front, pointing in (the pull).
		for i in 36:
			var a: float = i * TAU / 36.0 + _age * 0.6
			var d := Vector2.from_angle(a)
			draw_line(d * _wave, d * maxf(_wave - 70.0, 0.0), Color(COLOR, 0.5 * fade), 3.0, true)
	# The pull: rings collapsing into Echo, one after another, and a glow at
	# the centre that swells and fades.
	if _age < IMPLODE_TIME + 0.3:
		for i in IMPLODE_RINGS:
			var t: float = (_age - i * 0.09) / (IMPLODE_TIME - (IMPLODE_RINGS - 1) * 0.09)
			if t <= 0.0 or t >= 1.0:
				continue
			var r: float = IMPLODE_FROM * (1.0 - t) * (1.0 - t * 0.35)
			draw_arc(Vector2.ZERO, r, 0.0, TAU, 72, Color(COLOR, 0.7 * sin(t * PI)), 4.0 + 6.0 * t, true)
		var g: float = clampf(_age / 0.12, 0.0, 1.0) * clampf(1.0 - (_age - 0.15) / (IMPLODE_TIME + 0.15), 0.0, 1.0)
		for k in 4:
			draw_circle(Vector2.ZERO, 30.0 + k * 34.0, Color(COLOR, 0.12 * g * (1.0 - k / 4.0)))
		draw_circle(Vector2.ZERO, 16.0 * g, Color(HOT, 0.8 * g))
