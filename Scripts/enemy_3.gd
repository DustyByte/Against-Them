extends CharacterBody2D

## Enemy 3: a worm. No ranged attack - it crawls straight at Echo and hurts on
## contact (player.gd reads stats.damage). Its head always stays upright; the
## tail below it crawls: it stretches up and forward, then squashes down and
## sways, and the worm surges forward with each stretch. Its parts are
## separate textures (Assets/Enemies/Enemy Type 3, laid out like Preview.png),
## animated here with transforms only, so it keeps the shared enemy material
## (batching, freeze, boss outline, death corrode).

signal got_hit

const ENEMY_TYPE: int = 3
const BOSS_MATERIAL: Material = preload("res://Shaders/Material/enemy_boss.tres")

## One crawl: stretch, then squash.
const CRAWL_TIME: float = 0.9
const STRETCH: float = 0.14    # share of the tail's height at full stretch
const SQUASH_WIDEN: float = 0.6  # the tail widens by this share of how much it shortens
const SWAY: float = 0.16       # skew, radians each way
## Speed through a crawl: surges on the stretch, nearly stops on the squash.
const SURGE: float = 0.6       # +-60% around the average speed
## Where the head sits on the tail's top end, in the tail node's coordinates
## (the tail's pivot is where it touches the ground).
const NECK_ON_TAIL: Vector2 = Vector2(21, -122)
## Hit twitch: the tail squashes for a moment.
const TWITCH: float = 0.12
const TWITCH_TIME: float = 0.12

var asBoss: bool = false
var bossWave: int = 0
var followSpeed: float = 125.0 * global.ENEMY_SPEED_MULTIPLIER
## Size EnemyCrowd keeps around this enemy. 0 once it stops taking up room.
var crowdRadius: float = 42.0 * global.ENEMY_SIZE
## Set by EnemyCrowd when a boulder is in its way.
var avoidCorner: Vector2 = Vector2.ZERO
var avoidWeight: float = 0.0
var avoidSide: int = 0
@onready var avatarWrapper: Node2D = $Wrapper
@onready var tail: Sprite2D = $Wrapper/Tail
@onready var head: Sprite2D = $Wrapper/Head
@onready var player: CharacterBody2D = global.PLAYER
var stats: EnemyStats = EnemyStats.new(global.ENEMY_BASE_STATS.Type_3)
var knockBackVelocity: Vector2 = Vector2.ZERO
var knockBackDecay: float = 10.0
var externalVelocity: Vector2 = Vector2.ZERO
var externalVelocityDecay: float = 100.0
var externalNonDecayVelocity: Vector2 = Vector2.ZERO
var marks: Dictionary = {}
var shrinking: bool = false
var dead: bool = false
var freezeEffect: Freeze = null
var reverseInertia: float = 3.0
@export var curve: Curve = Curve.new()   # shrinking into a black hole

var _crawl: float = randf()   # 0..1 through a crawl
var _twitch: float = 0.0      # counts down after a hit


func set_as_boss() -> void:
	asBoss = true
	bossWave = global.WAVE_MANAGER.currentWave
	stats = EnemyStats.new(global.ENEMY_BOSS_BASE_STATS.Type_3)


func get_knocked_back(knockBackDirection: Vector2, knockBackIntensity: float = 0) -> void:
	knockBackVelocity = knockBackDirection * knockBackIntensity * reverseInertia


func apply_external_velocity(givenExternalVelocityWithDelta: Vector2) -> void:
	externalVelocity += givenExternalVelocityWithDelta


func get_hit(incomingDamage: float, emitSignal: bool = true) -> float:
	if dead:
		return 1.0
	stats.hp -= incomingDamage
	AchievementManager.register_enemy_hit(incomingDamage)
	if emitSignal:
		got_hit.emit(incomingDamage)
	var remHP: float = stats.hp
	if remHP <= 0.0:
		handle_death()
	else:
		_twitch = TWITCH_TIME
	return remHP


