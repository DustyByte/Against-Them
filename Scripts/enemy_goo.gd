class_name EnemyGoo
extends Node2D

## The black goo enemy 5 throws. Like a heat-seeking missile it turns towards
## Echo as it flies, for HOMING_TIME; after that it keeps its last heading and
## flies straight, so a late sidestep dodges it. It hurts Echo on touch and is
## gone after LIFETIME. A black drop with a violet rim and a short dripping
## trail. Each is drawn once and then only moved, turned and scaled
## (redrawing every frame cost ~15 ms a frame per goo), and all of them draw
## from one small texture made at start-up, so Godot draws every goo and drop
## on screen together instead of one by one (plain circles: ~0.05 ms each).

const START_SPEED: float = 170.0
const ACCELERATION: float = 120.0   # px/s added every second
const MAX_SPEED: float = 330.0
const TURN_RATE: float = 2.4        # radians per second while homing
const HOMING_TIME: float = 1.5
const RADIUS: float = 13.0
## How close to Echo's middle counts as a hit.
const HIT_DISTANCE: float = 26.0
## Echo's middle, relative to Echo's position.
const PLAYER_CENTRE_OFFSET: Vector2 = Vector2(0, -20)
const LIFETIME: float = 6.0
const TRAIL_POINTS: int = 7
const TRAIL_STEP: float = 0.03      # seconds between trail points
const GOO: Color = Color(0.03, 0.02, 0.05)
const RIM: Color = Color(0.5, 0.26, 0.66, 0.95)
const GLOW: Color = Color(0.55, 0.3, 0.75, 0.22)   # so black goo reads on the dark ground
const SHINE: Color = Color(0.72, 0.62, 0.84, 0.85)

var damage: float = 10.0
var _direction: Vector2 = Vector2.LEFT
var _speed: float = START_SPEED
var _age: float = 0.0
var _trail: Array[Node2D] = []      # trail drops, newest first; placed in world space
var _trailClock: float = 0.0


## Shared texture: the goo (left cell) and a trail drop (right cell).
const CELL: int = 48
static var _texture: ImageTexture


static func _shared_texture() -> ImageTexture:
	if _texture == null:
		var img := Image.create(CELL * 2, CELL, false, Image.FORMAT_RGBA8)
		var c := Vector2(CELL, CELL) * 0.5
		for y in CELL:
			for x in CELL:
				var d: float = Vector2(x + 0.5, y + 0.5).distance_to(c)
				# Goo: glow, rim, black body, a small shine.
				var col := Color(GLOW, GLOW.a * clampf(RADIUS + 6.0 - d, 0.0, 1.0))
				col = col.blend(Color(RIM, RIM.a * clampf(RADIUS + 2.0 - d, 0.0, 1.0)))
				col = col.blend(Color(GOO, clampf(RADIUS - d, 0.0, 1.0)))
				var sd: float = Vector2(x + 0.5, y + 0.5).distance_to(c + Vector2(RADIUS * 0.35, -RADIUS * 0.4))
				col = col.blend(Color(SHINE, SHINE.a * clampf(RADIUS * 0.22 - sd, 0.0, 1.0)))
				img.set_pixel(x, y, col)
				# Drop: rim and body at full size; each drop scales and fades it.
				var drop := Color(RIM, 0.65 * clampf(RADIUS + 1.5 - d, 0.0, 1.0))
				drop = drop.blend(Color(GOO, clampf(RADIUS - d, 0.0, 1.0)))
				img.set_pixel(CELL + x, y, drop)
		_texture = ImageTexture.create_from_image(img)
	return _texture


## One drop of the trail, drawn once from the shared texture.
class TrailDrop extends Node2D:
	var size: float = 1.0
	func _draw() -> void:
		var half: float = EnemyGoo.CELL * 0.5 * size
		draw_texture_rect_region(EnemyGoo._shared_texture(), Rect2(-half, -half, half * 2.0, half * 2.0),
				Rect2(EnemyGoo.CELL, 0, EnemyGoo.CELL, EnemyGoo.CELL))


## Sets off from `from` straight at Echo.
func launch(from: Vector2, hitDamage: float) -> void:
	global_position = from
	damage = hitDamage
	var player: CharacterBody2D = global.PLAYER
	if is_instance_valid(player):
		_direction = from.direction_to(player.global_position + PLAYER_CENTRE_OFFSET)
	rotation = _direction.angle()


func _ready() -> void:
	z_index = 2
	for i in TRAIL_POINTS:
		var k: float = 1.0 - float(i + 1) / (TRAIL_POINTS + 1)
		var drop := TrailDrop.new()
		drop.size = 0.25 + 0.5 * k
		drop.modulate.a = 0.9 * k
		drop.top_level = true   # stays where it was dropped, not on the goo
		drop.z_index = 2
		drop.visible = false
		add_child(drop)
		_trail.append(drop)


func _physics_process(delta: float) -> void:
	_age += delta
	if _age >= LIFETIME:
		queue_free()
		return
	var player: CharacterBody2D = global.PLAYER
	var alive: bool = is_instance_valid(player)
	var target: Vector2 = player.global_position + PLAYER_CENTRE_OFFSET if alive else global_position
	if alive and _age < HOMING_TIME:
		# Turn towards Echo, at most TURN_RATE a second.
		var turn: float = _direction.angle_to(global_position.direction_to(target))
		_direction = _direction.rotated(clampf(turn, -TURN_RATE * delta, TURN_RATE * delta))
	_speed = minf(_speed + ACCELERATION * delta, MAX_SPEED)

	_trailClock += delta
	if _trailClock >= TRAIL_STEP:
		_trailClock = 0.0
		# Each drop moves back one place; the newest goes where the goo is.
		for i in range(_trail.size() - 1, 0, -1):
			_trail[i].global_position = _trail[i - 1].global_position
			_trail[i].visible = _trail[i - 1].visible
		_trail[0].global_position = global_position
		_trail[0].visible = true
	global_position += _direction * _speed * delta
	# The drop leans into its flight and stretches with speed, wobbling.
	rotation = _direction.angle()
	var stretch: float = 1.0 + 0.35 * (_speed / MAX_SPEED) + sin(_age * 18.0) * 0.06
	scale = Vector2(stretch, 1.0 / stretch)

	if alive and global_position.distance_squared_to(target) < HIT_DISTANCE * HIT_DISTANCE:
		if player.get_hit(damage, global_position) <= 0.0:
			player.handle_death()
		queue_free()


func _draw() -> void:
	var half: float = CELL * 0.5
	draw_texture_rect_region(_shared_texture(), Rect2(-half, -half, CELL, CELL), Rect2(0, 0, CELL, CELL))
