class_name StunSystem
extends MultiMeshInstance2D

## Every stun of the run (Surge), run from this one node (created by world.gd;
## surge_wave.gd adds to it). A stunned enemy stops where it is - no walking,
## leaping, throwing or spitting, the same as a freeze (enemies read
## followSpeed 0 as frozen) - and three gold sparks circle over its head.
## Knockback still moves it. Each stunned enemy is one MultiMesh instance: the
## CPU only moves it with the enemy each frame, stun_sparks.gdshader draws and
## spins the sparks. One draw call for the whole crowd.
##
## State lives in the enemy's marks["stun"]: {"time": seconds left,
## "speed": its followSpeed before the stun, "phase": 0-1}. Stunning it again
## only tops up the time. Freeze wins: a frozen enemy isn't stunned, and
## freezing a stunned one ends the stun (freeze.gd takes over its speed).
## Bosses aren't stunned.

const CAPACITY: int = 256
## The sparks' box, in px at enemy size 1 (the orbit fits inside it).
const BOX: Vector2 = Vector2(88.0, 36.0)
const HEIGHT: float = -78.0   # above the head, at enemy size 1
const FADE_TIME: float = 0.2
const EMPTY_TRANSFORM := Transform2D(Vector2.ZERO, Vector2.ZERO, Vector2.ZERO)

var _rid: RID
var _enemies: Array = []
var _drawn: int = 0   # slots written last frame


func _init() -> void:
	z_index = 1   # above the enemies
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_2D
	multimesh.use_custom_data = true
	multimesh.mesh = quad
	# Written straight to the RenderingServer: never cull (see burn_system.gd).
	multimesh.custom_aabb = AABB(Vector3(-50000, -50000, 0), Vector3(100000, 100000, 1))
	multimesh.instance_count = CAPACITY
	_rid = multimesh.get_rid()
	# Every slot explicitly empty, and the drawn count never changes (Android
	# GL drivers and the Compatibility renderer, see burn_system.gd).
	for i in CAPACITY:
		RenderingServer.multimesh_instance_set_transform_2d(_rid, i, EMPTY_TRANSFORM)
		RenderingServer.multimesh_instance_set_custom_data(_rid, i, Color(0.0, 0.0, 0.0, 0.0))
	multimesh.visible_instance_count = -1
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://Shaders/stun_sparks.gdshader")
	material = mat


## Stuns `enemy` for `duration` seconds (or tops up a stun it already has).
## True if it is stunned now.
func inflict(enemy: Node2D, duration: float) -> bool:
	if enemy.get("asBoss") == true or enemy.get("dead") == true or enemy.get("shrinking") == true:
		return false
	if enemy.get("followSpeed") == null or enemy.get("marks") == null:
		return false
	var m: Dictionary = enemy.marks
	if m.has("stun"):
		m.stun.time = maxf(m.stun.time, duration)
		return true
	if m.has("freeze"):
		return false   # already standing still, in ice
	if _enemies.size() >= CAPACITY:
		return false
	m["stun"] = {"time": duration, "speed": enemy.followSpeed, "phase": randf()}
	enemy.followSpeed = 0.0
	_enemies.append(enemy)
	return true


## Ends `enemy`'s stun now. `restore` false when a freeze is taking over the
## speed. Its sparks go next frame.
func release(enemy: Node2D, restore: bool = true) -> void:
	var m: Dictionary = enemy.marks
	if not m.has("stun"):
		return
	if restore:
		enemy.followSpeed = m.stun.speed
	m.erase("stun")


func _process(delta: float) -> void:
	var size: float = global.ENEMY_SIZE
	var n: int = 0
	var i: int = 0
	while i < _enemies.size():
		var enemy = _enemies[i]
		var alive: bool = is_instance_valid(enemy) and not enemy.dead and enemy.marks.has("stun")
		if alive:
			var s: Dictionary = enemy.marks.stun
			s.time -= delta
			if s.time <= 0.0:
				release(enemy)
				alive = false
			else:
				var at: Vector2 = enemy.global_position + Vector2(0.0, HEIGHT * size)
				RenderingServer.multimesh_instance_set_transform_2d(_rid, n,
					Transform2D(Vector2(BOX.x * size, 0.0), Vector2(0.0, BOX.y * size), at))
				RenderingServer.multimesh_instance_set_custom_data(_rid, n,
					Color(s.phase, clampf(s.time / FADE_TIME, 0.0, 1.0), 0.0, 0.0))
				n += 1
		if alive:
			i += 1
		else:
			_enemies[i] = _enemies[_enemies.size() - 1]
			_enemies.pop_back()
	for k in range(n, _drawn):   # slots no longer used
		RenderingServer.multimesh_instance_set_transform_2d(_rid, k, EMPTY_TRANSFORM)
		RenderingServer.multimesh_instance_set_custom_data(_rid, k, Color(0.0, 0.0, 0.0, 0.0))
	_drawn = n
