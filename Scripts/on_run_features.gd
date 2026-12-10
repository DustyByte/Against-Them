static var freezeBP: PackedScene = global.FREQUENT_EFFECTS_BLUEPRINTS.FREEZE


## Elemental reactions: the world's own physics, always on (no option needed).
## Order matters:
## - Overload: lightning striking a burning enemy deals extra damage.
## - Superconduct: lightning striking a frozen enemy deals extra damage.
## - Melt: fire reaching a frozen enemy thaws it in a burst of damage (the
##   fire goes into the ice: no burn).
## - Freezing a burning enemy puts the fire out; freezing a bleeding one stops
##   the bleeding.
## - Wild Fire: a storm passing through a burning enemy catches fire and
##   leaves burning ground behind it (tornado.gd, wildfire_trail.gd).
## Each reaction's damage shows in its own colour (global.DAMAGE_TYPES).
const OVERLOAD_MULTIPLIER: float = 1.7
const SUPERCONDUCT_MULTIPLIER: float = 1.5
## Melt deals this many times the whole burn the fire would have done.
const MELT_MULTIPLIER: float = 1.5


## `source` credits kills for achievements: Lightning Strike / Hexa Snail by default.
static func lightning_strike(target: CharacterBody2D, damage: float, toChainAmount: int = 0, source: StringName = &"lightning") -> void:
	var targetGlobalPosition: Vector2 = target.global_position
	var playerActiveModifiers: Dictionary = global.PLAYER.stats.activeModifiers
	var world: Node2D = global.WORLD
	var detector: BodyDetect = global.DETECTOR
	
	Lightning.strike(targetGlobalPosition)
	
	_lightning_hit(target, damage, targetGlobalPosition, source, playerActiveModifiers, world, detector)
	var enemiesHit: int = 1
	
	if toChainAmount:
		var toBeExcluded: Array[RID] = [target.get_rid()]
		var prevEnemy: CharacterBody2D = target
		var nextEnemy: CharacterBody2D = null
		var tree: SceneTree = global.get_tree()
		for i in range(1, toChainAmount+1):
			var prevEnemyGlobalPosition: Vector2 = prevEnemy.global_position
			nextEnemy = detector.get_nearest_enemy_or_null_from(prevEnemyGlobalPosition, toBeExcluded, 300)
			if not nextEnemy:
				break
			
			damage *= playerActiveModifiers.lightningStats.chainDamageRetention
			var nextEnemyGlobalPosition: Vector2 = nextEnemy.global_position
			Lightning.chain(prevEnemyGlobalPosition, nextEnemyGlobalPosition, i)
			
			_lightning_hit(nextEnemy, damage, nextEnemyGlobalPosition, source, playerActiveModifiers, world, detector)
			enemiesHit += 1
			AchievementManager.register_lightning_chain_hits(enemiesHit)
			
			toBeExcluded.append(nextEnemy.get_rid())
			prevEnemy = nextEnemy
			
			await tree.create_timer(0.1, false).timeout


## One lightning hit, then its reaction with what the enemy carries: Overload
## on a burning enemy (and Overload Explosion if it dies), Superconduct on a
## frozen one. Checked before the hit, so a killing hit still reacts.
static func _lightning_hit(enemy: CharacterBody2D, damage: float, at: Vector2, source: StringName, mods: Dictionary, world: Node2D, detector: BodyDetect) -> void:
	var burning: bool = enemy.marks.has('burn')
	var frozen: bool = enemy.marks.has('freeze')
	AchievementManager.hit(enemy, damage, source)
	global.add_damage_text(at, damage, global.DAMAGE_TYPES.ELECTRO)
	if burning:
		var oDmg: float = OVERLOAD_MULTIPLIER * damage
		var enemyJustDied: bool = AchievementManager.hit(enemy, oDmg, source) <= 0.0
		if mods.has('overloadExplosion') and enemyJustDied and not enemy.is_in_group("explodable"):
			overload_explode(enemy, oDmg * mods.overloadExplosionMult, at, world, detector, source)
		global.add_damage_text(at, oDmg, global.DAMAGE_TYPES.OVERLOAD, true)
	elif frozen:
		var sDmg: float = SUPERCONDUCT_MULTIPLIER * damage
		AchievementManager.hit(enemy, sDmg, source)
		global.add_damage_text(at, sDmg, global.DAMAGE_TYPES.SUPERCONDUCT, true)


## `durationMultiplier` lengthens the burn (Torcher's Lingering Flame).
## Adds a burn stack to `on` (see burn_system.gd), unless it is frozen: then
## the fire melts the ice instead (Melt).
static func burn_inflict(on: CharacterBody2D, damage: float = 3.0, durationMultiplier: float = 1.0) -> void:
	if on.get("dead") == true:
		return
	if on.marks.has('freeze') and is_instance_valid(on.freezeEffect):
		var mDmg: float = damage * BurnSystem.LIFETIME_TOTAL_BURN * maxf(durationMultiplier, 1.0) * MELT_MULTIPLIER
		on.freezeEffect.thaw()
		global.add_damage_text(on.global_position, mDmg, global.DAMAGE_TYPES.MELT, true)
		AchievementManager.hit(on, mDmg, &"burn")
		return
	global.WORLD.burnSystem.inflict(on, damage, durationMultiplier)
	AchievementManager.register_burn_applied()


## Freezing puts out a burn and stops bleeding (all their stacks).
static func freeze_inflict(on: CharacterBody2D, duration: float = 2.0) -> void:
	# A dying enemy can't be frozen: the freeze would swap its material and
	# hide its death animation.
	if on.asBoss or on.get("dead") == true or on.get("shrinking") == true:
		return
	
	global.WORLD.burnSystem.extinguish(on)
	global.WORLD.bleedSystem.cure(on)
	
	if is_instance_valid(on.freezeEffect) and not on.freezeEffect.is_queued_for_deletion():
		on.freezeEffect.add_duration(duration)
		return
	
	var freeze: Freeze = freezeBP.instantiate()
	AchievementManager.register_freeze_applied()
	freeze.setup(duration)
	on.freezeEffect = freeze
	on.add_child(freeze)


## Adds a bleed stack to `on` (see bleed_system.gd).
static func bleed_inflict(on: CharacterBody2D, damage: float) -> void:
	global.WORLD.bleedSystem.inflict(on, damage)


static func overload_explode(target: CharacterBody2D, oeDmg: float, targetGlobalPosition: Vector2, whereToAddChild: Node2D, detector: BodyDetect, source: StringName = &"lightning") -> void:
	await whereToAddChild.get_tree().process_frame
	global.WORLD.explosionPool.play(targetGlobalPosition, false, Color.LIGHT_CORAL)
	
	var enemies: Array[CharacterBody2D] = detector.get_all_enemies_from(targetGlobalPosition, [target.get_rid()], 150.0)
	AchievementManager.push_source(source)
	AchievementManager.begin_explosion()
	for enemy in enemies:
		enemy.get_hit(oeDmg)
		global.add_damage_text(enemy.global_position, oeDmg, global.DAMAGE_TYPES.OVERLOAD)
	AchievementManager.end_explosion()
	AchievementManager.pop_source()
