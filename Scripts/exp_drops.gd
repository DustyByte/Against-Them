class_name ExpDrops
extends MultiMeshInstance2D

## Every EXP drop of the run, kept as plain data and drawn by this one
## MultiMesh: drop slot i is MultiMesh instance i. Before, each drop was its own
## Area2D node, so long runs piled up thousands of physics shapes and nodes.
##
## Enemies call add() when they die (bosses call spray_boss(), which throws a
## burst of drops out around them); the player's ExpManagementSystem calls
## update_pickup() every frame. Drops resting on the ground are indexed in a
## grid of CELL-sized cells, so finding the ones in reach only looks at the
## few cells around the player.
##
## Drops being pulled in draw a short comet tail behind them: a second
## MultiMesh (_trails) with one tapered, fading quad per slot, shown only while
## that drop flies. One extra transform per flying drop per frame, no shader.

const CELL: float = 128.0
## Fixed capacity: allocated once at startup. Reallocating a MultiMesh and then
## writing instances through two different paths caused corruption on Android,
## so the buffer is never grown after _ready(). When every slot is in use, new
## drops are simply skipped until one is collected.
const CAPACITY: int = 8192
const DROP_ROTATION: float = 0.78539816339   # the square quad is drawn as a diamond
const DROP_RADIUS: float = 5.0               # as the old drop's collision circle
const COLLECT_DISTANCE_SQ: float = 400.0     # collected within 20 px
const HIDDEN := Transform2D(Vector2.ZERO, Vector2.ZERO, Vector2.ZERO)

var _rid: RID
var _capacity: int = 0
var _used: int = 0                      # slots below this have been handed out
var _free: PackedInt32Array = []        # handed-out slots now empty again
var _pos: PackedVector2Array = []
var _amount: PackedFloat32Array = []
var _color: PackedColorArray = []
var _cells: Dictionary = {}             # Vector2i -> Array of resting slots
var _flying: PackedInt32Array = []      # slots being pulled towards the player
var _flyAge: PackedFloat32Array = []    # seconds each slot has been flying (grows its tail)
## Drops pulled by a Magnetar (magnetar.gd) come from anywhere on the field,
## so they don't crawl in at the pickup speed: they accelerate at
## MAGNET_ACCEL up to MAGNET_MAX_SPEED (a drop 4,000 px out arrives in ~2 s).
var _magnet: PackedByteArray = []
const MAGNET_ACCEL: float = 2600.0
const MAGNET_MAX_SPEED: float = 3600.0
var _trails: MultiMeshInstance2D = null
var _trailRid: RID
const TRAIL_LENGTH: float = 40.0        # px, once fully grown (was 30)
const TRAIL_WIDTH: float = 9.0          # (was 6)
const TRAIL_GROW_TIME: float = 0.08     # the tail stretches out instead of popping in
## A drop swells to this size while it's pulled in (over TRAIL_GROW_TIME), so
## the pull reads as a snap of energy, not a dot sliding along.
const FLYING_DROP_SCALE: float = 1.6

## A boss's spray: drops leave its spot one after another over SPRAY_TIME and
## each hops out to a spot inside a circle of SPRAY_RADIUS, landing after
## HOP_TIME (only then can it be picked up).
const SPRAY_TIME: float = 0.7
const SPRAY_RADIUS: float = 170.0
const HOP_TIME: float = 0.35
const HOP_HEIGHT: float = 46.0
## Boss drops: BOSS_DROPS at the first boss wave, BOSS_DROPS_STEP more every
## 5 waves after. About BOSS_TYPE_2_SHARE of them are type 2, some type 3
## from BOSS_TYPE_3_WAVE (see below), the rest type 1.
const BOSS_DROPS: int = 30
const BOSS_DROPS_STEP: int = 5
const BOSS_TYPE_2_SHARE: float = 0.2
## Type 3 in a boss's spray: none before BOSS_TYPE_3_WAVE, then a share of
## the spray rising from BOSS_TYPE_3_SHARE.x there to .y by BOSS_TYPE_3_FULL_WAVE.
const BOSS_TYPE_3_WAVE: int = 10
const BOSS_TYPE_3_FULL_WAVE: int = 35
const BOSS_TYPE_3_SHARE := Vector2(0.10, 0.25)
## Ordinary enemies that drop type 2 (types 3, 4, 5, 7) drop a type 3 instead
## with a chance rising from TYPE_3_CHANCE.x at wave 1 to .y by TYPE_3_FULL_WAVE.
const TYPE_3_CHANCE := Vector2(0.01, 0.06)
const TYPE_3_FULL_WAVE: int = 50
var _sprays: Array = []     # [origin, targets (PackedVector2Array), types (Array), next, timer]
var _hops: Array = []       # [slot, from, to, age]


