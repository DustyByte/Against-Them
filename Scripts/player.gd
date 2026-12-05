class_name Player
extends CharacterBody2D

signal got_hit
signal hp_changed

var RUN_SPEED = 335.0
var WALK_SPEED = 50.0

var weapon
@onready var enemyDetectionRange: Area2D = $"EnemyDetectionRange"
@onready var avatarWrapperNode: Node2D = $VisualWrapper/SpriteandPlayerAnimations
var lightningBluePrint: PackedScene = preload("res://Scenes/Effects/lightning.tscn")
var onRunFeatures: Script = preload("res://Scripts/on_run_features.gd")
var bulletBluePrint: PackedScene = preload("res://Scenes/Weapons/rupture_ammo.tscn")
var joyStick: TouchScreenJoyStick = null
var directionFacing: Vector2 = Vector2.RIGHT
var stats: PlayerStats = PlayerStats.new()
var speed: float = RUN_SPEED
var knockBackVelocity: Vector2 = Vector2.ZERO
var knockBackDecay: float = 10.0 
var selectedWeaponAimingTowards: Vector2 = Vector2.RIGHT
var joystickDirection: Vector2 = Vector2.RIGHT
var isWalking: bool = false
var hitAS: AudioStream = preload("res://Assets/SFX/QuckZap.wav")
## Seconds between hits from an enemy that keeps touching Echo.
const CONTACT_DAMAGE_INTERVAL: float = 0.6
var _touchingEnemies: Array = []
var _contactDamageTimer: float = 0.0


func get_nearest_attackable_or_null() -> Node2D:
	var bodies: Array[Node2D] = enemyDetectionRange.get_overlapping_bodies()
	var nearestDistance: float = INF
	var nearestAttackable: Node2D = null
	
	for body in bodies:
		if body.is_in_group("attackable"):
			var distance: float = body.global_position.distance_squared_to(global_position)
			if distance < nearestDistance:
				nearestDistance = distance
				nearestAttackable = body
	
	return nearestAttackable if nearestAttackable else null


func get_random_nearby_enemy_or_null() -> CharacterBody2D:
	var enemies: Array = enemyDetectionRange.get_overlapping_bodies()
	
	if enemies.is_empty():
		return null
	
	return enemies.pick_random()


## Every enemy within `rad` of the player, asked of the physics space directly.
## (This used to resize the detection area and read it in the same frame, but
## an area's overlaps only update on the next physics step, so it always
## returned everything within the area's full 1000 px.)
func get_all_enemies_in_rad(rad: float) -> Array[Node2D]:
	var enemies: Array[Node2D] = []
	enemies.assign(global.DETECTOR.get_all_enemies_from(enemyDetectionRange.global_position, [], rad))
	return enemies


## After a hit Echo is pushed away from whatever hit it and can't be hurt for
## a moment (blinking while it lasts). The push starts at HIT_PUSH x 3 px/s and
## slows by knockBackDecay a frame: about 400 px over 1.15 s.
const HIT_PUSH: float = 230.0
const HIT_INVINCIBLE_TIME: float = 1.5
const INVINCIBLE_BLINK_RATE: float = 14.0   # blinks a second
var _invincibleTime: float = 0.0


func is_invincible() -> bool:
	return _invincibleTime > 0.0


## Registers damage and returns current HP. `hitFrom` is where the hit came
## from (the enemy or projectile): Echo is pushed the opposite way. Hits
## during the invincible moment after a hit do nothing (no damage, no push,
## no got_hit, so Adrenaline doesn't fire on them either).
## A hit that leaves no HP opens the death screen here, whatever dealt it
## (enemy 6's blast used to leave Echo at 0 HP and still playing).
func get_hit(incomingDamage: float, hitFrom: Vector2 = Vector2.INF) -> float:
	if is_invincible():
		return stats.currentHP
	incomingDamage *= UpgradeManager.damage_taken_multiplier() # Resilience
	avatarWrapperNode.handle_hit_animation()
	global.activeCamera.shake(8.0)

	stats.currentHP -= incomingDamage
	if incomingDamage > 0.0:
		AchievementManager.register_player_damaged()
	global.add_damage_text(global_position, incomingDamage, 5)

	global.WORLD.audio_2d_play(hitAS, global_position, "game_world", randf_range(0.75, 1.1))
	global.vibrate_handheld(100, 0.1)

	if hitFrom.is_finite():
		var away: Vector2 = hitFrom.direction_to(global_position)
		if away == Vector2.ZERO:
			away = Vector2.RIGHT.rotated(randf() * TAU)
		knockBackVelocity = Vector2.ZERO   # one clean push, not added to an old one
		get_knocked_back(away, HIT_PUSH)
	_invincibleTime = HIT_INVINCIBLE_TIME

	got_hit.emit()

	if stats.currentHP <= 0.0:
		handle_death()
	return stats.currentHP


