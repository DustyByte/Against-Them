class_name  Star
extends Area2D

const DAMAGE_TYPE: int = global.DAMAGE_TYPES.INFERNO
const ON_RUN_FEATURES: Script = global.ON_RUN_FEATURES
var stats: Dictionary = {}
var scaleRightBefCollapse: Vector2
var lightTexture: Texture = preload("res://Assets/Shader Textures/ExplosionLight32.png")
#var light: PointLight2D = null
@export var scaleCollapseCurve: Curve =  null
@export var lightCollapseCurve: Curve =  null


## The star's look is in Shaders/star.gdshader; the sprite's modulate passes it
## this star's own phase (r), its heat (g = 1 - heat: colour by temperature)
## and the hit flash (b = 1 - flash).
@onready var _sprite: Sprite2D = $Star
var _flashTween: Tween = null
const FLASH_TIME: float = 0.2
const HEAT_CHANGE_TIME: float = 0.8
var _heat: float = 0.0


func _ready() -> void:
	_sprite.modulate.r = randf()   # so stars don't flare in step
	_sprite.modulate.g = 1.0 - _heat
	body_exited.connect(_on_enemy_exited)
	set_physics_process(false)


## 0 = orange (cool) .. 1 = blue (hot). Eases to the new colour once in play.
func set_heat(heat: float) -> void:
	_heat = heat
	if _sprite == null:   # not in the tree yet: _ready() applies it
		return
	var tween := create_tween()
	tween.tween_property(_sprite, "modulate:g", 1.0 - heat, HEAT_CHANGE_TIME).set_trans(Tween.TRANS_SINE)


func setup(statsGiven: Dictionary) -> void:
	stats = statsGiven


## Burns whatever it touches: a hit on contact, then another every
## HIT_INTERVAL for as long as the enemy stays in it (the same rate the black
## hole drains a boss at). Only runs while something is touching.
const HIT_INTERVAL: float = Anomaly.DRAIN_INTERVAL
var _touching: Dictionary = {}   # enemy -> seconds until its next hit


func _on_enemy_entered(enemy: Node2D) -> void:
	if _touching.has(enemy):
		return
	_touching[enemy] = HIT_INTERVAL
	_hit(enemy)
	set_physics_process(true)


func _on_enemy_exited(enemy: Node2D) -> void:
	_touching.erase(enemy)
	if _touching.is_empty():
		set_physics_process(false)


func _physics_process(delta: float) -> void:
	for enemy in _touching.keys():
		if not is_instance_valid(enemy) or enemy.get("dead") == true:
			_touching.erase(enemy)
			continue
		var left: float = _touching[enemy] - delta
		if left <= 0.0:
			left += HIT_INTERVAL
			_hit(enemy)
		_touching[enemy] = left
	if _touching.is_empty():
		set_physics_process(false)


func _hit(enemy: Node2D) -> void:
	var d: float = stats.damage
	AchievementManager.hit(enemy, d, &"star")
	global.add_damage_text(enemy.global_position, d , DAMAGE_TYPE)
	ON_RUN_FEATURES.burn_inflict(enemy, stats.burnDamage)
	_flash()


## Flares up for a moment on a hit, then settles back.
func _flash() -> void:
	if _flashTween:
		_flashTween.kill()
	_sprite.modulate.b = 0.0
	_flashTween = create_tween()
	_flashTween.tween_property(_sprite, "modulate:b", 1.0, FLASH_TIME)


func collapse_method(val: float) -> void:
	scale = scaleRightBefCollapse * scaleCollapseCurve.sample_baked(val)
	#light.energy = 8.0 * lightCollapseCurve.sample_baked(val)


func handle_collapse_finish() -> void:
	var anomaly: Anomaly = load("res://Scenes/Allies&Summons/anomaly.tscn").instantiate()
	add_sibling.call_deferred(anomaly)
	anomaly.position = position
	set_process(false)
	
	var tween: Tween = get_tree().create_tween()
	var anomaly_appear_method: Callable = func(val: float):
		anomaly.scale = Vector2.ONE * scaleCollapseCurve.sample_baked(val)
	tween.tween_method(anomaly_appear_method, 1.0, 0.0, 0.2)
	tween.finished.connect(queue_free)


func collapse() -> void:
	#light = PointLight2D.new()
	#light.texture = lightTexture
	#light.texture_scale = 6.0
	#light.energy = 0.0
	scaleRightBefCollapse = scale
	#add_child(light)
	
	var tween: Tween = get_tree().create_tween()
	tween.tween_method(collapse_method, 0.0, 1.0, 0.33)
	tween.finished.connect(handle_collapse_finish)
