class_name LightningSparks
extends MultiMeshInstance2D

## Every lightning spark of the run, from this one node (created by world.gd;
## a bolt calls burst() on each flash). Replaces a 2-spark GPUParticles2D made
## per flash - 4 to 6 per bolt, each its own particle system - which cost far
## more than the bolts themselves (a Lightning Storm pass: 15 bolts a second
## took ~+20-60 ms a frame on a laptop). Built like burn_system.gd.
##
## Look, unchanged from the old emitter (lightning_particles.tscn): sparks fly
## within 60 degrees of straight up at 142-287 px/s, fall under gravity, run
## at double speed for half a second, are 10-25% of the white particle texture,
## and fade from pale cyan to clear over the second half of their life
## (lightning_sparks.gdshader). A spark is a MultiMesh slot written once.

const PER_FLASH: int = 2
const LIFETIME: float = 0.5                 # real seconds (1 s at speed scale 2)
const SPREAD: float = deg_to_rad(60.0)
const SPEED_MIN: float = 141.74
const SPEED_MAX: float = 287.41
const SCALE_MIN: float = 0.1
const SCALE_MAX: float = 0.25
## The old emitter's explosiveness (0.85) let the 2nd spark out a moment later.
const SECOND_SPARK_DELAY: float = 0.0375
## A particle system moves a new particle one step before it is first drawn;
## so do these, so a spark never shows as a dot on the spot it leaves from.
const FIRST_STEP: float = 1.0 / 60.0
const TEXTURE: Texture2D = preload("res://Assets/ParticleWhite.png")
const CAPACITY: int = 2048
const CLOCK_WRAP: float = 8.0
const EMPTY_TRANSFORM := Transform2D(Vector2.ZERO, Vector2.ZERO, Vector2.ZERO)

var _now: float = 0.0
var _clock: float = 0.0
var _rid: RID
var _next: int = 0
var _oldest: int = 0
var _live: int = 0
var _spawn: PackedFloat32Array = PackedFloat32Array()
var _mat: ShaderMaterial


func _init() -> void:
	z_index = 1   # above the enemies
	texture = TEXTURE
	var quad := QuadMesh.new()
	quad.size = TEXTURE.get_size()
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_2D
	multimesh.use_custom_data = true
	multimesh.mesh = quad
	multimesh.custom_aabb = AABB(Vector3(-50000, -50000, 0), Vector3(100000, 100000, 1))
	multimesh.instance_count = CAPACITY
	_rid = multimesh.get_rid()
	for i in CAPACITY:   # explicitly empty (see burn_system.gd)
		RenderingServer.multimesh_instance_set_transform_2d(_rid, i, EMPTY_TRANSFORM)
		RenderingServer.multimesh_instance_set_custom_data(_rid, i, Color(0.0, 0.0, 0.0, 0.0))
	multimesh.visible_instance_count = -1
	_spawn.resize(CAPACITY)
	_mat = ShaderMaterial.new()
	_mat.shader = preload("res://Shaders/lightning_sparks.gdshader")
	_mat.set_shader_parameter(&"lifetime", LIFETIME)
	material = _mat


## A flash's sparks, from `at`.
func burst(at: Vector2) -> void:
	for i in PER_FLASH:
		_spark(at, SECOND_SPARK_DELAY * i)


func _spark(at: Vector2, delay: float) -> void:
	var slot: int = _next
	_next = (_next + 1) % CAPACITY
	if _live == CAPACITY:
		_oldest = (_oldest + 1) % CAPACITY
		_live -= 1
	_live += 1
	_spawn[slot] = _now + delay - FIRST_STEP
	var angle: float = -PI * 0.5 + randf_range(-SPREAD, SPREAD)
	RenderingServer.multimesh_instance_set_transform_2d(_rid, slot, Transform2D(0.0, at))
	# A delayed spark's start is in the future: the shader keeps it hidden till then.
	RenderingServer.multimesh_instance_set_custom_data(_rid, slot, Color(angle,
		randf_range(SPEED_MIN, SPEED_MAX) / 100.0, fposmod(_clock + delay - FIRST_STEP, CLOCK_WRAP), randf_range(SCALE_MIN, SCALE_MAX)))


func _process(delta: float) -> void:
	_now += delta
	_clock = fmod(_clock + delta, CLOCK_WRAP)
	_mat.set_shader_parameter(&"now", _clock)
	while _live > 0 and _now - _spawn[_oldest] > LIFETIME:
		RenderingServer.multimesh_instance_set_transform_2d(_rid, _oldest, EMPTY_TRANSFORM)
		RenderingServer.multimesh_instance_set_custom_data(_rid, _oldest, Color(0.0, 0.0, 0.0, 0.0))
		_oldest = (_oldest + 1) % CAPACITY
		_live -= 1
