class_name BossHealthBar
extends Node2D

## Floating HP strip for a boss. Deliberately unlike Echo's hexagonal glass
## vessel: a flat, segmented armored bar in crimson/magenta, with no fluid,
## sloshing or numeric readout. It lives in the world (not under the boss) so
## enemy scale/tweening and y-sorting never distort it, and frees itself as soon
## as the boss dies.

const WIDTH: float = 160.0
const HEIGHT: float = 14.0
## Y above each enemy's origin where its artwork tops out, at full size
## (scaled by global.ENEMY_SIZE).
const Y_OFFSETS: Dictionary = {
	1: -78.0,    # enemy_1: tentacles + head
	4: -125.0,   # enemy_4: head sits higher
	7: -140.0,   # enemy_7: spitter's head
	5: -110.0,   # enemy_5: flyer's wings
}
const DEFAULT_Y_OFFSET: float = -95.0
const FOLLOW_SPEED: float = 14.0

const TRACK: Color = Color(0.055, 0.035, 0.075, 0.92)
const FRAME: Color = Color(0.62, 0.22, 0.34, 0.95)
const SEGMENT: Color = Color(0.02, 0.01, 0.03, 0.55)
const HIGHLIGHT: Color = Color(1.0, 0.85, 0.9, 0.35)
const FILL_HIGH: Color = Color(0.92, 0.16, 0.34)
const FILL_LOW: Color = Color(0.45, 0.03, 0.10)

var enemy: CharacterBody2D = null
var max_hp: float = 1.0
var shown: float = 1.0
var y_offset: float = DEFAULT_Y_OFFSET


## Creates the bar for one boss. Add it to the world, not to the enemy.
static func attach(target: CharacterBody2D) -> void:
	if target == null:
		return
	var world: Node = global.WORLD
	if world == null:
		return
	for child in world.get_children():
		if child is BossHealthBar and child.enemy == target:
			return

	var bar := BossHealthBar.new()
	bar.enemy = target
	bar.max_hp = maxf(target.stats.hp, 1.0)
	bar.y_offset = float(Y_OFFSETS.get(target.ENEMY_TYPE, DEFAULT_Y_OFFSET)) * global.ENEMY_SIZE
	bar.position = target.global_position + Vector2(0.0, bar.y_offset)
	bar.z_index = 50
	bar.process_mode = Node.PROCESS_MODE_ALWAYS
	world.add_child(bar)


func _process(delta: float) -> void:
	if not is_instance_valid(enemy) or enemy.dead or enemy.stats.hp <= 0.0:
		queue_free()
		return

	global_position = enemy.global_position + Vector2(0.0, y_offset)
	var target: float = clampf(enemy.stats.hp / max_hp, 0.0, 1.0)
	shown = lerpf(shown, target, clampf(delta * FOLLOW_SPEED, 0.0, 1.0))
	queue_redraw()


func _draw() -> void:
	var x: float = -WIDTH * 0.5
	var y: float = -HEIGHT * 0.5

	# Drop shadow and dark track.
	draw_rect(Rect2(x - 4.0, y - 4.0, WIDTH + 8.0, HEIGHT + 8.0), Color(0, 0, 0, 0.45))
	draw_rect(Rect2(x, y, WIDTH, HEIGHT), TRACK)

	# Fill: flat colour, lerped darker as the boss gets close to death.
	var filled: float = WIDTH * shown
	if filled > 0.0:
		var fill_color: Color = FILL_LOW.lerp(FILL_HIGH, shown)
		draw_rect(Rect2(x, y, filled, HEIGHT), fill_color)
		draw_rect(Rect2(x, y, filled, 2.0), HIGHLIGHT)

	# Fixed end plates and segment ticks: reads as a gauge, not a glass vessel.
	draw_rect(Rect2(x - 4.0, y, 4.0, HEIGHT), FRAME)
	draw_rect(Rect2(x + WIDTH, y, 4.0, HEIGHT), FRAME)
	for i in range(1, 8):
		draw_rect(Rect2(x + WIDTH * float(i) / 8.0, y, 2.0, HEIGHT), SEGMENT)
	draw_rect(Rect2(x, y, WIDTH, HEIGHT), FRAME, false, 2.0)
