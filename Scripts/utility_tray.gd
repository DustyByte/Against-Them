extends Control
## The run HUD's utility tray (bottom, right of centre, under the right thumb's
## reach): a horizontally scrollable row of
## slots, one per utility the player owns (a utility with none left drops out,
## and with none at all the tray isn't shown), each with its count. Drag a
## utility out of its slot over the field: its area is shown under the
## finger, and letting go drops it there. Letting go back over the tray
## cancels. A tap drops it at the centre of the screen. Once the row is wider
## than the tray, a mostly sideways drag scrolls it instead.
##
## Touch is read in _input with the finger's index, like the joystick and the
## fire stick, so it works while the other thumb moves or shoots. A mouse works
## too (the project emulates touch from the mouse).
## Drawn with _draw (no textures but the icons); redrawn only on change.

const SLOT: float = 92.0
const GAP: float = 12.0
const PAD: float = 12.0
const VISIBLE_SLOTS: int = 4
## Its left edge sits at LEFT_ANCHOR of the screen's width, MARGIN_BOTTOM up
## from the bottom; it grows rightwards as utilities are added (up to
## VISIBLE_SLOTS, about 430 px, still clear of the fire stick above).
const LEFT_ANCHOR: float = 0.53
const MARGIN_BOTTOM: float = 26.0
const PULL_DISTANCE: float = 14.0        # a drag this far lifts a utility out
const SCROLL_DISTANCE: float = 10.0
const ACCENT := Color(0.62, 0.88, 0.95)
const FONT: FontFile = preload("res://Resources/Copperplate.otf")

## Every utility, in tray order. Counts come from InventoryManager by id;
## `radius` (world px) is drawn under the finger while dragging.
var _all: Array[Dictionary] = [
	{ "id": "nova_charge", "icon": preload("res://Assets/Weapons/Nova Charge/HighRes.png"), "radius": NovaCharge.RADIUS, "color": Color(1.0, 0.45, 0.32) },
	# Pulls to Echo wherever it's dropped: no area to show.
	{ "id": "magnetar", "icon": preload("res://Assets/HUD Elements/magnetar_icon.svg"), "radius": 0.0, "color": Magnetar.COLOR },
]
## The ones shown: those the player has at least one of (_refresh()).
var _utilities: Array[Dictionary] = []
var _refreshAfterDrag: bool = false

var _scroll: float = 0.0
var _finger: int = -1
var _pressSlot: int = -1
var _pressPos: Vector2
var _mode: int = 0                       # 0 undecided, 1 scrolling, 2 dragging a utility
var _scrollAtPress: float = 0.0
var _dragPos: Vector2
var _ghost: Control = null
var _pulse: Dictionary = {}              # utility id -> 0..1 pop after a drop
var _box: StyleBoxFlat                   # made once; colours set per slot as it draws
var _slotBox: StyleBoxFlat


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	anchor_left = LEFT_ANCHOR; anchor_right = LEFT_ANCHOR
	anchor_top = 1.0; anchor_bottom = 1.0
	offset_left = 0.0
	offset_bottom = -MARGIN_BOTTOM
	offset_top = offset_bottom - (SLOT + PAD * 2.0)
	clip_contents = true
	_box = StyleBoxFlat.new()
	_box.bg_color = Color(0.03, 0.045, 0.07, 0.6)   # no borders: soft fills only
	_box.set_corner_radius_all(12)
	_slotBox = StyleBoxFlat.new()
	_slotBox.set_corner_radius_all(10)
	InventoryManager.utility_changed.connect(func(_id: String, _total: int): _refresh())
	_refresh()


