extends Node2D

## Surge's shot: a shockwave that rolls out of the muzzle in a cone. Every
## enemy the front passes over (once each) takes the damage, is pushed straight
## away from the muzzle and stunned. It goes through everything and stays where
## it was fired (it doesn't follow Echo). Bosses are pushed and hurt, not stunned.

const SHADER: Shader = preload("res://Shaders/surge_wave.gdshader")
const RANGE: float = 520.0
const HALF_ANGLE: float = deg_to_rad(34.0)
const DURATION: float = 0.42
const STUN_TIME: float = 1.2

var shotDirection: Vector2 = Vector2.RIGHT
var carryingDamage: float = 0.0
var carryingKnockBackIntensity: float = 0.0
var _t: float = 0.0
var _hit: Array[RID] = []
var _stunned: int = 0   # for the Surge achievements
var _mat: ShaderMaterial


func init(givenShotDirection: Vector2, barrelGlobalAt: Vector2, givenDamage: float, givenKnockBackIntensity: float, _excessSpeed: float = 0.0) -> void:
	shotDirection = givenShotDirection.normalized()
	carryingDamage = givenDamage
	carryingKnockBackIntensity = givenKnockBackIntensity
	rotation = shotDirection.angle()
	global_position = barrelGlobalAt


func _ready() -> void:
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	_mat.set_shader_parameter(&"half_angle", HALF_ANGLE)
	material = _mat
	z_index = 2


func _process(delta: float) -> void:
	_t += delta
	var k: float = clampf(_t / DURATION, 0.0, 1.0)
	var r: float = RANGE * (1.0 - pow(1.0 - k, 2.2))   # fast out, easing off
	_mat.set_shader_parameter(&"radius", r)
	_mat.set_shader_parameter(&"fade", 1.0 - k * k)
	_sweep(r)
	if k >= 1.0:
		AchievementManager.register_surge_shot(_stunned)
		queue_free()


## Hits what the front has reached since the last frame.
func _sweep(r: float) -> void:
	if r <= 0.0:
		return
	var enemies: Array[CharacterBody2D] = global.DETECTOR.get_all_enemies_from(global_position, _hit, r)
	for enemy in enemies:
		if not is_instance_valid(enemy) or enemy.get("dead") == true:
			continue
		var to: Vector2 = enemy.global_position - global_position
		var slack: float = asin(clampf(enemy.get("crowdRadius") / maxf(to.length(), 1.0), 0.0, 1.0)) if enemy.get("crowdRadius") != null else 0.0
		if absf(shotDirection.angle_to(to)) > HALF_ANGLE + slack:
			continue
		_hit.append(enemy.get_rid())
		var away: Vector2 = to.normalized() if to != Vector2.ZERO else shotDirection
		enemy.get_knocked_back(away, carryingKnockBackIntensity)
		global.add_damage_text(enemy.global_position, carryingDamage, global.DAMAGE_TYPES.PHYSICAL)
		# Damage first: a shot that kills isn't a kill of a stunned enemy.
		AchievementManager.hit(enemy, carryingDamage, &"surge")
		if global.WORLD.stunSystem.inflict(enemy, STUN_TIME):   # skips the dead
			_stunned += 1


func _draw() -> void:
	# One rect over the cone; the shader draws the wave in it.
	var reach: float = RANGE + 30.0
	var w: float = reach * sin(HALF_ANGLE) + 10.0
	draw_rect(Rect2(0.0, -w, reach, w * 2.0), Color.WHITE)
