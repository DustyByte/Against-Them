class_name BleedSystem
extends MultiMeshInstance2D

## Every bleed of the run, run from this one node (created by world.gd;
## on_run_features.bleed_inflict() adds to it). Replaces one Bleed node per
## bleeding enemy, each its own GPUParticles2D: with 20 Recall Daggers nearly
## every enemy bleeds, and those ~200 emitters plus their per-stack ticks cost
## about 13 ms a frame on a desktop.
##
## Logic, unchanged: each bleed applied becomes a stack that ticks once a
## second, LIFETIME_TOTAL_BLEED times. Stacks applied within MERGE_WINDOW of
## another stack's tick join its schedule, so a volley of daggers ticks as one
## hit and one damage number (the summed damage) instead of a dozen overlapping
## ones. Total damage is the same.
##
## Look, unchanged: DROPS_PER_SECOND red drops per bleeding enemy, spread over
## a DROP_SPREAD circle, moving with the enemy and falling (bleed_drops.gdshader).
## A drop is just a MultiMesh slot written once; the GPU moves and fades it.
##
## Kept lean, as every bleeding enemy is visited every frame: their state is in
## flat arrays (index i = the same enemy in each), not a dictionary per enemy,
## and the enemy's marks["bleed"] just holds its index. A drop costs two
## RenderingServer writes to spawn (where, and how it moves) and one to clear;
## its colour is the shader's.

const LIFETIME_TOTAL_BLEED: int = 4
const BLEED_FREQUENCY: float = 1.0
const MERGE_WINDOW: float = 0.15
const DROPS_PER_SECOND: float = 11.0
const DROP_INTERVAL: float = 1.0 / DROPS_PER_SECOND
const DROP_LIFETIME: float = 1.0
const DROP_SPREAD: float = 16.0
const DROP_SIZE_MIN: float = 2.0
const DROP_SIZE_MAX: float = 4.0
const DROP_COLOR := Color(1.0, 0.12, 0.12, 1.0)
## Drop slots, reused oldest first. 200 bleeding enemies x 11 drops/s x 1 s.
const CAPACITY: int = 2560
## The drop clock wraps every this many seconds (see bleed_drops.gdshader).
const CLOCK_WRAP: float = 8.0
## Zero scale/collapsed instance, used for every empty slot.
const EMPTY_TRANSFORM := Transform2D(Vector2.ZERO, Vector2.ZERO, Vector2.ZERO)

var _now: float = 0.0
var _drop_clock: float = 0.0   # _now wrapped to CLOCK_WRAP, for the shader
var _rid: RID
var _next_slot: int = 0
# Drops are spawned into slots in ring order, so they also expire in that
# order: _oldest is the oldest live drop, _live how many there are. Expired
# slots are emptied (size 0) so the wrapping clock can never bring one back.
var _oldest: int = 0
var _live: int = 0
var _spawn_time: PackedFloat32Array = PackedFloat32Array()
var _mat: ShaderMaterial
# Bleeding enemies, and for each (same index): its stacks
# ([damage per tick, ticks done, time of next tick], ...), seconds towards its
# next drop, and the earliest next tick of any of its stacks.
var _enemies: Array = []
var _stacks: Array = []
var _emit: PackedFloat32Array = PackedFloat32Array()
var _next: PackedFloat32Array = PackedFloat32Array()


func _init() -> void:
	z_index = 1   # above the enemies, as the old emitters were
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_2D
	multimesh.use_custom_data = true
	multimesh.mesh = quad
	# Never cull: drops are written straight to the RenderingServer and moved in
	# the shader, so the computed bounds go stale (they stayed around the world
	# origin, hiding drops elsewhere). Same as ExpDropMMI and the grass.
	multimesh.custom_aabb = AABB(Vector3(-50000, -50000, 0), Vector3(100000, 100000, 1))
	multimesh.instance_count = CAPACITY
	_rid = multimesh.get_rid()
	# Every slot is explicitly empty. On some Android GL drivers a freshly
	# allocated instance buffer is not zeroed: leaving the other slots to chance
	# lets random INSTANCE_CUSTOM.w values render as giant red drops.
	for i in CAPACITY:
		RenderingServer.multimesh_instance_set_transform_2d(_rid, i, EMPTY_TRANSFORM)
		RenderingServer.multimesh_instance_set_custom_data(_rid, i, Color(0.0, 0.0, 0.0, 0.0))
	# Draw every slot from the start and never change the count: growing the
	# visible instance count while slots are being written crashed the game
	# (signal 11) in the Compatibility renderer. Unused slots are size 0 and
	# draw nothing; the vertex shader collapses them.
	multimesh.visible_instance_count = -1
	_spawn_time.resize(CAPACITY)
	_mat = ShaderMaterial.new()
	_mat.shader = preload("res://Shaders/bleed_drops.gdshader")
	_mat.set_shader_parameter(&"lifetime", DROP_LIFETIME)
	_mat.set_shader_parameter(&"drop_color", DROP_COLOR)
	material = _mat


