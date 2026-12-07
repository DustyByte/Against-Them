class_name NovaCharge
extends Node2D
## A Nova Charge dropped on the field from the run HUD's utility tray
## (utility_tray.gd). It arms for ARM_TIME, lighting up the ground around it,
## then detonates: every enemy within RADIUS takes the blast damage and is
## thrown outward, as the shockwave reaches it. The ground stays scorched for
## SCORCH_TIME.
##
## Two layers, both plain additive/darkening quads (no screen reads, mobile
## friendly):
##   - the ground (Shaders/nova_ground.gdshader, z -2: just above the ground
##     sprite, under the grass, Echo and the enemies): the pool of light the
##     charge throws, then the scorch and cracks
##   - the blast (Shaders/nova_charge.gdshader, z 20: over everything): core,
##     shockwave, fireball, sparks, smoke
## Their noise is baked once into three small textures (noise_textures(), done
## on the launch screen by vfx_precache.gd), so the shaders sample instead of
## computing noise per pixel.

const RADIUS: float = 1200.0          # world px (wider than the screen is tall)
## Damage at the start of a run, growing DAMAGE_GROWTH_PER_MINUTE (1% a minute:
## 1,500 at 0:00, 1,950 at 30:00) so it keeps some bite as enemies toughen.
const DAMAGE: float = 1500.0
const DAMAGE_GROWTH_PER_MINUTE: float = 0.01
const ARM_TIME: float = 0.35   # short: it has to save Echo when surrounded
const BLAST_TIME: float = 1.1
const SCORCH_TIME: float = 2.2
## Quad half-sizes, in radii: the blast stays inside the rim; the ground layer
## is a little bigger so its light pool fades out past it.
const BLAST_EDGE: float = 1.15
const GROUND_EDGE: float = 1.1
## Enemies right at the centre are thrown this hard, at the rim about a third.
const PUSH_NEAR: float = 320.0
const PUSH_FAR: float = 110.0
## Hits per frame at most, as the shockwave sweeps a crowd (spreads the cost
## of many enemies dying over a few frames).
const MAX_HITS_PER_FRAME: int = 30

const SHADER: Shader = preload("res://Shaders/nova_charge.gdshader")
const GROUND_SHADER: Shader = preload("res://Shaders/nova_ground.gdshader")
# Synthesised for it: the fuse (light swelling, wind
# sucked in; exactly ARM_TIME long), the blast (ground breaking apart, reality
# cracking) and the aftermath (crackling, burning away; started with the blast).
const ARM_SOUND: AudioStream = preload("res://Assets/SFX/NovaFuse.wav")
const BLAST_SOUND: AudioStream = preload("res://Assets/SFX/NovaBlast.wav")
const AFTERMATH_SOUND: AudioStream = preload("res://Assets/SFX/NovaAftermath.wav")

const NOISE_SIZE: int = 512
static var _noise: Array[Texture2D] = []

var _mat: ShaderMaterial
var _groundMat: ShaderMaterial
var _blastQuad: ColorRect
var _blast: float = 0.0
var _damage: float = 0.0
var _pending: Array = []             # [distance, enemy], nearest first, not hit yet


static func blast_damage() -> float:
	var minutes: float = global.WORLD.elapsedTime / 60.0 if is_instance_valid(global.WORLD) else 0.0
	return roundf(DAMAGE * (1.0 + DAMAGE_GROWTH_PER_MINUTE * minutes))   # whole numbers on screen


## The baked noise: [cracks, fine cracks, soft (char, flame, smoke)]. Seamless
## and sampled with repeat, so any offset or rotation works. Made once
## (~a few hundred ms), on the launch screen if possible.
static func noise_textures() -> Array[Texture2D]:
	if _noise.is_empty():
		_noise = [
			_bake_shards(0.016, 11),     # big shards: their edges are the cracks
			_bake_shards(0.034, 23),     # smaller shards between them
			_bake(0.012, 3, 0.0, 37),    # soft billows
		]
	return _noise


static func _bake(freq: float, octaves: int, warp: float, noise_seed: int) -> Texture2D:
	var n := FastNoiseLite.new()
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.seed = noise_seed
	n.frequency = freq
	n.fractal_type = FastNoiseLite.FRACTAL_FBM
	n.fractal_octaves = octaves
	if warp > 0.0:
		n.domain_warp_enabled = true
		n.domain_warp_type = FastNoiseLite.DOMAIN_WARP_SIMPLEX
		n.domain_warp_amplitude = warp
		n.domain_warp_frequency = freq * 0.6
	var img: Image = n.get_seamless_image(NOISE_SIZE, NOISE_SIZE, false, false, 0.1, true)
	return ImageTexture.create_from_image(img)


## Voronoi cell edges (distance to the second-nearest point minus the nearest:
## 0 on an edge), jittered by a fine fractal warp so the edges zigzag. Not
## seamless (its blending would lift the edges off 0); the ground shader keeps
## its samples inside the texture.
static func _bake_shards(freq: float, noise_seed: int) -> Texture2D:
	var n := FastNoiseLite.new()
	n.noise_type = FastNoiseLite.TYPE_CELLULAR
	n.seed = noise_seed
	n.frequency = freq
	n.cellular_distance_function = FastNoiseLite.DISTANCE_EUCLIDEAN
	n.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
	n.cellular_jitter = 1.0
	n.fractal_type = FastNoiseLite.FRACTAL_NONE   # one layer of cells (the default stacks 5 into speckle)
	n.domain_warp_enabled = true
	n.domain_warp_type = FastNoiseLite.DOMAIN_WARP_SIMPLEX
	n.domain_warp_amplitude = 7.0
	n.domain_warp_frequency = freq * 3.0
	n.domain_warp_fractal_type = FastNoiseLite.DOMAIN_WARP_FRACTAL_PROGRESSIVE
	n.domain_warp_fractal_octaves = 3
	var img: Image = n.get_image(NOISE_SIZE, NOISE_SIZE, false, false, true)
	return ImageTexture.create_from_image(img)