func _ready() -> void:
	_rid = multimesh.get_rid()
	_capacity = CAPACITY
	_pos.resize(_capacity)
	_amount.resize(_capacity)
	_color.resize(_capacity)
	_flyAge.resize(_capacity)
	_magnet.resize(_capacity)
	multimesh.instance_count = _capacity

	# Initialise every slot through the same per-instance API used at runtime.
	# No raw buffer uploads, no reallocation, and no reliance on zeroed memory.
	for i in _capacity:
		RenderingServer.multimesh_instance_set_transform_2d(_rid, i, HIDDEN)
		RenderingServer.multimesh_instance_set_color(_rid, i, Color(0.0, 0.0, 0.0, 0.0))

	_make_trails()
	# Draw every slot from the start but never change the count: unused slots
	# have a zero transform. Changing visible_instance_count while writing
	# instances crashed the Compatibility renderer in earlier builds.
	RenderingServer.multimesh_set_visible_instances(_rid, _capacity)
	RenderingServer.multimesh_set_visible_instances(_trailRid, _capacity)
	set_process(false)   # only while a boss's drops are flying out


## Drops EXP of `type` (one of global.EXP_DROP_TYPES) at `at`.
func add(at: Vector2, type: Dictionary) -> void:
	global.WORLD.echoDrops.roll(at)   # every kill may also leave an Echo
	var slot: int = _take_slot(at, type)
	if slot != -1:
		_rest(slot)


## The drop of an enemy that drops type 2: sometimes type 3 instead, more
## often as the waves go on (TYPE_3_CHANCE). Waveless counts its waves too.
func type_2_or_3() -> Dictionary:
	var wave: int = global.WAVE_MANAGER.currentWave if is_instance_valid(global.WAVE_MANAGER) else 1
	var k: float = clampf(float(wave - 1) / float(TYPE_3_FULL_WAVE - 1), 0.0, 1.0)
	return global.EXP_DROP_TYPES.TYPE_3 if randf() < lerpf(TYPE_3_CHANCE.x, TYPE_3_CHANCE.y, k) else global.EXP_DROP_TYPES.TYPE_2


## How many of a boss's `count` drops are type 3 in `wave`.
func boss_type_3_count(count: int, wave: int) -> int:
	if wave < BOSS_TYPE_3_WAVE:
		return 0
	var k: float = clampf(float(wave - BOSS_TYPE_3_WAVE) / float(BOSS_TYPE_3_FULL_WAVE - BOSS_TYPE_3_WAVE), 0.0, 1.0)
	return maxi(1, roundi(count * lerpf(BOSS_TYPE_3_SHARE.x, BOSS_TYPE_3_SHARE.y, k)))


## A boss died at `at` in `wave`: sprays its drops out around the spot (see
## the BOSS_ constants), mostly type 1, some type 2, and type 3 from wave 10.
func spray_boss(at: Vector2, wave: int) -> void:
	global.WORLD.echoDrops.drop_boss(at)   # bosses always drop Echoes (2, 3, ... 10)
	var count: int = BOSS_DROPS + BOSS_DROPS_STEP * maxi(wave / 5 - 1, 0)
	var type3: int = boss_type_3_count(count, wave)
	var type2: int = roundi(count * BOSS_TYPE_2_SHARE)
	var types: Array = []
	for i in count:
		if i < type3:
			types.append(global.EXP_DROP_TYPES.TYPE_3)
		elif i < type3 + type2:
			types.append(global.EXP_DROP_TYPES.TYPE_2)
		else:
			types.append(global.EXP_DROP_TYPES.TYPE_1)
	types.shuffle()
	# Where each lands: spread evenly over the circle (sqrt keeps the middle
	# from crowding), and never inside a boulder.
	var crowd: EnemyCrowd = global.WORLD.enemyCrowd
	var targets := PackedVector2Array()
	targets.resize(count)
	for i in count:
		var spot: Vector2 = at + Vector2.from_angle(randf() * TAU) * SPRAY_RADIUS * sqrt(randf())
		targets[i] = crowd.out_of_obstacles(spot, DROP_RADIUS * 2.0)
	_sprays.append([at, targets, types, 0, 0.0])
	set_process(true)