## Shows only the utilities the player has; hides the tray if none. Only as
## wide as it needs to be, up to VISIBLE_SLOTS (more scroll). Waits while a
## utility is being dragged, so the slot under the finger doesn't move.
func _refresh() -> void:
	if _mode == 2:
		_refreshAfterDrag = true
		return
	_refreshAfterDrag = false
	_utilities.clear()
	for u in _all:
		if _count(u.id) > 0:
			_utilities.append(u)
	visible = not _utilities.is_empty()
	if not visible:
		if _finger != -1:
			_cancel()
		return
	var shown: int = mini(_utilities.size(), VISIBLE_SLOTS)
	offset_right = offset_left + PAD * 2.0 + SLOT * shown + GAP * (shown - 1)
	_scroll = clampf(_scroll, 0.0, maxf(_content_width() - (offset_right - offset_left), 0.0))
	queue_redraw()


func _count(id: String) -> int:
	return InventoryManager.get_item_amount(id)


func _content_width() -> float:
	return PAD * 2.0 + SLOT * _utilities.size() + GAP * (_utilities.size() - 1)


func _slot_rect(i: int) -> Rect2:
	return Rect2(Vector2(PAD + i * (SLOT + GAP) - _scroll, PAD), Vector2(SLOT, SLOT))


func _slot_at(screen_pos: Vector2) -> int:
	var local: Vector2 = screen_pos - get_global_rect().position
	for i in _utilities.size():
		if _slot_rect(i).has_point(local):
			return i
	return -1


# --- Input ---------------------------------------------------------------------

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			if _finger == -1 and visible and not get_tree().paused and get_global_rect().has_point(event.position):
				_finger = event.index
				_pressPos = event.position
				_pressSlot = _slot_at(event.position)
				_scrollAtPress = _scroll
				_mode = 0
				get_viewport().set_input_as_handled()
		elif event.index == _finger:
			_release(event.position)
			get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag and event.index == _finger:
		get_viewport().set_input_as_handled()
		if get_tree().paused:
			_cancel()   # a choice screen opened mid-drag
			return
		var d: Vector2 = event.position - _pressPos
		if _mode == 0:
			# Towards the field is usually up and to the left, so any direction
			# lifts the utility out, unless the row can scroll and the drag is
			# mostly sideways.
			var scrollable: bool = _content_width() > size.x + 0.5
			if scrollable and absf(d.x) >= SCROLL_DISTANCE and absf(d.x) > 2.0 * absf(d.y):
				_mode = 1
			elif d.length() >= PULL_DISTANCE and _pressSlot != -1 \
					and _count(_utilities[_pressSlot].id) > 0:
				_start_drag(event.position)
		if _mode == 1:
			_scroll = clampf(_scrollAtPress - d.x, 0.0, maxf(_content_width() - size.x, 0.0))
			queue_redraw()
		elif _mode == 2:
			_dragPos = event.position
			if _ghost:
				_ghost.queue_redraw()


func _release(pos: Vector2) -> void:
	if _mode == 2:
		if not get_global_rect().has_point(pos):
			_drop(_pressSlot, pos)
		_end_drag()
	elif _mode == 0 and _pressSlot != -1:
		# A tap drops it at the centre of the screen (where Echo is).
		_drop(_pressSlot, get_viewport_rect().size * 0.5)
	_finger = -1
	_mode = 0
	_refresh()   # drops out what ran out


func _cancel() -> void:
	if _mode == 2:
		_end_drag()
	_finger = -1
	_mode = 0
	if _refreshAfterDrag:
		_refreshAfterDrag = false
		_refresh()


func _notification(what: int) -> void:
	# Paused (level-up, pause menu): put back anything being dragged.
	if what == NOTIFICATION_PAUSED and _finger != -1:
		_cancel()


# --- Dragging ------------------------------------------------------------------

func _start_drag(pos: Vector2) -> void:
	_mode = 2
	_dragPos = pos
	_ghost = Control.new()
	_ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ghost.set_anchors_preset(Control.PRESET_FULL_RECT)
	# Bound to the ghost itself: it can still draw once after _end_drag()
	# (queue_free waits for the frame's end), when _ghost is already null.
	_ghost.draw.connect(_draw_ghost.bind(_ghost, _utilities[_pressSlot]))
	get_parent().add_child(_ghost)
	queue_redraw()