func _ready() -> void:
	var blastSeed: float = randf() * 100.0   # no two blasts alike
	_mat = _add_layer(SHADER, 20, BLAST_EDGE, blastSeed)                 # the blast, over everyone
	_blastQuad = get_child(0)
	# Light pool + scorch: on the ground (MapBase, -3), under the grass (-1)
	# and everyone standing there (0).
	_groundMat = _add_layer(GROUND_SHADER, -2, GROUND_EDGE, blastSeed)
	set_process(false)

	global.WORLD.audio_2d_play_owned(ARM_SOUND, global_position, "game_world")
	var tween := create_tween()
	tween.tween_method(func(v: float):
		_set_both("arm", v)
		_fuse_shake(v), 0.0, 1.0, ARM_TIME)
	tween.tween_callback(_detonate)
	tween.tween_method(func(v: float): _set_both("blast", v), 0.001, 1.0, BLAST_TIME)
	tween.tween_method(func(v: float): _set_both("scorch", v), 0.001, 1.0, SCORCH_TIME)
	tween.tween_callback(queue_free)


## The screen shakes through the fuse, building from a rumble to a violent
## judder just before it blows (FUSE_SHAKE px), then the detonation's own
## shake takes over. A fresh random jolt every frame: a hard, jittery shake.
const FUSE_SHAKE := Vector2(6.0, 30.0)   # px at the start, at the end

func _fuse_shake(armed: float) -> void:
	var cam = global.activeCamera
	if not is_instance_valid(cam):
		return
	var intensity: float = lerpf(FUSE_SHAKE.x, FUSE_SHAKE.y, armed * armed)
	cam.offset = Vector2.from_angle(randf() * TAU) * intensity * randf_range(0.6, 1.0)


## One quad over the blast area, drawn at z (absolute) with `shader`.
func _add_layer(shader: Shader, z: int, edge: float, layerSeed: float) -> ShaderMaterial:
	var quad := ColorRect.new()
	quad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	quad.z_as_relative = false
	quad.z_index = z
	var half: float = RADIUS * edge
	quad.position = Vector2(-half, -half)
	quad.size = Vector2(half, half) * 2.0
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("edge", edge)
	mat.set_shader_parameter("seed", layerSeed)
	var tex: Array[Texture2D] = noise_textures()
	mat.set_shader_parameter("crack_a", tex[0])
	mat.set_shader_parameter("crack_b", tex[1])
	mat.set_shader_parameter("soft", tex[2])
	quad.material = mat
	add_child(quad)
	return mat


func _set_both(param: StringName, v: float) -> void:
	if param == &"blast":
		_blast = v
	elif param == &"scorch" and v >= 0.45:
		_blastQuad.visible = false   # its smoke has cleared: nothing left to draw
	_mat.set_shader_parameter(param, v)
	_groundMat.set_shader_parameter(param, v)


## Everyone in range is caught now, but hit as the shockwave reaches them
## (_process), nearest first.
func _detonate() -> void:
	_damage = blast_damage()
	var center: Vector2 = global_position
	# Every enemy alive can be in a blast this wide (Waveless allows 300).
	for enemy in global.DETECTOR.get_all_enemies_from(center, [], RADIUS, 1024):
		if is_instance_valid(enemy) and enemy.get("dead") != true:
			_pending.append([enemy.global_position.distance_to(center), enemy])
	_pending.sort_custom(func(a, b): return a[0] < b[0])
	set_process(true)

	global.WORLD.explosionPool.play(center, true)
	global.activeCamera.shake(24.0)
	global.WORLD.audio_2d_play_owned(BLAST_SOUND, center, "game_world")
	# Starts silent and swells in as the blast's fire dies (it's timed for
	# that inside the file), so starting both together keeps them in sync.
	global.WORLD.audio_2d_play_owned(AFTERMATH_SOUND, center, "game_world")
	global.vibrate_handheld(220, 0.6)


func _process(_delta: float) -> void:
	# The shockwave's radius, as the shader draws it (fast out, slowing).
	var front: float = (1.0 - pow(1.0 - _blast, 12.0)) * RADIUS
	var hits: int = 0
	while not _pending.is_empty() and hits < MAX_HITS_PER_FRAME \
			and (_pending[0][0] <= front or _blast >= 1.0):
		var enemy = _pending.pop_front()[1]
		if is_instance_valid(enemy) and enemy.get("dead") != true:
			_hit(enemy)
			hits += 1
	if _pending.is_empty():
		set_process(false)


func _hit(enemy: Node2D) -> void:
	var offset: Vector2 = enemy.global_position - global_position
	var dist: float = offset.length()
	var dir: Vector2 = offset / dist if dist > 0.01 else Vector2.RIGHT.rotated(randf() * TAU)
	if enemy.has_method("get_knocked_back"):
		enemy.get_knocked_back(dir, lerpf(PUSH_NEAR, PUSH_FAR, clampf(dist / RADIUS, 0.0, 1.0)))
	AchievementManager.hit(enemy, _damage, &"nova_charge")
	global.add_damage_text(enemy.global_position, _damage, global.DAMAGE_TYPES.EXOTIC)