func _process(delta: float) -> void:
	# Let the next drops of each spray go.
	for i in range(_sprays.size() - 1, -1, -1):
		var spray: Array = _sprays[i]
		var targets: PackedVector2Array = spray[1]
		var interval: float = SPRAY_TIME / targets.size()
		spray[4] += delta
		while spray[3] < targets.size() and spray[4] >= spray[3] * interval:
			var n: int = spray[3]
			var slot: int = _take_slot(spray[0], spray[2][n])
			if slot != -1:
				_hops.append([slot, spray[0], targets[n], 0.0])
			spray[3] = n + 1
		if spray[3] >= targets.size():
			_sprays.remove_at(i)
	# Move the hopping ones: out along the ground, easing in to land, up and
	# down in an arc on the way.
	for i in range(_hops.size() - 1, -1, -1):
		var hop: Array = _hops[i]
		hop[3] += delta
		var t: float = minf(hop[3] / HOP_TIME, 1.0)
		var slot: int = hop[0]
		if t >= 1.0:
			_pos[slot] = hop[2]
			RenderingServer.multimesh_instance_set_transform_2d(_rid, slot, Transform2D(DROP_ROTATION, hop[2]))
			_rest(slot)
			_hops.remove_at(i)
			continue
		var along: float = 1.0 - (1.0 - t) * (1.0 - t)
		var p: Vector2 = hop[1].lerp(hop[2], along)
		_pos[slot] = p
		p.y -= HOP_HEIGHT * 4.0 * t * (1.0 - t)
		RenderingServer.multimesh_instance_set_transform_2d(_rid, slot, Transform2D(DROP_ROTATION, p))
	if _sprays.is_empty() and _hops.is_empty():
		set_process(false)


## Hands out a slot for a drop of `type`, drawn at `at` (not yet resting, so
## not yet picked up).
func _take_slot(at: Vector2, type: Dictionary) -> int:
	var slot: int
	if not _free.is_empty():
		slot = _free[_free.size() - 1]
		_free.resize(_free.size() - 1)
	else:
		if _used == _capacity:
			return -1   # full: skip this drop until a slot is recycled
		slot = _used
		_used += 1

	var color: Color = type.color
	_pos[slot] = at
	_amount[slot] = type.expAmount
	_color[slot] = color
	RenderingServer.multimesh_instance_set_transform_2d(_rid, slot, Transform2D(DROP_ROTATION, at))
	RenderingServer.multimesh_instance_set_color(_rid, slot, color)
	return slot


## Puts `slot` on the ground at its position, where the player can pick it up.
func _rest(slot: int) -> void:
	var key := Vector2i((_pos[slot] / CELL).floor())
	if _cells.has(key):
		_cells[key].append(slot)
	else:
		_cells[key] = [slot]


## Starts pulling in every resting drop within `reach` of `target`, moves the
## pulled ones `speed` px/s closer and returns the EXP amounts of those that
## arrived this frame (one entry per drop).
func update_pickup(target: Vector2, reach: float, speed: float, delta: float) -> PackedFloat32Array:
	_start_pulling(target, reach + DROP_RADIUS)
	var collected := PackedFloat32Array()
	if _flying.is_empty():
		return collected

	var step: float = speed * delta
	for i in range(_flying.size() - 1, -1, -1):
		var slot: int = _flying[i]
		var p: Vector2 = _pos[slot]
		if p.distance_squared_to(target) <= COLLECT_DISTANCE_SQ:
			collected.append(_amount[slot])
			_release(slot)
			_flying.remove_at(i)
		else:
			var dir: Vector2 = p.direction_to(target)
			var age: float = _flyAge[slot] + delta
			_flyAge[slot] = age
			if _magnet[slot]:
				p = p.move_toward(target, clampf(MAGNET_ACCEL * age, speed, MAGNET_MAX_SPEED) * delta)
			else:
				p = p.move_toward(target, step)
			_pos[slot] = p
			var grown: float = minf(age / TRAIL_GROW_TIME, 1.0)
			var size: float = lerpf(1.0, FLYING_DROP_SCALE, grown)
			RenderingServer.multimesh_instance_set_transform_2d(_rid, slot, Transform2D(DROP_ROTATION, Vector2(size, size), 0.0, p))
			# Tail: from the drop back along where it came from, growing in.
			var length: float = TRAIL_LENGTH * grown
			var tail := Transform2D(dir.angle(), Vector2(length, TRAIL_WIDTH), 0.0, p - dir * length * 0.5)
			RenderingServer.multimesh_instance_set_transform_2d(_trailRid, slot, tail)
	return collected


