class_name SlashManager
extends Node2D

## Slash: every `cd` seconds Echo throws `amount` silver slashes (slash.gd).
## The first goes towards the nearest enemy, the rest are spread evenly around
## Echo. Swings alternate sides cast to cast, like a blade going back and forth.
## With Sekaizan, each slash also cuts a tear in space where it formed
## (slash_rift.gd). Slashes and tears are reused, never freed.

## From Echo's feet to where the swing is centred.
const OFFSET: Vector2 = Vector2(0.0, -50.0)

@onready var player: Player = global.PLAYER
var stats: Dictionary = {}
var _swing: float = 1.0
var _idleSlashes: Array[Slash] = []
var _idleRifts: Array[SlashRift] = []


func setup(givenStats: Dictionary) -> void:
	stats = givenStats


func _ready() -> void:
	_cast.call_deferred()


func _cast() -> void:
	var origin: Vector2 = player.global_position + OFFSET
	var aim: Vector2
	var enemy: Node2D = player.get_nearest_attackable_or_null()
	if enemy:
		aim = origin.direction_to(enemy.global_position)
	else:
		aim = Vector2.from_angle(randf() * TAU)
	var count: int = stats.amount
	for i in count:
		var dir: Vector2 = aim.rotated(TAU * i / count)
		_take_slash().cast(origin, dir, _swing, stats)
		if stats.get("rift", false):
			_take_rift().open_at(origin, dir, _swing, stats.riftDamage)
	_swing = -_swing
	get_tree().create_timer(stats.cd, false).timeout.connect(_cast)


func _take_slash() -> Slash:
	if not _idleSlashes.is_empty():
		return _idleSlashes.pop_back()
	var slash := Slash.new()
	slash.manager = self
	add_child(slash)
	return slash


func _take_rift() -> SlashRift:
	if not _idleRifts.is_empty():
		return _idleRifts.pop_back()
	var rift := SlashRift.new()
	rift.manager = self
	add_child(rift)
	return rift


func slash_done(slash: Slash) -> void:
	_idleSlashes.append(slash)


func rift_done(rift: SlashRift) -> void:
	_idleRifts.append(rift)
