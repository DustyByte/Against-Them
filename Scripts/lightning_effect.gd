class_name Lightning
extends Line2D

## One lightning bolt: a main strike falling from the sky onto an enemy, or a
## chained arc from one enemy to the next. It draws in over DRAW_IN_TIME, then
## flashes 4-6 times FLASH_INTERVAL apart - each flash re-shuffles its texture,
## lights its glow, throws two sparks (LightningSparks) and shakes the camera -
## and after the last one it is put away.
##
## Bolts are pooled: made once and reused (strike() / chain() take one from
## global.WORLD.lightningPool, or make one if all are busy, so none is ever
## cut short). Everything a use changes is set again at the start of the next,
## so a reused bolt is the same as a new one: shape, tilt, width, gradient,
## sound, texture offset, draw-in, glow.

const BLUEPRINT: PackedScene = preload("res://Scenes/Effects/lightning.tscn")
const DRAW_IN_TIME: float = 0.1
const FLASH_INTERVAL: float = 0.05
const STRIKE_SOUND: AudioStream = preload("res://Assets/SFX/LightningLarge.wav")
const CHAIN_SOUND: AudioStream = preload("res://Assets/SFX/LightningSmall.wav")

@onready var flickeringLight: Sprite2D = $Sprite2D
var arcRepeat: int = 0
var arcCount: int = 0
var isChain: bool = false
var chainNo: int = -1
var _t: float = 0.0
var _nextFlash: float = 0.0
# The scene's own values, put back on every use.
var _baseWidth: float
var _baseGradient: Gradient
var _baseOffset: float
## Frame the last lightning shake started on. Each shake runs its own tween
## that sets the camera offset every frame, and the newest one wins, so more
## than one a frame looks the same but costs a tween each (a storm in a crowd
## used to start hundreds).
static var _shakeFrame: int = -1


## A main bolt onto `at` (global).
static func strike(at: Vector2) -> void:
	var bolt: Lightning = _take()
	bolt._begin.call_deferred(at, Vector2.ZERO, -1)


## A chained arc from `from` to `to` (global); `chainNumber` 1 is the first link.
static func chain(from: Vector2, to: Vector2, chainNumber: int) -> void:
	var bolt: Lightning = _take()
	bolt._begin.call_deferred(to, from, chainNumber)


static func _take() -> Lightning:
	var pool: Array = global.WORLD.lightningPool
	while not pool.is_empty():
		var idle = pool.pop_back()
		if is_instance_valid(idle):
			return idle
	var bolt: Lightning = BLUEPRINT.instantiate()
	global.WORLD.add_child.call_deferred(bolt)   # queued before _begin
	return bolt


func _ready() -> void:
	_baseWidth = width
	_baseGradient = gradient
	_baseOffset = material.get_shader_parameter("randomOffset")
	visible = false
	set_process(false)


func _begin(at: Vector2, from: Vector2, chainNumber: int) -> void:
	isChain = chainNumber > 0
	chainNo = chainNumber
	global_position = at
	width = _baseWidth
	if isChain:
		rotation = 0.0
		points = PackedVector2Array([from - at, Vector2.ZERO])
		width *= 1 - 0.1 * chainNo
		gradient = null
	else:
		gradient = _baseGradient
		rotation_degrees = randf_range(-20, 20)
		# A jagged fall from far above: 2-7 random kinks.
		var pts: Array = [Vector2.UP * get_window().size.length(), Vector2.ZERO]
		for i in range(randi_range(2, 7)):
			var point := Vector2(randf_range(-100.0, 100.0), randf_range(0, pts[0].y))
			for p in range(pts.size()):
				if point.y >= pts[p].y and point.y <= pts[p + 1].y:
					pts.insert(p + 1, point)
					break
		points = PackedVector2Array(pts)
	flickeringLight.rotation_degrees = -rotation_degrees   # the glow stays level
	flickeringLight.visible = false
	material.set_shader_parameter("slider", 0.0)
	material.set_shader_parameter("randomOffset", _baseOffset)
	arcRepeat = randi_range(4, 6)
	arcCount = 0
	_t = 0.0
	_nextFlash = DRAW_IN_TIME
	visible = true
	set_process(true)
	global.WORLD.audio_2d_play(CHAIN_SOUND if isChain else STRIKE_SOUND, global_position, "game_world", randf_range(0.8, 1.2))


## Timed like the old AnimationPlayer + SceneTreeTimer version, so a bolt
## lasts as long as it did at any frame rate: at most one flash a frame, each
## next one FLASH_INTERVAL after the frame the last one came on.
func _process(delta: float) -> void:
	_t += delta
	material.set_shader_parameter("slider", minf(_t / DRAW_IN_TIME, 1.0))
	if _t >= _nextFlash:
		_nextFlash = _t + FLASH_INTERVAL
		_flash()


## One flash; after the last, the bolt is put away.
func _flash() -> void:
	flickeringLight.visible = true
	global.WORLD.lightningSparks.burst(global_position)
	var frame: int = Engine.get_process_frames()
	if frame != _shakeFrame:
		_shakeFrame = frame
		global.activeCamera.shake(global.SHAKE_AMOUNTS.LIGHTNING_STRIKE)
	material.set_shader_parameter("randomOffset", randf_range(-1.0, 1.0))
	arcCount += 1
	if arcCount < arcRepeat:
		return
	visible = false
	set_process(false)
	global.WORLD.lightningPool.append(self)