func _start_pulling(center: Vector2, radius: float) -> void:
	var radiusSq: float = radius * radius
	var from := Vector2i(((center - Vector2(radius, radius)) / CELL).floor())
	var to := Vector2i(((center + Vector2(radius, radius)) / CELL).floor())
	for cx in range(from.x, to.x + 1):
		for cy in range(from.y, to.y + 1):
			var key := Vector2i(cx, cy)
			var cell = _cells.get(key)
			if cell == null:
				continue
			for k in range(cell.size() - 1, -1, -1):
				var slot: int = cell[k]
				if _pos[slot].distance_squared_to(center) <= radiusSq:
					_flying.append(slot)
					_flyAge[slot] = 0.0
					RenderingServer.multimesh_instance_set_color(_trailRid, slot, _color[slot])
					cell.remove_at(k)
			if cell.is_empty():
				_cells.erase(key)


## A Magnetar's wave: every resting drop within `radius` of `center` starts
## flying to the player, accelerating (see MAGNET_ACCEL). Looks at the
## occupied cells only, so a field-wide radius costs no more than the drops.
## Returns how many it caught.
func pull_magnet(center: Vector2, radius: float) -> int:
	var caught: int = 0
	var radiusSq: float = radius * radius
	var reachSq: float = (radius + CELL * 1.5) * (radius + CELL * 1.5)
	for key: Vector2i in _cells.keys():
		if (Vector2(key) * CELL + Vector2(CELL, CELL) * 0.5).distance_squared_to(center) > reachSq:
			continue
		var cell: Array = _cells[key]
		for k in range(cell.size() - 1, -1, -1):
			var slot: int = cell[k]
			if _pos[slot].distance_squared_to(center) <= radiusSq:
				_flying.append(slot)
				_flyAge[slot] = 0.0
				_magnet[slot] = 1
				RenderingServer.multimesh_instance_set_color(_trailRid, slot, _color[slot])
				cell.remove_at(k)
				caught += 1
		if cell.is_empty():
			_cells.erase(key)
	return caught


## How far from `center` the farthest resting drop lies (0 if none).
func farthest_resting(center: Vector2) -> float:
	var far: float = 0.0
	for key: Vector2i in _cells:
		for slot: int in _cells[key]:
			far = maxf(far, _pos[slot].distance_to(center))
	return far


func _release(slot: int) -> void:
	_magnet[slot] = 0
	RenderingServer.multimesh_instance_set_transform_2d(_rid, slot, HIDDEN)
	RenderingServer.multimesh_instance_set_transform_2d(_trailRid, slot, HIDDEN)
	_free.append(slot)


## The tails' MultiMesh, drawn behind the drops. Its texture is a comet made
## once here: bright and full width at the head (right), thin and clear at the
## end (left); the instance color tints it to the drop's color.
func _make_trails() -> void:
	var w: int = 64
	var h: int = 16
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for x in w:
		var along: float = float(x) / (w - 1)          # 0 at the end, 1 at the head
		var half: float = 0.5 * (0.25 + 0.75 * along)  # tapers towards the end
		for y in h:
			var across: float = absf((y + 0.5) / h - 0.5)
			var edge: float = clampf((half - across) / 0.12, 0.0, 1.0)
			img.set_pixel(x, y, Color(1, 1, 1, pow(along, 1.6) * edge * 0.75))
	var quad := QuadMesh.new()
	quad.size = Vector2(1, 1)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_2D
	mm.use_colors = true
	mm.custom_aabb = multimesh.custom_aabb
	mm.mesh = quad
	mm.instance_count = CAPACITY
	_trailRid = mm.get_rid()
	for i in CAPACITY:
		RenderingServer.multimesh_instance_set_transform_2d(_trailRid, i, HIDDEN)
		RenderingServer.multimesh_instance_set_color(_trailRid, i, Color(0.0, 0.0, 0.0, 0.0))
	_trails = MultiMeshInstance2D.new()
	_trails.name = "Trails"
	_trails.multimesh = mm
	_trails.texture = ImageTexture.create_from_image(img)
	_trails.show_behind_parent = true
	add_child(_trails)
