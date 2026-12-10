class_name Tornado
extends Area2D

const BASE_SPEED: float = 300.0
## Least time between two storms leaving Echo, so several storms never fly
## stacked as one (they all aim at the same nearest enemy).
const MIN_LAUNCH_GAP: float = 0.25

static var _lastLaunchMs: int = -100000
## Wild Fire (on_run_features.gd): passing through a burning enemy sets the
## storm on fire for the rest of its flight. It glows like fire and leaves
## burning ground behind it (wildfire_trail.gd); its own hits show in the Wild
## Fire colour.
const FIRE_PARTICLES := Color(1.0, 0.55, 0.18)
const FIRE_LINES := Color(1.0, 0.42, 0.12)
var onFire: bool = false
var _trail: WildfireTrail = null
var _linesMaterial: ShaderMaterial
var _calmLines: Color

@onready var particles: GPUParticles2D = $GPUParticles2D
@onready var onRunFeatures: Script = global.ON_RUN_FEATURES
@onready var player: Player = global.PLAYER

var direction: Vector2 = Vector2.ZERO
var lifeTime: float = 4.0
var time: float = 0.0 # in sec
var stats: Dictionary = {}
var hasFreeze: bool = false


func init(startFromGlobal: Vector2, givenDirection: Vector2, givenStats: Dictionary) -> void:
	global_position = startFromGlobal
	direction = givenDirection
	stats = givenStats
	
	dirWSpeed = direction * BASE_SPEED


func respawn() -> void:
	var waitMs: int = _lastLaunchMs + int(MIN_LAUNCH_GAP * 1000.0) - Time.get_ticks_msec()
	if waitMs > 0:   # another storm just left: follow it a moment later
		get_tree().create_timer(waitMs / 1000.0, false).timeout.connect(respawn)
		return
	_lastLaunchMs = Time.get_ticks_msec()
	var nearestEnemy = player.get_nearest_attackable_or_null()
	var playerGlobalPosition: Vector2 = player.global_position
	
	time = 0.0
	_set_on_fire(false)
	global_position = playerGlobalPosition
	visible = true
	set_deferred(&"monitoring", true)
	particles.lifetime = 1.9
	particles.emitting = true
	
	if nearestEnemy:
		direction = playerGlobalPosition.direction_to(nearestEnemy.global_position)
	else:
		direction = Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)).normalized()
	dirWSpeed = direction * BASE_SPEED
	set_process(true)


## Between passes the storm is gone: hidden, still, and its hit area off, so
## nothing walking through the spot where it vanished gets hit.
func deactivate() -> void:
	set_deferred(&"monitoring", false)
	visible = false
	particles.emitting = false
	particles.lifetime = 0.01
	set_process(false)


func handle_hit_connect(body: Node2D) -> void:
	var d: float = stats.damage
	# Wind meets fire first: the storm catches it, then its cold may put the
	# enemy's own fire out.
	if not onFire and body.marks.has('burn'):
		_set_on_fire(true)
	if hasFreeze or stats.has('freeze'):   # freeze first, so a killing hit shatters
		hasFreeze = true
		onRunFeatures.freeze_inflict(body)
	AchievementManager.hit(body, d, &"silver_storm")
	global.add_damage_text(body.global_position, d, global.DAMAGE_TYPES.WILD_FIRE if onFire else global.DAMAGE_TYPES.FROST, onFire)
	# Lightning Storm: a chance per hit (20% a pick, read live so new picks apply).
	if randf() < stats.get('lightning', 0.0):
		onRunFeatures.lightning_strike(body, d, 0, &"silver_storm")


func _set_on_fire(burning: bool) -> void:
	onFire = burning
	particles.modulate = FIRE_PARTICLES if burning else Color.WHITE
	_linesMaterial.set_shader_parameter(&"baseColor", FIRE_LINES if burning else _calmLines)
	if burning:
		_trail.follow(global_position)


func _ready() -> void:
	body_entered.connect(handle_hit_connect)
	_linesMaterial = $Wrapper.material
	_calmLines = _linesMaterial.get_shader_parameter(&"baseColor")
	_trail = WildfireTrail.new()
	global.WORLD.add_child.call_deferred(_trail)


var dirWSpeed: Vector2
func _process(delta: float) -> void:
	position += delta * dirWSpeed
	if onFire:
		_trail.follow(global_position)
	
	time += delta
	if time >= lifeTime:
		# Paused with the game (level-up menus): a cooldown that ran on while
		# paused let every waiting storm come back in the same frame, stacked.
		get_tree().create_timer(stats.cd, false).timeout.connect(respawn)
		deactivate()
