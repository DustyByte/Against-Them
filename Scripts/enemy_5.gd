extends CharacterBody2D

## Enemy 5: a bat-like flyer. It flaps to stay up, keeps its distance from
## Echo - drifting around Echo, never landing - and throws black goo
## (enemy_goo.gd) that homes in on Echo for a while, then flies straight.
## Its origin is the body in the air; the shadow sits on the ground below.
## Body and wings are separate textures, animated here.

signal got_hit

const ENEMY_TYPE: int = 5
const GOO_SCRIPT: Script = preload("res://Scripts/enemy_goo.gd")

## Distance band it keeps from Echo: flies in beyond KEEP_MAX, backs off
## inside KEEP_MIN, and in between circles around Echo.
const KEEP_MIN: float = 320.0
const KEEP_MAX: float = 470.0
const BACK_OFF_SPEED: float = 0.7    # share of its speed when backing off
const CIRCLE_SPEED: float = 0.45     # share of its speed while circling
const CIRCLE_SWITCH_TIME: Vector2 = Vector2(2.5, 5.0)   # changes direction now and then
const STEER: float = 3.0             # how quickly it turns its flight (higher = snappier)
const SHOOT_RANGE: float = 560.0
const SHOOT_CD: float = 3.6
const SHOOT_CD_JITTER: float = 0.7   # so a flock doesn't throw in unison
## Throwing: rears its head up for WINDUP_TIME, then lunges and lets go.
const WINDUP_TIME: float = 0.4
const RECOIL_TIME: float = 0.25
const WINDUP_TILT: float = 0.22      # radians, head up
const RECOIL_TILT: float = 0.14      # head down
## The mouth, in the body node's coordinates (the art faces left).
const MOUTH: Vector2 = Vector2(-96, 6)
## Flapping: a quick downstroke and a slower upstroke. Seen from the side, a
## wing beating down through the level of the body looks shorter and shorter,
## then reappears pointing down: so each wing is squashed on its shoulder
## (its height follows cos of the beat, flipping below the body) and turned a
## little for the arc. The body lifts on each downstroke and sinks after.
const FLAP_TIME_HOVER: float = 0.44
const FLAP_TIME_FLYING: float = 0.34
const FLAP_SWEEP: float = 2.25       # radians the wing beats through (up -> down)
const FLAP_TURN: float = 0.3         # radians the near wing turns on the way down
const FLAP_TURN_BACK: float = 0.22
const BACK_WING_LAG: float = 0.06    # share of a beat the far wing trails behind
const DOWNSTROKE: float = 0.4        # share of a flap spent beating down
const BODY_LIFT: float = 7.0         # px (wrapper space) on a downstroke
const SHADOW_PULSE: float = 0.06     # shadow shrinks as the body rises

var asBoss: bool = false
var bossWave: int = 0
var followSpeed: float = 112.0 * global.ENEMY_SPEED_MULTIPLIER
## Size EnemyCrowd keeps around this enemy. 0 once it stops taking up room.
var crowdRadius: float = 34.0
## Set by EnemyCrowd when a boulder is in its way (it flies over them).
var avoidCorner: Vector2 = Vector2.ZERO
var avoidWeight: float = 0.0
var avoidSide: int = 0
@onready var avatarWrapper: Node2D = $Wrapper
@onready var body: Sprite2D = $Wrapper/Body
@onready var wingFront: Sprite2D = $Wrapper/WingFront
@onready var wingBack: Sprite2D = $Wrapper/WingBack
@onready var shadow: Sprite2D = $Shadow
@onready var player: CharacterBody2D = global.PLAYER
var stats: EnemyStats = EnemyStats.new(global.ENEMY_BASE_STATS.Type_5)
var knockBackVelocity: Vector2 = Vector2.ZERO
var knockBackDecay: float = 10.0
var externalNonDecayVelocity: Vector2 = Vector2.ZERO
var marks: Dictionary = {}
var shrinking: bool = false
var dead: bool = false
var freezeEffect: Freeze = null
var reverseInertia: float = 3.0

var _flight: Vector2 = Vector2.ZERO  # its own (steered) flight velocity
var _circleDir: float = 1.0 if randf() < 0.5 else -1.0
var _circleSwitch: float = randf_range(CIRCLE_SWITCH_TIME.x, CIRCLE_SWITCH_TIME.y)
var _flap: float = randf()           # 0..1 through a wing beat
var _shootTimer: float = SHOOT_CD * randf()
var _windup: float = -1.0            # counts up while winding up a throw, -1 when not
var _recoil: float = 0.0             # counts down after a throw
var _bodyRest: Vector2
var _wingFrontRestY: float
var _wingBackRestY: float
var _shadowScale: Vector2


func set_as_boss() -> void:
	asBoss = true
	bossWave = global.WAVE_MANAGER.currentWave
	stats = EnemyStats.new(global.ENEMY_BOSS_BASE_STATS.Type_5)


func get_knocked_back(knockBackDirection: Vector2, knockBackIntensity: float = 0) -> void:
	knockBackVelocity = knockBackDirection * knockBackIntensity * reverseInertia


func get_hit(incomingDamage: float, emitSignal: bool = true) -> float:
	if dead:
		return 1.0
	if asBoss:
		incomingDamage *= UpgradeManager.boss_damage_multiplier() # Boss Bane
	stats.hp -= incomingDamage
	AchievementManager.register_enemy_hit(incomingDamage)
	if emitSignal:
		got_hit.emit(incomingDamage)
	var remHP: float = stats.hp
	if remHP <= 0.0:
		handle_death()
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
		global.WORLD.expDrops.add(global_position, global.EXP_DROP_TYPES.TYPE_3 if randf() < 0.01 else global.EXP_DROP_TYPES.TYPE_2)


