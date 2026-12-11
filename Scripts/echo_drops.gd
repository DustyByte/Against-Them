class_name EchoDrops
extends Node2D

## Echoes dropped by enemies, in every mode: each kill has DROP_CHANCE to leave
## one (ExpDrops.add rolls for it, so every enemy type takes part). Bosses
## always drop: the run's first boss 2, the next 3, and so on up to 10
## (ExpDrops.spray_boss), scattered round where it fell. A drop rests on the
## ground bobbing gently until Echo comes near: within the EXP pickup range
## (which grows with Greed), never less than PICKUP_RADIUS; then it's banked at once (MetaProgression.add_echoes, so it
## counts even if the run is abandoned) and plays its own pickup: the icon and
## a golden "+1" shoot up and fade, unlike the EXP drops' pull.
##
## Created by world.gd. Picked-up Echoes this run: global.RUN_ECHOES_PICKED
## (added to the "Echoes earned" on the results card).
##
## Cost: a few sprites at most (MAX_ON_FIELD), one distance check each a frame.

const ICON: Texture2D = preload("res://Assets/HUD Elements/echoe_icon.png")
const FONT: FontFile = preload("res://Resources/Copperplate.otf")

## Chance a kill drops an Echo (about 1 in 200).
const DROP_CHANCE: float = 0.005
## Oldest ones vanish past this many lying around.
const MAX_ON_FIELD: int = 40   # room for a 10-Echo boss drop and then some
## Bosses: the run's first drops BOSS_FIRST, each later one one more, up to BOSS_MAX.
const BOSS_FIRST: int = 2
const BOSS_MAX: int = 10
## They land inside this ring round the boss, hopping out over BOSS_HOP_TIME.
const BOSS_SCATTER := Vector2(45.0, 120.0)
const BOSS_HOP_TIME: float = 0.35
const ICON_SIZE: float = 46.0          # world px, the badge's height (~28 px on screen)
const PICKUP_RADIUS: float = 150.0   # the least reach; the EXP pickup range if bigger
const BOB_HEIGHT: float = 5.0
const BOB_SPEED: float = 3.0
## Pickup: rises RISE px over RISE_TIME, quick then easing, fading at the end.
const RISE: float = 95.0
const RISE_TIME: float = 0.55
const GOLD := Color(1.0, 0.8, 0.3)

var _drops: Array[Sprite2D] = []
var _bossesKilled: int = 0   # this run (a new world, a new count)
var _time: float = 0.0
var _plus: LabelSettings


func _init() -> void:
	y_sort_enabled = true   # each drop sorts with Echo and the enemies
	_plus = LabelSettings.new()
	_plus.font = FONT
	_plus.font_size = 30
	_plus.font_color = GOLD
	_plus.outline_size = 8
	_plus.outline_color = Color(0.12, 0.07, 0.0, 0.9)


## A kill at `at`: drops an Echo there now and then.
func roll(at: Vector2) -> void:
	if randf() < DROP_CHANCE:
		drop(at)


## A boss fell at `at`: its Echoes scatter round the spot.
func drop_boss(at: Vector2) -> void:
	var count: int = mini(BOSS_FIRST + _bossesKilled, BOSS_MAX)
	_bossesKilled += 1
	for i in count:
		var ang: float = TAU * (i + randf_range(-0.3, 0.3)) / count
		var spot: Vector2 = at + Vector2.from_angle(ang) * randf_range(BOSS_SCATTER.x, BOSS_SCATTER.y)
		var s: Sprite2D = drop(at)
		create_tween().tween_property(s, "position", spot, BOSS_HOP_TIME).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func drop(at: Vector2) -> Sprite2D:
	if _drops.size() >= MAX_ON_FIELD:
		_drops.pop_front().queue_free()
	var s := Sprite2D.new()
	s.texture = ICON
	s.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	s.scale = Vector2.ONE * ICON_SIZE / ICON.get_height()
	s.position = at
	s.set_meta(&"phase", randf() * TAU)
	add_child(s)
	_drops.append(s)
	# pops in
	var base: Vector2 = s.scale
	s.scale = Vector2.ZERO
	create_tween().tween_property(s, "scale", base, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	return s


func _process(delta: float) -> void:
	if _drops.is_empty():
		return
	_time += delta
	var player: Node2D = global.PLAYER
	if not is_instance_valid(player):
		return
	var at: Vector2 = player.global_position
	var reach: float = PICKUP_RADIUS
	var expRange = player.get_node_or_null("ExpManagementSystem")
	if expRange and expRange.rangeShape:
		reach = maxf(reach, expRange.rangeShape.radius)
	for i in range(_drops.size() - 1, -1, -1):
		var s: Sprite2D = _drops[i]
		s.offset.y = sin(_time * BOB_SPEED + s.get_meta(&"phase")) * BOB_HEIGHT / s.scale.y
		if s.position.distance_squared_to(at) <= reach * reach:
			_drops.remove_at(i)
			_pick_up(s)


func _pick_up(s: Sprite2D) -> void:
	MetaProgression.add_echoes(1)
	global.RUN_ECHOES_PICKED += 1
	s.z_index = 5   # over the crowd while it rises

	var plus := Label.new()
	plus.text = "+1"
	plus.label_settings = _plus
	plus.z_index = 5
	s.add_child(plus)
	# right of the icon, in the icon's (scaled) space
	plus.scale = Vector2.ONE / s.scale.x
	plus.position = Vector2(ICON.get_width() * 0.55, -ICON.get_height() * 0.38)

	var t := create_tween().set_parallel()
	t.tween_property(s, "position:y", s.position.y - RISE, RISE_TIME).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	t.tween_property(s, "modulate:a", 0.0, RISE_TIME * 0.55).set_delay(RISE_TIME * 0.45)
	t.chain().tween_callback(s.queue_free)