func _end_drag() -> void:
	if is_instance_valid(_ghost):
		_ghost.hide()   # gone this frame, freed at its end
		_ghost.queue_free()
	_ghost = null
	queue_redraw()


## Under the finger: the area it will hit (scaled to the camera), and the
## utility itself a little above the finger so the thumb doesn't hide it.
func _draw_ghost(g: Control, u: Dictionary) -> void:
	var p: Vector2 = _dragPos
	var over_tray: bool = get_global_rect().has_point(p)
	var zoom: float = global.activeCamera.zoom.x if is_instance_valid(global.activeCamera) else 0.6
	var r: float = u.radius * zoom
	var c: Color = u.color
	var a: float = 0.25 if over_tray else 1.0
	if r > 0.0:
		g.draw_circle(p, r, Color(c, 0.07 * a))
		g.draw_arc(p, r, 0.0, TAU, 96, Color(c, 0.75 * a), 2.5, true)
		g.draw_arc(p, r - 7.0, 0.0, TAU, 96, Color(c, 0.2 * a), 1.5, true)
	g.draw_circle(p, 5.0, Color(c, 0.9 * a))
	var icon_size := Vector2(72.0, 72.0)
	icon_size = _fit(u.icon, icon_size.x)
	g.draw_texture_rect(u.icon, Rect2(p - Vector2(icon_size.x * 0.5, icon_size.y + 34.0), icon_size), false, Color(1, 1, 1, 0.95 * a))


func _drop(slot: int, screen_pos: Vector2) -> void:
	var u: Dictionary = _utilities[slot]
	var world_pos: Vector2 = global.WORLD.get_viewport().get_canvas_transform().affine_inverse() * screen_pos
	match u.id:
		"nova_charge":
			if not InventoryManager.use_nova_charge():
				return
			var charge := NovaCharge.new()
			charge.global_position = world_pos
			global.WORLD.add_child(charge)
		"magnetar":
			if not InventoryManager.use_utility("magnetar"):
				return
			global.WORLD.add_child(Magnetar.new())
	var id: String = u.id
	_pulse[id] = 1.0
	var tween := create_tween()
	tween.tween_method(func(v: float):
		_pulse[id] = v
		queue_redraw(), 1.0, 0.0, 0.35)


# --- Drawing -------------------------------------------------------------------

func _draw() -> void:
	draw_style_box(_box, Rect2(Vector2.ZERO, size))
	for i in _utilities.size():
		var u: Dictionary = _utilities[i]
		var r: Rect2 = _slot_rect(i)
		if r.end.x < 0.0 or r.position.x > size.x:
			continue
		var count: int = _count(u.id)
		var lifted: bool = _mode == 2 and i == _pressSlot
		var pop: float = _pulse.get(u.id, 0.0)
		_slotBox.bg_color = Color(u.color, (0.16 if count > 0 else 0.07) + 0.14 * pop)
		draw_style_box(_slotBox, r)
		var dim: float = 1.0 if count > 0 else 0.3
		if lifted:
			dim *= 0.35
		var icon_box: Rect2 = r.grow(-10.0 + 4.0 * pop)
		var icon_fit: Vector2 = _fit(u.icon, icon_box.size.x)
		var icon_r := Rect2(icon_box.get_center() - icon_fit * 0.5, icon_fit)
		draw_texture_rect(u.icon, icon_r, false, Color(1, 1, 1, dim))
		# Count, bottom right of the slot.
		var text: String = "x%d" % count
		var font_size: int = 20
		var tw: float = FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		var tp := Vector2(r.end.x - tw - 8.0, r.end.y - 8.0)
		draw_string_outline(FONT, tp, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 6, Color(0.03, 0.06, 0.1, 0.6))
		draw_string(FONT, tp, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color(0.93, 0.96, 1.0, dim if count > 0 else 0.5))


## The texture's size scaled to fit a square of side `side`, keeping its shape.
func _fit(tex: Texture2D, side: float) -> Vector2:
	var t: Vector2 = tex.get_size()
	return t * (side / maxf(t.x, t.y))
