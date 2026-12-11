class_name StarOrbital
extends Node2D

var starBP: PackedScene = preload("res://Scenes/Allies&Summons/star.tscn")
var anomalyBP: PackedScene = preload("res://Scenes/Allies&Summons/anomaly.tscn")
var summonFlags: Node2D = null
var player: CharacterBody2D = null
var stats: Dictionary = {}
var rotationRate: float = 0.0
var radius: float = 100.0
## The stars orbit this much further out than the outermost summon orbit.
const ORBIT_EXTRA: float = 80.0
## How much More Fusions have widened the orbit (kept when the summon orbit
## changes underneath).
var _fusionGrowth: float = 0.0
## The black hole (Anomaly) orbits this much further out than the stars did:
## it glides out there once it has formed.
const BLACK_HOLE_ORBIT_EXTRA: float = 60.0
var _blackHoleGrowth: float = 0.0
var nowAsBH: bool = false
var currentScaleStar: Vector2 = Vector2.ONE

## Embers trailing off the stars: one emitter for all of them (one draw, no
## per-frame work), emitting around each star's spot. This node turns with the
## orbit, so the spots stay put in its space and only change when a star is
## added, the orbit widens or the stars grow. Particles are left in the world,
## so they trail behind as the stars move on.
const EMBERS_BP: PackedScene = preload("res://Scenes/Allies&Summons/star_embers.tscn")
const EMBERS_PER_STAR: int = 14
const EMBER_SPOTS: int = 6          # points round each star to emit from
const EMBER_SPOT_RADIUS: float = 8.0
const EMBER_SCALE_MIN: float = 0.35
const EMBER_SCALE_MAX: float = 0.7
var _embers: CPUParticles2D = null

## More Fusion: picked at most MAX_FUSIONS times (the last opens Anomaly).
## Each grows the stars by FUSION_GROWTH, so the last pick lands on the full
## size (2.73x, found by play-testing) and the hottest colour.
const MAX_FUSIONS: int = 5
const FULL_FUSION_SIZE: float = 2.73
const FUSION_GROWTH: float = 1.2223   # FULL_FUSION_SIZE ^ (1 / MAX_FUSIONS): +22% a pick
## Colour by temperature, as real stars: heat goes up evenly with each fusion,
## orange -> yellow -> white -> blue-white -> purple-blue at the last.
var heat: float = 0.0
## Embers at the cool and hot ends; mixed to the stars' heat.
const EMBER_RAMP_COOL: PackedColorArray = [Color(1, 0.92, 0.55, 1), Color(1, 0.55, 0.12, 0.9), Color(0.8, 0.15, 0.02, 0)]
const EMBER_RAMP_WARM: PackedColorArray = [Color(1, 1, 0.92, 1), Color(1, 0.85, 0.5, 0.9), Color(0.9, 0.45, 0.15, 0)]
const EMBER_RAMP_HOT: PackedColorArray = [Color(0.93, 0.92, 1, 1), Color(0.58, 0.55, 1, 0.9), Color(0.32, 0.15, 0.85, 0)]


func _ember_ramp() -> Gradient:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
	var from: PackedColorArray = EMBER_RAMP_COOL if heat < 0.5 else EMBER_RAMP_WARM
	var to: PackedColorArray = EMBER_RAMP_WARM if heat < 0.5 else EMBER_RAMP_HOT
	var k: float = heat * 2.0 - (0.0 if heat < 0.5 else 1.0)
	var colors := PackedColorArray()
	for i in 3:
		colors.append(from[i].lerp(to[i], k))
	g.colors = colors
	return g


## Stars and the black hole: everything here but the embers and shock rings.
func _orbiters() -> Array:
	return get_children().filter(func(c): return c != _embers and not c is Line2D)


func _refresh_embers() -> void:
	if nowAsBH:
		if _embers:
			_embers.emitting = false
		return
	var points := PackedVector2Array()
	var count: int = 0
	for c in get_children():
		if c is Star:
			count += 1
			var spot_r: float = EMBER_SPOT_RADIUS * c.scale.x
			for k in EMBER_SPOTS:
				points.append(c.position + Vector2.from_angle(TAU * k / EMBER_SPOTS) * spot_r)
	if count == 0:
		return
	if _embers == null:
		_embers = EMBERS_BP.instantiate()
		add_child(_embers)
		move_child(_embers, 0)   # under the stars
	_embers.emission_points = points
	# Bigger stars (More Fusion) shed bigger embers.
	_embers.scale_amount_min = EMBER_SCALE_MIN * currentScaleStar.x
	_embers.scale_amount_max = EMBER_SCALE_MAX * currentScaleStar.x
	_embers.color_ramp = _ember_ramp()
	if _embers.amount != EMBERS_PER_STAR * count:   # setting it restarts the emitter
		_embers.amount = EMBERS_PER_STAR * count


