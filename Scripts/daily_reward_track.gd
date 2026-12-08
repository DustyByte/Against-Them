extends Control

## The 7 days on the daily reward card, as a row of tiles: "Day N", the
## Echoes icon and the amount (and the Anchor Shards, on days that give
## them). Day 7, the big one, is a wider tile. Claimed days go dim under a
## check mark, today's tile sits a little raised with a gold edge (breathing
## while it waits), later days are plain. Drawn in one _draw.

const GOLD := Color(0.87, 0.73, 0.4)          # the Echoes icon's gold
const SHARD := Color(0.8, 0.64, 1.0)
const TEXT := Color(0.95, 0.96, 0.98)
const MUTED := Color(0.6, 0.65, 0.71)
const ECHO_ICON: Texture2D = preload("res://Assets/HUD Elements/echoe_icon.png")
const SHARD_ICON: Texture2D = preload("res://Assets/HUD Elements/anchor_shard_icon.svg")
const GAP: float = 10.0
const BIG_WIDTH: float = 1.7                  # day 7's width, in ordinary tiles
const RAISE: float = 8.0                      # today's tile sits this much higher

## Track day (0-6) shown as today's, and whether it is still waiting.
var today: int = 0
var waiting: bool = true
## 0-1 pop on today's tile when it is claimed.
var pop: float = 0.0
var _time: float = 0.0
var _tile := _box(Color(0.1, 0.115, 0.15), Color(1, 1, 1, 0.09), 1)
var _tile_done := _box(Color(0.07, 0.08, 0.1), Color(1, 1, 1, 0.05), 1)
var _tile_big := _box(Color(0.13, 0.115, 0.1), Color(GOLD, 0.3), 1)
var _tile_today := _box(Color(0.15, 0.13, 0.09), GOLD, 2)


func _process(delta: float) -> void:
	_time += delta
	if waiting:
		queue_redraw()   # only today's breathing edge moves


## Today's tile centre in global coordinates (where claimed Echoes fly from).
func tile_global_center(day: int) -> Vector2:
	return get_global_transform() * _tile_rect(day).get_center()


func _tile_rect(i: int) -> Rect2:
	var days: int = MetaProgression.DAILY_REWARDS.size()
	var w: float = (size.x - GAP * (days - 1)) / (days - 1 + BIG_WIDTH)
	var x: float = i * (w + GAP)
	var width: float = w * (BIG_WIDTH if i == days - 1 else 1.0)
	return Rect2(x, RAISE, width, size.y - RAISE)


func _draw() -> void:
	var font: Font = get_theme_font(&"font", &"Label")
	var days: int = MetaProgression.DAILY_REWARDS.size()
	for i in days:
		var big: bool = i == days - 1
		var claimed: bool = i < today or (i == today and not waiting)
		var is_today: bool = i == today
		var r: Rect2 = _tile_rect(i)
		if is_today:
			r.position.y -= RAISE
			if pop > 0.0:
				r = r.grow(4.0 * sin(PI * pop))

		var box: StyleBoxFlat = _tile
		if claimed and not is_today:
			box = _tile_done
		elif is_today:
			box = _tile_today
			var breathe: float = 0.5 + 0.5 * sin(TAU * _time / 1.8) if waiting else 1.0
			box.border_color = Color(GOLD, 0.55 + 0.45 * breathe)
		elif big:
			box = _tile_big
		box.draw(get_canvas_item(), r)

		var fade: float = 0.35 if claimed else 1.0
		var c: Vector2 = r.get_center()

		# "Day N" along the top.
		var label: String = tr("Day %d") % (i + 1)
		var label_color: Color = GOLD if is_today else MUTED
		_text(font, label, Vector2(c.x, r.position.y + 28.0), 16, Color(label_color, fade))

		# The Echoes: icon and amount.
		var icon: float = 58.0 if big else 44.0
		var icon_c := Vector2(c.x, r.position.y + 72.0)
		var t: Vector2 = ECHO_ICON.get_size()
		var icon_box: Vector2 = t * (icon / maxf(t.x, t.y))   # fits the square, keeps its shape
		draw_texture_rect(ECHO_ICON, Rect2(icon_c - icon_box * 0.5, icon_box), false, Color(1, 1, 1, fade))
		var amount: String = str(MetaProgression.DAILY_REWARDS[i])
		_text(font, amount, Vector2(c.x, icon_c.y + icon * 0.5 + 28.0), 26 if big else 22, Color(TEXT, fade))

		# Anchor Shards, along the bottom.
		var shards: int = MetaProgression.DAILY_SHARDS[i]
		if shards > 0:
			var line_y: float = r.end.y - 18.0
			var count: String = "+%d" % shards
			var cw: float = font.get_string_size(count, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
			var s: float = 20.0
			var x0: float = c.x - (s + 4.0 + cw) * 0.5
			draw_texture_rect(SHARD_ICON, Rect2(Vector2(x0, line_y - s * 0.5 - 5.0), Vector2(s, s)), false, Color(1, 1, 1, fade))
			draw_string(font, Vector2(x0 + s + 4.0, line_y), count, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(SHARD, fade))

		# Claimed: a check mark over the icon.
		if claimed:
			var k: float = 1.25 if big else 1.0
			var tick := PackedVector2Array([icon_c + Vector2(-13, 0) * k, icon_c + Vector2(-4, 10) * k, icon_c + Vector2(15, -11) * k])
			draw_polyline(tick, Color(0.02, 0.03, 0.04, 0.8), 8.0, true)
			draw_polyline(tick, GOLD if is_today else Color(TEXT, 0.85), 4.5, true)


func _text(font: Font, text: String, centre_baseline: Vector2, font_size: int, color: Color) -> void:
	var w: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	draw_string(font, centre_baseline - Vector2(w * 0.5, 0.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)


static func _box(bg: Color, border: Color, width: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = bg
	box.border_color = border
	box.set_border_width_all(width)
	box.set_corner_radius_all(10)
	box.anti_aliasing = true
	return box
