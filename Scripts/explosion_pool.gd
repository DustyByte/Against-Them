class_name ExplosionPool
extends Node2D

## Explosion bursts (explosion_particles.tscn), made once when the run starts
## and reused: creating a new particle node for every blast cost ~1 ms each,
## so a chain of exploding enemies stuttered. Waiting slots cost nothing
## (a finished one-shot burst isn't processed or drawn). With more than SLOTS
## blasts in quick succession, the oldest still playing is cut short and
## reused.
##
## A blast can also flash a glow: a soft radial light, drawn additively, that
## swells and fades in GLOW_TIME. All glows share one texture and material.

const SLOTS: int = 16
const PARTICLES: PackedScene = preload("res://Scenes/Effects/explosion_particles.tscn")
const GLOW_TIME: float = 0.36
const GLOW_START_SCALE: float = 0.5
const GLOW_END_SCALE: float = 1.9
const GLOW_START_ALPHA: float = 1.0
const GLOW_SIZE: int = 128   # texture px; at scale 1 the glow is this wide

var _particles: Array[GPUParticles2D] = []
var _tints: Array[Color] = []          # each burst's own colour (from the scene)
var _glows: Array[Sprite2D] = []
var _glowAge: PackedFloat32Array = PackedFloat32Array()   # < 0: not glowing
var _next: int = 0
var _glowing: int = 0                 # glows still fading (skip _process when 0)


func _ready() -> void:
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.25, 0.6, 1.0])
	gradient.colors = PackedColorArray([Color(0.9, 1.0, 1.0, 1.0), Color(0.5, 0.95, 1.0, 0.85), Color(0.35, 0.85, 1.0, 0.35), Color(0.3, 0.8, 1.0, 0.0)])
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	texture.width = GLOW_SIZE
	texture.height = GLOW_SIZE
	var additive := CanvasItemMaterial.new()
	additive.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD

	y_sort_enabled = true   # bursts sort among the enemies by their own position
	_glowAge.resize(SLOTS)
	for i in SLOTS:
		var burst: GPUParticles2D = PARTICLES.instantiate()
		add_child(burst)
		_particles.append(burst)
		_tints.append(burst.self_modulate)
		var glow := Sprite2D.new()
		glow.texture = texture
		glow.material = additive
		glow.z_index = 1   # lights up the enemies around it too
		glow.visible = false
		add_child(glow)
		_glows.append(glow)
		_glowAge[i] = -1.0
	set_process(false)
	_warm_up.call_deferred()


## Each burst's first start was slow (~15 ms for a first chain); start them
## all once, far off screen, while the run's loading veil is still up.
func _warm_up() -> void:
	for burst in _particles:
		burst.global_position = Vector2(-100000.0, -100000.0)
		burst.restart()
	var glow: Sprite2D = _glows[0]
	glow.global_position = Vector2(-100000.0, -100000.0)
	glow.visible = true
	await get_tree().process_frame
	glow.visible = false


## A blast at `at`. `tint` overrides the burst colour (default: the scene's
## cyan); `glow` adds the flash.
func play(at: Vector2, glow: bool = false, tint: Color = Color(0, 0, 0, 0)) -> void:
	var i: int = _next
	_next = (_next + 1) % SLOTS
	var burst: GPUParticles2D = _particles[i]
	burst.global_position = at
	burst.self_modulate = tint if tint.a > 0.0 else _tints[i]
	burst.restart()
	if _glowAge[i] >= 0.0:
		_glowing -= 1
		_glowAge[i] = -1.0
		_glows[i].visible = false
	if glow:
		_glows[i].global_position = at
		_glowAge[i] = 0.0
		_glowing += 1
		_pose_glow(i)
		_glows[i].visible = true
		set_process(true)


func _process(delta: float) -> void:
	for i in SLOTS:
		if _glowAge[i] < 0.0:
			continue
		_glowAge[i] += delta
		if _glowAge[i] >= GLOW_TIME:
			_glowAge[i] = -1.0
			_glows[i].visible = false
			_glowing -= 1
		else:
			_pose_glow(i)
	if _glowing <= 0:
		_glowing = 0
		set_process(false)


func _pose_glow(i: int) -> void:
	var k: float = _glowAge[i] / GLOW_TIME
	var grow: float = 1.0 - (1.0 - k) * (1.0 - k) * (1.0 - k)   # fast, then easing out
	_glows[i].scale = Vector2.ONE * lerpf(GLOW_START_SCALE, GLOW_END_SCALE, grow)
	_glows[i].modulate.a = GLOW_START_ALPHA * pow(1.0 - k, 1.4)