## Adds a bleed stack of `damage` per tick to `enemy`.
func inflict(enemy: Node2D, damage: float) -> void:
	var i = enemy.marks.get("bleed")
	if i == null:
		i = _enemies.size()
		enemy.marks["bleed"] = i
		_enemies.append(enemy)
		_stacks.append([])
		_emit.append(randf() * DROP_INTERVAL)
		_next.append(INF)
	var stacks: Array = _stacks[i]
	var due: float = _now + BLEED_FREQUENCY
	for stack: Array in stacks:
		if absf(stack[2] - due) <= MERGE_WINDOW:
			due = stack[2]
			break
	stacks.append([damage, 0, due])
	_next[i] = minf(_next[i], due)


func _process(delta: float) -> void:
	_now += delta
	_drop_clock = fmod(_drop_clock + delta, CLOCK_WRAP)
	_mat.set_shader_parameter(&"now", _drop_clock)
	while _live > 0 and _now - _spawn_time[_oldest] > DROP_LIFETIME:
		RenderingServer.multimesh_instance_set_transform_2d(_rid, _oldest, EMPTY_TRANSFORM)
		_oldest = (_oldest + 1) % CAPACITY
		_live -= 1
	var i: int = 0
	while i < _enemies.size():
		if _update_enemy(i, delta):
			i += 1
		else:
			_remove(i)


## Drops and ticks for the enemy at index i. False once it no longer bleeds.
func _update_enemy(i: int, delta: float) -> bool:
	var enemy = _enemies[i]
	if not is_instance_valid(enemy) or enemy.dead:
		return false

	var emit: float = _emit[i] + delta
	if emit >= DROP_INTERVAL:
		var at: Vector2 = enemy.global_position
		var velocity: Vector2 = enemy.velocity
		while emit >= DROP_INTERVAL:
			emit -= DROP_INTERVAL
			_spawn_drop(at, velocity)
	_emit[i] = emit

	if _now < _next[i]:
		return true   # no stack is due yet
	var stacks: Array = _stacks[i]
	var damage: float = 0.0
	var next: float = INF
	var k: int = 0
	while k < stacks.size():
		var stack: Array = stacks[k]
		if _now < stack[2]:
			next = minf(next, stack[2])
			k += 1
			continue
		damage += stack[0]
		stack[1] += 1
		if stack[1] >= LIFETIME_TOTAL_BLEED:
			stacks.remove_at(k)
			continue
		stack[2] += BLEED_FREQUENCY
		next = minf(next, stack[2])
		k += 1
	_next[i] = next
	if damage > 0.0:
		global.add_damage_text(enemy.global_position, damage, global.DAMAGE_TYPES.PHYSICAL)
		if AchievementManager.hit(enemy, damage, &"bleed") <= 0.0:
			return false   # it died
	return not stacks.is_empty()


## Stops `enemy`'s bleeding at once (freezing a bleeding enemy), all stacks.
func cure(enemy: Node2D) -> void:
	var i = enemy.marks.get("bleed")
	if i != null and i < _enemies.size() and _enemies[i] == enemy:
		_remove(i)


## Stops tracking the enemy at index i: the last one moves into its place.
func _remove(i: int) -> void:
	var enemy = _enemies[i]
	if is_instance_valid(enemy):
		enemy.marks.erase("bleed")
	var last: int = _enemies.size() - 1
	if i != last:
		var moved = _enemies[last]
		_enemies[i] = moved
		_stacks[i] = _stacks[last]
		_emit[i] = _emit[last]
		_next[i] = _next[last]
		if is_instance_valid(moved):
			moved.marks["bleed"] = i
	_enemies.pop_back()
	_stacks.pop_back()
	_emit.resize(last)
	_next.resize(last)


func _spawn_drop(at: Vector2, velocity: Vector2) -> void:
	var slot: int = _next_slot
	_next_slot = (_next_slot + 1) % CAPACITY
	if _live == CAPACITY:   # full: this overwrites the oldest live drop
		_oldest = (_oldest + 1) % CAPACITY
		_live -= 1
	_live += 1
	_spawn_time[slot] = _now
	var offset := Vector2.from_angle(randf() * TAU) * DROP_SPREAD * global.ENEMY_SIZE * sqrt(randf())
	RenderingServer.multimesh_instance_set_transform_2d(_rid, slot, Transform2D(0.0, at + offset))
	RenderingServer.multimesh_instance_set_custom_data(_rid, slot,
		Color(velocity.x, velocity.y, _drop_clock, randf_range(DROP_SIZE_MIN, DROP_SIZE_MAX)))