func add_starand_adjust_position() -> void:
	var star := anomalyBP.instantiate() if nowAsBH else starBP.instantiate()
	if star is Star:
		star.scale = currentScaleStar
		star.setup(stats)
		star.set_heat(heat)
	add_child(star)
	
	var stars: Array = _orbiters()
	var thetaBetweenEach: float = TAU / stars.size()
	
	for index in range(stars.size()):
		stars[index].position = Vector2.LEFT.rotated(thetaBetweenEach * index) * radius
	_refresh_embers()


func update_radius(updatedRadius: float) -> void:
	radius = updatedRadius + ORBIT_EXTRA + _fusionGrowth + _blackHoleGrowth
	
	for child in _orbiters():
		var direction: Vector2 = child.position.normalized()
		child.position = direction * radius
	_refresh_embers()


func collapse_all_stars_into_blackhole() -> void:
	merge_stars_into_blackhole()


## Anomaly: every star races round the orbit to the first star's spot, heating
## up (growing) and speeding up as it goes, and they smash together - a flash,
## a shock ring, a shake - leaving one black hole that orbits like a star did.
const MERGE_TIME: float = 0.6
const IMPACT_RING_RADIUS: float = 95.0

func merge_stars_into_blackhole() -> void:
	nowAsBH = true
	_refresh_embers()   # stops them; the stars race off their spots
	var stars: Array = get_children().filter(func(c): return c is Star)
	if stars.is_empty():
		return
	var meet_angle: float = stars[0].position.angle()
	var tween: Tween = create_tween().set_parallel()
	for star in stars:
		var from_angle: float = star.position.angle()
		var base_scale: Vector2 = star.scale
		tween.tween_method(func(v: float):
			if not is_instance_valid(star):
				return
			var a: float = lerp_angle(from_angle, meet_angle, v)
			star.position = Vector2.from_angle(a) * radius * (1.0 - 0.12 * sin(v * PI))
			star.scale = base_scale * (1.0 + 0.35 * v)
			star.rotation += 0.25 * v,
			0.0, 1.0, MERGE_TIME).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.chain().tween_callback(_on_stars_collided.bind(stars, Vector2.from_angle(meet_angle) * radius))


func _on_stars_collided(stars: Array, at: Vector2) -> void:
	for star in stars:
		if is_instance_valid(star):
			star.queue_free()
	global.activeCamera.shake(9.0)
	global.WORLD.audio_play(preload("res://Assets/SFX/GranularExplosion.wav"), "game_world", 0.6)

	# Shock ring: a circle that bursts out and fades.
	var ring := Line2D.new()
	ring.width = 6.0
	ring.default_color = Color(0.85, 0.75, 1.0, 0.9)
	ring.position = at
	add_child(ring)
	var ring_tween: Tween = create_tween().set_parallel()
	ring_tween.tween_method(func(r: float):
		var points := PackedVector2Array()
		for k in 41:
			points.append(Vector2.from_angle(TAU * k / 40.0) * r)
		ring.points = points,
		8.0, IMPACT_RING_RADIUS, 0.35).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	ring_tween.tween_property(ring, "width", 0.5, 0.35)
	ring_tween.tween_property(ring, "modulate:a", 0.0, 0.35)
	ring_tween.chain().tween_callback(ring.queue_free)

	# The black hole: bursts in a little too big, then settles.
	var hole: Node2D = anomalyBP.instantiate()
	hole.position = at
	hole.scale = Vector2.ZERO
	add_child(hole)
	var hole_tween: Tween = create_tween()
	hole_tween.tween_property(hole, "scale", Vector2.ONE * 1.3, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	hole_tween.tween_property(hole, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_SINE)
	# Then out to its own, wider orbit.
	_blackHoleGrowth = BLACK_HOLE_ORBIT_EXTRA
	radius += BLACK_HOLE_ORBIT_EXTRA
	hole_tween.tween_property(hole, "position", at.normalized() * radius, 0.45).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


## One More Fusion pick (count = picks so far, 1..MAX_FUSIONS).
func fuse(count: int) -> void:
	heat = clampf(float(count) / MAX_FUSIONS, 0.0, 1.0)
	increase_all_star_size(FUSION_GROWTH)


func increase_all_star_size(mult: float) -> void:
	var stars: Array = _orbiters()
	var dir: Vector2
	if not nowAsBH:
		_fusionGrowth += 7.0
		radius += 7.0
	currentScaleStar = stars[0].scale * mult
	for star in stars:
		star.scale = currentScaleStar
		if star is Star:
			star.set_heat(heat)
		dir = star.position.normalized()
		star.position = dir * radius
	_refresh_embers()


func _ready() -> void:
	# Each star sorts by its own height in the y-sorted world, so one above
	# Echo (further away) passes behind them and one below passes in front;
	# the same against enemies and rocks.
	y_sort_enabled = true
	player = $'..'
	summonFlags = $'..'/SummonFlags
	
	stats = player.stats.activeModifiers.starStats
	
	summonFlags.outerMostOrbitalRadiusChanged.connect(update_radius)
	radius = summonFlags.currentOuterMostOrbitalRadius + ORBIT_EXTRA


func _process(delta: float) -> void:
	rotation += delta / stats.cd