func handle_death() -> void:
	if dead:
		return
	dead = true
	crowdRadius = 0.0
	AchievementManager.register_enemy_death(self)
	process_mode = Node.PROCESS_MODE_DISABLED

	if marks.has("freeze"):
		global.WORLD.audio_2d_play(global.ENEMY_DEATH_STREAM_01, global_position, "game_world", randf_range(1.4, 1.8))
		global.WORLD.frozenShatter.shatter(self, avatarWrapper, func():
			drop_exp()
			queue_free())
		return

	var mat: ShaderMaterial = global.DEATH_CORRODE_SHADER_MATERIAL
	avatarWrapper.modulate = Color.WHITE
	avatarWrapper.use_parent_material = true
	material = mat
	var tween: Tween = get_tree().create_tween()
	tween.tween_property(mat, 'shader_parameter/threshold', 0.0, 0.3).from(1.0)
	global.WORLD.audio_2d_play(global.ENEMY_DEATH_STREAM_01, global_position, "game_world", randf_range(0.8, 1.2))
	tween.finished.connect(drop_exp)
	tween.finished.connect(queue_free)


func drop_exp() -> void:
	if asBoss:
		global.WORLD.expDrops.spray_boss(global_position, bossWave)
	else:
		# Like enemies 4 and 7: type 2, rarely (1 in 100) type 3.
		global.WORLD.expDrops.add(global_position, global.EXP_DROP_TYPES.TYPE_3 if randf() < 0.01 else global.EXP_DROP_TYPES.TYPE_2)


func shrinkand_die(anomaly: Node2D) -> void:
	if shrinking:
		return
	var shrinkTween: Tween = create_tween()
	shrinkTween.tween_method(func(value: float):
		scale = Vector2.ONE * global.ENEMY_SIZE * curve.sample(value)
		global_position = global_position.move_toward(anomaly.global_position, 10),
		0.0, 0.75, 0.15
	)
	shrinkTween.tween_callback(handle_death)
	collision_layer = 0
	set_collision_layer_value(8, true)
	shrinking = true
	crowdRadius = 0.0


func _physics_process(delta: float) -> void:
	if shrinking:
		return
	var frozen: bool = followSpeed <= 0.0   # Freeze (and Surge's stun) set it to 0
	if not frozen:
		_crawl = fmod(_crawl + delta / CRAWL_TIME, 1.0)
	var surge: float = 1.0 + SURGE * sin(_crawl * TAU)

	var toPlayer: Vector2 = player.global_position - global_position
	var direction: Vector2 = toPlayer.normalized()
	if avoidWeight > 0.0:   # a boulder in the way (EnemyCrowd)
		direction = direction.lerp(global_position.direction_to(avoidCorner), avoidWeight).normalized()

	velocity = direction * followSpeed * surge + knockBackVelocity + externalVelocity + externalNonDecayVelocity
	if knockBackVelocity:
		knockBackVelocity = knockBackVelocity.move_toward(Vector2.ZERO, knockBackDecay)
	if externalVelocity:
		externalVelocity = externalVelocity.move_toward(Vector2.ZERO, externalVelocityDecay)
	externalNonDecayVelocity = Vector2.ZERO
	# Moved directly, like the other enemies (EnemyCrowd keeps them apart).
	position += velocity * delta

	if frozen:
		return
	# Faces Echo. The art faces left.
	avatarWrapper.scale.x = -1.0 if toPlayer.x > 0.0 else 1.0
	_animate(delta)


func _animate(delta: float) -> void:
	var s: float = sin(_crawl * TAU)
	var stretch: float = STRETCH * s
	if _twitch > 0.0:
		_twitch -= delta
		stretch -= TWITCH * (_twitch / TWITCH_TIME)
	tail.scale = Vector2(1.0 - stretch * SQUASH_WIDEN, 1.0 + stretch)
	tail.skew = SWAY * sin(_crawl * TAU + 1.2)
	# The head rides the tail's top end and never tilts.
	head.position = tail.transform * NECK_ON_TAIL


func _ready() -> void:
	scale = Vector2.ONE * global.ENEMY_SIZE
	if asBoss:
		avatarWrapper.material = BOSS_MATERIAL
	global.WORLD.enemyCrowd.add(self)
