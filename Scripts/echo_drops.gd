class_name EchoDrops
extends Node2D

## Echoes dropped by enemies, in every mode: each kill has DROP_CHANCE to leave
## one (ExpDrops.add rolls for it, so every enemy type takes part). Bosses
## always drop: the run's first boss 2, the next 3, and so on up to 10
## (ExpDrops.spray_boss), scattered round where it fell. A drop rests on
## the ground, leaning back and turned at random, with a golden glow, until Echo comes
## near: within the EXP pickup range (which grows with Greed), never less than
## PICKUP_RADIUS. Then it's banked at once (MetaProgression.add_echoes, so it
## counts even if the run is abandoned) and plays its own pickup: the icon
## stands up and shoots up with a golden "+1", fading, unlike the EXP drops'
## pull.
##
## Created by world.gd. Picked-up Echoes this run: global.RUN_ECHOES_PICKED
## (added to the "Echoes earned" on the results card).
##
## Cost: two sprites per drop (MAX_ON_FIELD at most), a distance check each a
## frame.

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
## On the ground: the badge leans back onto the floor, seen at an angle
## (squashed to FLAT of its height), each turned its own random way (still,
## so they look scattered). A tight golden glow hugs its edges, breathing.
const FLAT: float = 0.8
const GLOW_SIZE: float = 1.75          # x the badge: just past its edges
const GLOW_ALPHA := Vector2(0.45, 0.8) # breathes between these
const GLOW_SPEED: float = 2.2
## Pickup: stands up as it rises RISE px over RISE_TIME, quick then easing,
## fading at the end.
const RISE: float = 95.0
const RISE_TIME: float = 0.55
const STAND_TIME: float = 0.14
const GOLD := Color(1.0, 0.8, 0.3)

## Per drop: a Node2D at the spot ("Ground": squashed flat, holding "Glow"
## under "Icon").
var _drops: Array[Node2D] = []
var _bossesKilled: int = 0   # this run (a new world, a new count)
var _time: float = 0.0
var _plus: LabelSettings
var _glowTex: GradientTexture2D
var _glowMat: CanvasItemMaterial


func _init() -> void:
	y_sort_enabled = true   # each drop sorts with Echo and the enemies
	_plus = LabelSettings.new()
	_plus.font = FONT
	_plus.font_size = 30
	_plus.font_color = GOLD
	_plus.outline_size = 8
	_plus.outline_color = Color(0.12, 0.07, 0.0, 0.9)
	var g := Gradient.new()
	# dense out to the badge's edge (about 0.57 of the glow's radius), then a
	# quick falloff
	g.offsets = PackedFloat32Array([0.0, 0.55, 0.72, 1.0])
	g.colors = PackedColorArray([Color(1.0, 0.85, 0.4, 1.0), Color(1.0, 0.8, 0.35, 0.95), Color(1.0, 0.68, 0.18, 0.4), Color(1.0, 0.6, 0.1, 0.0)])
	_glowTex = GradientTexture2D.new()
	_glowTex.gradient = g
	_glowTex.fill = GradientTexture2D.FILL_RADIAL
	_glowTex.fill_from = Vector2(0.5, 0.5)
	_glowTex.fill_to = Vector2(1.0, 0.5)
	_glowTex.width = 128
	_glowTex.height = 128
	_glowMat = CanvasItemMaterial.new()
	_glowMat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD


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
		var d: Node2D = drop(at)
		create_tween().tween_property(d, "position", spot, BOSS_HOP_TIME).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func drop(at: Vector2) -> Node2D:
	if _drops.size() >= MAX_ON_FIELD:
		_drops.pop_front().queue_free()
	var d := Node2D.new()
	d.position = at
	d.set_meta(&"phase", randf() * TAU)
	var ground := Node2D.new()
	ground.name = "Ground"
	ground.scale = Vector2(1.0, FLAT)
	d.add_child(ground)
	var glow := Sprite2D.new()
	glow.name = "Glow"
	glow.texture = _glowTex
	glow.material = _glowMat
	glow.scale = Vector2.ONE * ICON_SIZE * GLOW_SIZE / _glowTex.width
	ground.add_child(glow)
	var icon := Sprite2D.new()
	icon.name = "Icon"
	icon.texture = ICON
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	icon.scale = Vector2.ONE * ICON_SIZE / ICON.get_height()
	icon.rotation = randf_range(-PI, PI)   # lies turned its own way (never animated)
	ground.add_child(icon)
	add_child(d)
	_drops.append(d)
	# pops in
	d.scale = Vector2.ZERO
	create_tween().tween_property(d, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	return d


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
		var d: Node2D = _drops[i]
		var ground: Node2D = d.get_child(0)
		var breathe: float = 0.5 + 0.5 * sin(_time * GLOW_SPEED + d.get_meta(&"phase"))
		(ground.get_child(0) as CanvasItem).modulate.a = lerpf(GLOW_ALPHA.x, GLOW_ALPHA.y, breathe)
		if d.position.distance_squared_to(at) <= reach * reach:
			_drops.remove_at(i)
			_pick_up(d)


func _pick_up(d: Node2D) -> void:
	MetaProgression.add_echoes(1)
	global.RUN_ECHOES_PICKED += 1
	d.z_index = 5   # over the crowd while it rises
	var ground: Node2D = d.get_child(0)
	var glow: CanvasItem = ground.get_child(0)
	var icon: Node2D = ground.get_child(1)

	var plus := Label.new()
	plus.text = "+1"
	plus.label_settings = _plus
	d.add_child(plus)
	plus.position = Vector2(ICON_SIZE * 0.55, -ICON_SIZE * 0.42)

	var t := create_tween().set_parallel()
	# stands up off the ground, facing the camera
	t.tween_property(ground, "scale:y", 1.0, STAND_TIME).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_property(icon, "rotation", 0.0, STAND_TIME)   # upright, facing the camera
	t.tween_property(glow, "modulate:a", 0.0, STAND_TIME * 1.5)
	t.tween_property(d, "position:y", d.position.y - RISE, RISE_TIME).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	t.tween_property(d, "modulate:a", 0.0, RISE_TIME * 0.55).set_delay(RISE_TIME * 0.45)
	t.chain().tween_callback(d.queue_free)