func _physics_process(delta: float) -> void:
	var frozen: bool = followSpeed <= 0.0   # Freeze sets it to 0
	var toPlayer: Vector2 = player.global_position - global_position
	var dist: float = toPlayer.length()
	var towards: Vector2 = toPlayer / dist if dist > 0.0 else Vector2.ZERO

	# Where it wants to fly: in, out, or around Echo (never still - it's flying).
	_circleSwitch -= delta
	if _circleSwitch <= 0.0:
		_circleSwitch = randf_range(CIRCLE_SWITCH_TIME.x, CIRCLE_SWITCH_TIME.y)
		_circleDir = -_circleDir
	var around: Vector2 = towards.orthogonal() * _circleDir
	var want: Vector2
	if dist > KEEP_MAX:
		want = (towards + around * 0.25).normalized() * followSpeed
	elif dist < KEEP_MIN:
		want = (-towards + around * 0.4).normalized() * followSpeed * BACK_OFF_SPEED
	else:
		want = around * followSpeed * CIRCLE_SPEED
	if _windup >= 0.0:
		want *= 0.25   # hangs nearly still in the air to throw
	_flight = _flight.lerp(want, 1.0 - exp(-STEER * delta))

	velocity = _flight + knockBackVelocity + externalNonDecayVelocity
	if knockBackVelocity:
		knockBackVelocity = knockBackVelocity.move_toward(Vector2.ZERO, knockBackDecay)
	externalNonDecayVelocity = Vector2.ZERO
	position += velocity * delta

	if frozen:
		_flight = Vector2.ZERO
		return
	# Always faces Echo. The art faces left.
	avatarWrapper.scale.x = absf(avatarWrapper.scale.x) * (-1.0 if toPlayer.x > 0.0 else 1.0)
	_animate(delta)
	_update_throw(delta, dist)


func _animate(delta: float) -> void:
	var moving: float = clampf(_flight.length() / followSpeed, 0.0, 1.0)
	var flapTime: float = lerpf(FLAP_TIME_HOVER, FLAP_TIME_FLYING, moving)
	if _windup >= 0.0:
		flapTime *= 1.4   # slower, bigger beats while it rears up
	_flap = fmod(_flap + delta / flapTime, 1.0)
	_pose_wing(wingFront, _wing_down(_flap), FLAP_TURN, 1.0)
	_pose_wing(wingBack, _wing_down(fposmod(_flap - BACK_WING_LAG, 1.0)), FLAP_TURN_BACK, 0.9)

	# The body rides the beats: up as the wings push down, sinking as they rise.
	var lift: float = sin(_flap * TAU - 0.6) * BODY_LIFT
	body.position = _bodyRest + Vector2(0, -lift)
	wingFront.position.y = _wingFrontRestY - lift
	wingBack.position.y = _wingBackRestY - lift
	shadow.scale = _shadowScale * (1.0 - SHADOW_PULSE * lift / BODY_LIFT)

	# Throwing: rears its head up, then lunges down as it lets go.
	var tilt: float = 0.0
	if _windup >= 0.0:
		tilt = WINDUP_TILT * ease(_windup / WINDUP_TIME, 0.5)
	elif _recoil > 0.0:
		tilt = -RECOIL_TILT * (_recoil / RECOIL_TIME)
	body.rotation = tilt


## 0 = wings up (the art's pose), 1 = fully down, through a beat (0..1).
func _wing_down(beat: float) -> float:
	if beat < DOWNSTROKE:
		return smoothstep(0.0, DOWNSTROKE, beat)
	return 1.0 - smoothstep(DOWNSTROKE, 1.0, beat)


## Squash and turn a wing on its shoulder for `down` (0 up .. 1 down).
func _pose_wing(wing: Sprite2D, down: float, turn: float, reach: float) -> void:
	var height: float = cos(down * FLAP_SWEEP)        # 1 up, ~0 level, negative below
	if absf(height) < 0.08:
		height = 0.08 * signf(height + 0.0001)        # never a flat line
	wing.scale = Vector2(reach * (1.0 - 0.1 * sin(down * PI)), height)
	wing.rotation = down * turn


func _update_throw(delta: float, dist: float) -> void:
	if _recoil > 0.0:
		_recoil -= delta
	if _windup >= 0.0:
		_windup += delta
		if _windup >= WINDUP_TIME:
			_windup = -1.0
			_recoil = RECOIL_TIME
			_throw()
		return
	_shootTimer -= delta
	if _shootTimer <= 0.0 and dist <= SHOOT_RANGE and not shrinking:
		_shootTimer = SHOOT_CD + randf_range(-SHOOT_CD_JITTER, SHOOT_CD_JITTER)
		_windup = 0.0


func _throw() -> void:
	var goo: Node2D = GOO_SCRIPT.new()
	global.WORLD.add_child(goo)
	goo.launch(body.global_transform * MOUTH, stats.damage)


func _ready() -> void:
	_bodyRest = body.position
	_wingFrontRestY = wingFront.position.y
	_wingBackRestY = wingBack.position.y
	_shadowScale = shadow.scale
	global.WORLD.enemyCrowd.add(self)
