class_name WildfireTrail
extends Node

## The burning ground a storm leaves behind once it has caught fire from a
## burning enemy (Wild Fire, see on_run_features.gd). Its path keeps burning
## for BURN_TIME: flames rise along it (the burn system's own flames), and any
## enemy inside catches fire, a normal burn. Unlike a fiery field, the ground
## itself deals no hits. One per storm (tornado.gd), reused every flight.
##
## Cost: a point every STEP px of path; every CHECK_EVERY s each live point
## asks for the enemies within RADIUS (about 20 points a trail).

const BURN_TIME: float = 2.5
const STEP: float = 40.0
const RADIUS: float = 55.0
const CHECK_EVERY: float = 0.2
const BURN_DAMAGE: float = 3.0
## Flames a second per point of path (a burning enemy has 32), and their size
## next to a burning enemy's.
const FLAMES_PER_SECOND: float = 30.0
const FLAME_SIZE: float = 2.0

## [position, age] per point of path, oldest first.
var _points: Array = []
var _last: Vector2
var _check: float = 0.0
var _flame_debt: float = 0.0


## The storm is at `at` and burning: lays path up to here.
func follow(at: Vector2) -> void:
	if _points.is_empty() or _last.distance_to(at) >= STEP:
		_points.append([at, 0.0])
		_last = at
	set_process(true)


func _ready() -> void:
	set_process(false)


func _process(delta: float) -> void:
	while not _points.is_empty() and _points[0][1] + delta >= BURN_TIME:
		_points.pop_front()
	if _points.is_empty():
		set_process(false)
		return
	for point in _points:
		point[1] += delta

	var burn: BurnSystem = global.WORLD.burnSystem
	_flame_debt += delta * FLAMES_PER_SECOND
	while _flame_debt >= 1.0:
		_flame_debt -= 1.0
		for point in _points:
			burn.spawn_ground_flame(point[0], RADIUS * 0.7, FLAME_SIZE)

	_check += delta
	if _check < CHECK_EVERY:
		return
	_check = 0.0
	var detector: BodyDetect = global.DETECTOR
	var none: Array[RID] = []
	for point in _points:
		for enemy in detector.get_all_enemies_from(point[0], none, RADIUS):
			# Already burning: the fire keeps it burning, no extra stacks. A
			# frozen enemy melts (burn_inflict).
			if not enemy.marks.has('burn'):
				global.ON_RUN_FEATURES.burn_inflict(enemy, BURN_DAMAGE)