## Counts down the invincible moment and blinks Echo while it lasts.
func _update_invincibility(delta: float) -> void:
	if _invincibleTime <= 0.0:
		return
	_invincibleTime -= delta
	if _invincibleTime > 0.0:
		var on: bool = fmod(_invincibleTime * INVINCIBLE_BLINK_RATE, 1.0) < 0.5
		avatarWrapperNode.modulate.a = 1.0 if on else 0.35
	else:
		avatarWrapperNode.modulate.a = 1.0


func take_heal(regenHP: float) -> void:
	regenHP *= UpgradeManager.healing_multiplier() # Recovery
	stats.currentHP += regenHP
	global.add_damage_text(global_position, regenHP, 6)


func get_knocked_back(knockBackDirection: Vector2, knockBackIntensity: float = 0) -> void:
	knockBackVelocity += knockBackDirection * knockBackIntensity * 3


const REVIVE_SHOCKWAVE_RADIUS := 450.0
## Knockback for enemies right next to Echo / at the edge of the radius. An
## enemy slides about (push x 3)^2 / 1200 px: about 680 px near, 240 px far.
const REVIVE_SHOCKWAVE_PUSH_NEAR := 300.0   # was 240
const REVIVE_SHOCKWAVE_PUSH_FAR := 180.0    # was 140

## Called once the player revives: pushes every nearby enemy away so the
## player isn't surrounded the moment the world resumes. Knockback only.
func revive_shockwave() -> void:
	for enemy in get_tree().get_nodes_in_group("enemy"):
		if not is_instance_valid(enemy) or not enemy.has_method("get_knocked_back"):
			continue
		var distance: float = global_position.distance_to(enemy.global_position)
		if distance > REVIVE_SHOCKWAVE_RADIUS:
			continue
		var direction: Vector2 = global_position.direction_to(enemy.global_position)
		if direction == Vector2.ZERO:
			direction = Vector2.RIGHT.rotated(randf() * TAU)
		var push: float = lerpf(REVIVE_SHOCKWAVE_PUSH_NEAR, REVIVE_SHOCKWAVE_PUSH_FAR, distance / REVIVE_SHOCKWAVE_RADIUS)
		enemy.get_knocked_back(direction, push)

	var ring: Node2D = preload("res://Scripts/revive_shockwave.gd").new()
	ring.maxRadius = REVIVE_SHOCKWAVE_RADIUS
	ring.global_position = global_position
	global.WORLD.add_child(ring)

	global.activeCamera.shake(10.0)
	global.WORLD.audio_2d_play(preload("res://Assets/SFX/GravityBombImpact.wav"), global_position, "game_world")
	global.vibrate_handheld(150, 0.3)


## The open death screen, so a second call (from a caller that also checks
## the HP get_hit returns) doesn't stack another. It's freed on revive or
## Bail Out.
var _deathScreen: CanvasLayer = null

func handle_death() -> void:
	# A finished Standard or Quickplay run is already over; don't stack a death screen
	# on top of the completion results if both happen on the same frame.
	if global.runGoalReached or is_instance_valid(_deathScreen):
		return
	get_tree().paused = true
	
	# Show death screen
	_deathScreen = load("res://Scenes/HUD/death_screen.tscn").instantiate()
	global.WORLD.add_child(_deathScreen)


