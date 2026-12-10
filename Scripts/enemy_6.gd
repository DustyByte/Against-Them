extends CharacterBody2D

signal got_hit

const ENEMY_TYPE: int = 6

var asBoss: bool = false
var followSpeed: float = 180.0 * global.ENEMY_SPEED_MULTIPLIER
## Size EnemyCrowd keeps around this enemy (its collision circle). 0 once it
## stops taking up room (exploded, shrinking into a black hole).
var crowdRadius: float = 35.0 * global.ENEMY_SIZE
## Set by EnemyCrowd when a boulder is in its way: the corner to head for, how
## much to turn that way (0 = straight at Echo) and which way round it goes.
var avoidCorner: Vector2 = Vector2.ZERO
var avoidWeight: float = 0.0
var avoidSide: int = 0
@onready var avatarWrapper: Node2D = $Wrapper
@onready var rangeArea: Area2D = $Area2D
@onready var player: CharacterBody2D = global.PLAYER
var stats: EnemyStats = EnemyStats.new(global.ENEMY_BASE_STATS.Type_6)
var knockBackVelocity: Vector2 = Vector2.ZERO
var knockBackDecay: float = 10.0
var externalNonDecayVelocity: Vector2 = Vector2.ZERO
var followVelocity: Vector2 = Vector2.ZERO
var direction: Vector2
var attackables: Array[Node2D] = []
var marks: Dictionary = {}
var shrinking: bool = false
var dead: bool = false
var freezeEffect: Freeze = null


func get_knocked_back(knockBackDirection: Vector2, knockBackIntensity: float = 0) -> void:
	knockBackVelocity = knockBackDirection * knockBackIntensity * 3


func get_hit(incomingDamage: float, emitSignal: bool = true) -> float:
	# Already exploding: further hits must not set off a second explosion.
	# Positive, as this hit killed nothing.
	if dead:
		return 1.0
	stats.hp -= incomingDamage
	AchievementManager.register_enemy_hit(incomingDamage)
	
	if emitSignal:
		got_hit.emit(incomingDamage)
	
	var remHP: float = stats.hp
	if remHP <= 0.0:
		explodeand_die()
	
	return remHP


func deactivate() -> void:
	crowdRadius = 0.0
	visible = false
	collision_layer = 0
	collision_mask = 0
	set_deferred('process_mode', Node.PROCESS_MODE_DISABLED)


func handle_death() -> void:
	if shrinking:
		# Swallowed by a black hole: gone without exploding. (This used to just
		# return, so the enemy was never freed and its wave could never end.)
		if dead:
			return
		dead = true
		AchievementManager.register_enemy_death(self)
		deactivate()
		drop_exp()
		queue_free()
		return
	explodeand_die()


func explodeand_die(body: CharacterBody2D = null) -> void: # body here is always player, couldn't name player as it is already in use.
	if shrinking or dead:
		return
	dead = true
	
	# Blowing up on contact with the player (body set) is not a kill by the player.
	AchievementManager.register_enemy_death(self, body == null)
	deactivate()
	
	global.WORLD.explosionPool.play(global_position, true)   # burst and glow
	
	global.activeCamera.shake(10.0)
	
	rangeArea.collision_mask = 4 # bit 3
	
	global.WORLD.audio_2d_play(global.ENEMY_DEATH_STREAM_03, global_position, "game_world", randf_range(1.55, 1.8))
	
	await get_tree().create_timer(0.1, false).timeout
	# The area only lists enemies after physics has run with its new mask;
	# on a slow frame the timer can end before that.
	await get_tree().physics_frame
	await get_tree().physics_frame

	if body:
		body.get_knocked_back(global_position.direction_to(body.global_position), 100.0)
		body.get_hit(stats.damage)
	
	attackables = rangeArea.get_overlapping_bodies()
	AchievementManager.begin_explosion()
	for attackable in attackables:
		attackable.get_knocked_back(global_position.direction_to(attackable.global_position), 100.0)
		# Kills any ordinary enemy caught in it (takes all its health); a boss
		# only takes what Echo would.
		if attackable.get("asBoss") == true:
			attackable.get_hit(stats.damage)
		else:
			attackable.get_hit(maxf(attackable.stats.hp, stats.damage))
	AchievementManager.end_explosion()
	
	drop_exp()
	queue_free()


## The smallest drop, like enemy 1: from wave 4 a quarter of every wave is
## these, so bigger drops would flood the run with EXP.
func drop_exp() -> void:
	global.WORLD.expDrops.add(global_position, global.EXP_DROP_TYPES.TYPE_1)


func _physics_process(delta: float) -> void:
	direction = global_position.direction_to(player.global_position)
	if avoidWeight > 0.0:   # a boulder in the way (EnemyCrowd)
		direction = direction.lerp(global_position.direction_to(avoidCorner), avoidWeight).normalized()
	followVelocity = direction * followSpeed
	
	velocity = followVelocity + knockBackVelocity + externalNonDecayVelocity
	
	# Moved directly instead of move_and_slide(): enemies collide with nothing
	# (EnemyCrowd keeps them apart and the world has no solid objects), which
	# saves a physics motion test per enemy per frame.
	position += velocity * delta
	
	if knockBackVelocity:
		knockBackVelocity = knockBackVelocity.move_toward(Vector2.ZERO, knockBackDecay)
	externalNonDecayVelocity = Vector2.ZERO
	
	avatarWrapper.scale.x = -0.5 if direction.x > 0.0 else 0.5


func _ready() -> void:
	scale = Vector2.ONE * global.ENEMY_SIZE
	# This enemy's place in its walk cycle (enemy.gdshader animates the legs).
	avatarWrapper.modulate.r = randf()
	rangeArea.scale = Vector2.ONE / global.ENEMY_SIZE   # the blast keeps its full reach
	rangeArea.body_entered.connect(explodeand_die)
	global.WORLD.enemyCrowd.add(self)