func _ready() -> void:
	weapon = get_node('VisualWrapper/WeaponSystem/Weapon')
	joyStick = get_node("/root/World/CanvasLayer/JoyStick")
	stats.hp_changed.connect(func(cHP: float, mHP: float):
		hp_changed.emit(cHP, mHP)
	)
	global.PLAYER = self
	_apply_permanent_upgrades()
	
	var cameraZoom: Vector2 = $Camera2D.zoom
	var windowDim: Vector2 = get_viewport_rect().size
	windowDim *= Vector2(1.0/cameraZoom.x, 1.0/cameraZoom.y)
	
	var imgDim: Vector2 = Vector2(400.0, 576.0)
	$MapBase.scale = windowDim / imgDim


## Bonuses from upgrades bought with Echoes on the Upgrades screen.
func _apply_permanent_upgrades() -> void:
	# Swiftness
	var speedMultiplier: float = (RUN_SPEED + UpgradeManager.move_speed_bonus()) / RUN_SPEED # Swiftness
	RUN_SPEED *= speedMultiplier
	WALK_SPEED *= speedMultiplier
	speed = RUN_SPEED
	
	# Vitality
	var bonusHP: float = UpgradeManager.max_hp_bonus()
	if bonusHP > 0.0:
		stats.increase_max_hp(bonusHP)
	
	# Regeneration: a quiet heal every few seconds (no floating number, the
	# amounts are tiny). Recovery boosts it like any other healing.
	if UpgradeManager.regeneration_per_tick() > 0.0:
		var regenTimer := Timer.new()
		regenTimer.wait_time = UpgradeManager.REGENERATION_INTERVAL
		regenTimer.autostart = true
		regenTimer.timeout.connect(func():
			if stats.currentHP > 0.0:
				stats.currentHP += UpgradeManager.regeneration_per_tick() * UpgradeManager.healing_multiplier()
		)
		add_child(regenTimer)


func _physics_process(_delta: float) -> void:
	joystickDirection = joyStick.output.direction
	
	if joystickDirection:
		velocity = speed * joystickDirection + knockBackVelocity
		directionFacing = selectedWeaponAimingTowards if isWalking else joystickDirection
	else:
		velocity = knockBackVelocity
		directionFacing = selectedWeaponAimingTowards
	
	avatarWrapperNode.scale = Vector2(sign(directionFacing.x), 1)
	move_and_slide()
	
	if knockBackVelocity:
		knockBackVelocity = knockBackVelocity.move_toward(Vector2.ZERO, knockBackDecay)

	_update_invincibility(_delta)
	if not _touchingEnemies.is_empty():
		_process_contact_damage(_delta)


func _on_hit_detection_area_body_entered(body: Node2D) -> void:
	if body.is_in_group("enemy"):
		_touchingEnemies.append(body)
		var incomingDamage: float = body.stats.damage
		if body.get("leaping") == true:   # enemy 4's leap
			if is_invincible():
				body.end_leap()
				return
			incomingDamage *= body.LEAP_DAMAGE_MULTIPLIER
			body.end_leap()
		_contact_hit(incomingDamage, body.global_position)


func _on_hit_detection_area_body_exited(body: Node2D) -> void:
	_touchingEnemies.erase(body)


func _contact_hit(incomingDamage: float, hitFrom: Vector2) -> void:
	if is_invincible():
		return   # the contact timer keeps running: it hits once this wears off
	_contactDamageTimer = CONTACT_DAMAGE_INTERVAL
	if get_hit(incomingDamage, hitFrom) <= 0:
		handle_death()


## Enemies that stay on Echo keep hurting: every CONTACT_DAMAGE_INTERVAL the
## hardest-hitting enemy still touching deals its damage again (not while
## Echo is invincible; then right as it ends). Runs only while something is
## touching.
func _process_contact_damage(delta: float) -> void:
	_contactDamageTimer -= delta
	if _contactDamageTimer > 0.0 or is_invincible():
		return
	var strongest: float = -1.0
	var hitter: Node2D = null
	var i: int = _touchingEnemies.size() - 1
	while i >= 0:
		var e = _touchingEnemies[i]
		if not is_instance_valid(e):
			_touchingEnemies.remove_at(i)
		elif not e.get("dead") and not e.get("shrinking") and e.stats.damage > strongest:
			strongest = e.stats.damage
			hitter = e
		i -= 1
	if hitter:
		_contact_hit(strongest, hitter.global_position)
