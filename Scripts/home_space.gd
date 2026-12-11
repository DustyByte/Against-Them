extends Node2D

## The drifting far layer of the Home backdrop (space_backdrop.gdshader):
## behind it the Space rect (the sky's gradient), in front the Stars rect (star
## clusters, then stray stars). Farther drifts slower: nebulas, then clusters,
## then the stray stars.
## - Nebulas: the flat nebula drawings (Assets/World Objects/Nebulas), at most
##   MAX_NEBULAS, never overlapping or crowding each other. They drift left
##   like the stars; one that leaves comes back from the right as another
##   nebula, at a free height.
## - Galaxies: all six galaxy drawings (Assets/World Objects/Galaxies), smaller
##   and dimmer than the nebulas and behind them: so far away they don't move
##   at all. Their spots are baked (GALAXY_LAYOUTS: well spread, clear of
##   Umbra); each visit picks one of the sets. Nebulas also start clear of
##   Umbra (later they drift past it).
## - Star clusters: their centres live here and are handed to the shader each
##   frame. Each drifts at its own speed, and they are kept apart in height so
##   they never meet when one overtakes another.
## Cost: 10 sprites (the 6 galaxies never move), and 3 shader parameters set a frame.

const NEBULAS: Array[Texture2D] = [
	preload("res://Assets/World Objects/Nebulas/nebula_1.png"),
	preload("res://Assets/World Objects/Nebulas/nebula_2.png"),
	preload("res://Assets/World Objects/Nebulas/nebula_3.png"),
	preload("res://Assets/World Objects/Nebulas/nebula_4.png"),
	preload("res://Assets/World Objects/Nebulas/nebula_5.png"),
	preload("res://Assets/World Objects/Nebulas/nebula_6.png"),
]
const GALAXIES: Array[Texture2D] = [
	preload("res://Assets/World Objects/Galaxies/galaxy_1.png"),
	preload("res://Assets/World Objects/Galaxies/galaxy_2.png"),
	preload("res://Assets/World Objects/Galaxies/galaxy_3.png"),
	preload("res://Assets/World Objects/Galaxies/galaxy_4.png"),
	preload("res://Assets/World Objects/Galaxies/galaxy_5.png"),
	preload("res://Assets/World Objects/Galaxies/galaxy_6.png"),
]
## Baked galaxy layouts (Tools/bake_galaxies.py): one is picked per visit. Per
## galaxy: [drawing (GALAXIES index), x (share of the screen width), y (share
## of its height), width (share of its height), mirrored]. Spread so the
## smallest gap between two galaxies, or a galaxy and Umbra, is as big as it
## can be; clear of Umbra from 16:9 to 20:9. On a squarer screen any galaxy
## that would sit behind Umbra is left out.
const GALAXY_LAYOUTS: Array = [
	[   # smallest gap 0.42 of the screen height
		[0, 0.959, 0.097, 0.059, false],
		[1, 0.968, 0.943, 0.052, false],
		[2, 0.049, 0.339, 0.063, true],
		[3, 0.313, 0.389, 0.069, false],
		[4, 0.386, 0.858, 0.046, true],
		[5, 0.146, 0.728, 0.059, true],
	],
	[   # smallest gap 0.41 of the screen height
		[0, 0.954, 0.067, 0.064, false],
		[1, 0.365, 0.474, 0.051, false],
		[2, 0.285, 0.893, 0.066, false],
		[3, 0.485, 0.064, 0.059, false],
		[4, 0.078, 0.670, 0.054, false],
		[5, 0.965, 0.944, 0.058, false],
	],
	[   # smallest gap 0.41 of the screen height
		[0, 0.936, 0.066, 0.056, false],
		[1, 0.151, 0.172, 0.060, true],
		[2, 0.181, 0.932, 0.063, false],
		[3, 0.281, 0.511, 0.067, true],
		[4, 0.037, 0.610, 0.050, true],
		[5, 0.963, 0.943, 0.063, false],
	],
	[   # smallest gap 0.41 of the screen height
		[0, 0.295, 0.107, 0.064, false],
		[1, 0.937, 0.067, 0.056, true],
		[2, 0.388, 0.914, 0.057, false],
		[3, 0.233, 0.503, 0.057, false],
		[4, 0.059, 0.908, 0.050, true],
		[5, 0.963, 0.941, 0.068, true],
	],
]
## Umbra's disc (and a bit of its glow) as a share of its radius: galaxies,
## and nebulas when first placed, keep out of it.
const UMBRA_CLEARANCE: float = 1.15
## The farthest things: dimmer and more see-through than the nebulas.
const GALAXY_TINT := Color(0.62, 0.66, 0.82, 0.45)

const MAX_NEBULAS: int = 4
const MIN_NEBULAS: int = 4   # always 4 (= MAX_NEBULAS)
## A nebula's width, as a share of the screen height (they are far away).
const NEBULA_WIDTH := Vector2(0.10, 0.155)
## Least space between two nebulas, as a share of the screen height.
const NEBULA_GAP: float = 0.07
## Screen px a second, leftwards: the slowest, being the farthest (clusters
## 1.2-2.1, stray stars 3-5).
const NEBULA_SPEED: float = 0.8
## Far away: dimmer and a little see-through, so the stars behind still show.
const NEBULA_TINT := Color(0.72, 0.76, 0.9, 0.55)

## Star clusters: size (share of screen height), density, speed (px/s left).
const CLUSTERS: Array = [
	[0.019, 1.0, 1.2],
	[0.026, 0.85, 1.6],
	[0.0225, 0.95, 2.1],
]
## Least height between two clusters' centres, as a share of the screen height.
const CLUSTER_GAP: float = 0.28

var _space: ShaderMaterial
var _screen := Vector2.ZERO
var _nebulas: Array[Sprite2D] = []
var _galaxies: Array[Sprite2D] = []
var _umbra_at := Vector2.ZERO
var _umbra_radius: float = 0.0
var _galaxy_layout: Array = GALAXY_LAYOUTS.pick_random()   # this visit's
var _clusters: Array = []   # per cluster: [centre px, radius px, density, speed, shift px]


func _ready() -> void:
	_space = get_parent().get_node("Stars").material
	get_viewport().size_changed.connect(_lay_out)
	_lay_out()


## Places everything anew for the screen size (at start, and if it changes).
func _lay_out() -> void:
	_screen = get_viewport_rect().size
	# Where Umbra is (home.gd's _update_layout puts it there).
	_umbra_at = _screen * owner.PLANET_CENTER
	_umbra_radius = _screen.y * owner.PLANET_HEIGHT_RATIO * 0.5 * UMBRA_CLEARANCE
	for n in _nebulas + _galaxies:
		n.queue_free()
	_nebulas.clear()
	_galaxies.clear()
	# Galaxies first, so they're drawn behind the nebulas.
	for spot: Array in _galaxy_layout:
		var g := Sprite2D.new()
		g.texture = GALAXIES[spot[0]]
		g.modulate = GALAXY_TINT
		g.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		g.flip_h = spot[4]
		g.scale = Vector2.ONE * spot[3] * _screen.y / g.texture.get_width()
		g.position = Vector2(spot[1] * _screen.x, spot[2] * _screen.y)
		if _behind_umbra(_box(g, g.position)):
			g.free()   # a squarer screen than the layouts were made for
			continue
		add_child(g)
		_galaxies.append(g)
	var count: int = randi_range(MIN_NEBULAS, MAX_NEBULAS)
	for i in count:
		var n := Sprite2D.new()
		n.modulate = NEBULA_TINT
		n.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS   # drawn far smaller than the art
		add_child(n)
		_nebulas.append(n)
		_dress_nebula(n)
		# Anywhere on screen to start with, wherever there's room.
		if not _place(n, -_width(n) * 0.3, _screen.x + _width(n) * 0.3, true):
			n.visible = false
	_clusters.clear()
	# Spread across the width to start with: one in each third, in random order.
	var thirds: Array = [0, 1, 2]
	thirds.shuffle()
	for i in CLUSTERS.size():
		var c: Array = CLUSTERS[i]
		var radius: float = c[0] * _screen.y
		var cl: Array = [Vector2.ZERO, radius, c[1], c[2], Vector2.ZERO]
		var x: float = (thirds[i] + randf_range(0.2, 0.8)) / 3.0 * _screen.x
		cl[0] = Vector2(x, _free_cluster_height(cl))
		_clusters.append(cl)


func _process(delta: float) -> void:
	for n in _nebulas:
		if not n.visible:
			# Waiting for room on the right.
			if _place(n, _screen.x + _width(n) * 0.6, _screen.x + _width(n) * 0.6):
				n.visible = true
			continue
		n.position.x -= NEBULA_SPEED * delta
		if n.position.x < -_width(n) * 0.6:
			n.visible = false   # comes back from the right as another nebula
			_dress_nebula(n)

	var params: Array[StringName] = [&"cluster_1", &"cluster_2", &"cluster_3"]
	var shifts: Array[StringName] = [&"cluster_shift_1", &"cluster_shift_2", &"cluster_shift_3"]
	for i in _clusters.size():
		var cl: Array = _clusters[i]
		var step := Vector2(cl[3] * delta, 0.0)
		cl[0] -= step
		cl[4] += step   # its stars move with it
		if cl[0].x < -cl[1] * 2.5:
			cl[0] = Vector2(_screen.x + cl[1] * 2.5, _free_cluster_height(cl))
		_space.set_shader_parameter(params[i], Vector4(cl[0].x / _screen.x, cl[0].y / _screen.y, cl[1] / _screen.y, cl[2]))
		_space.set_shader_parameter(shifts[i], cl[4])


## A drawing not already on screen, a random size, either way round.
func _dress_nebula(n: Sprite2D) -> void:
	var used: Array = []
	for other in _nebulas:
		if other != n and other.visible:
			used.append(other.texture)
	var choices: Array = NEBULAS.filter(func(t): return not used.has(t))
	n.texture = choices.pick_random()
	n.flip_h = randf() < 0.5
	var width: float = randf_range(NEBULA_WIDTH.x, NEBULA_WIDTH.y) * _screen.y
	n.scale = Vector2.ONE * width / n.texture.get_width()


func _width(n: Sprite2D) -> float:
	return n.texture.get_width() * n.scale.x


func _box(n: Sprite2D, at: Vector2) -> Rect2:
	var size: Vector2 = n.texture.get_size() * n.scale
	return Rect2(at - size * 0.5, size)


## Puts `n` at a random spot with x in [from_x, to_x] that keeps clear of every
## other nebula. False if there's no room (it then waits).
func _place(n: Sprite2D, from_x: float, to_x: float, avoid_umbra: bool = false) -> bool:
	var gap: float = NEBULA_GAP * _screen.y
	var half_h: float = n.texture.get_height() * n.scale.y * 0.5
	for attempt in 40:
		var at := Vector2(randf_range(from_x, to_x), randf_range(half_h * 0.4, _screen.y - half_h * 0.4))
		var box: Rect2 = _box(n, at).grow(gap)
		var clear: bool = not (avoid_umbra and _behind_umbra(_box(n, at)))
		for other in _nebulas:
			if other != n and other.visible and box.intersects(_box(other, other.position)):
				clear = false
				break
		if clear:
			n.position = at
			return true
	return false


## True if `box` touches Umbra's disc.
func _behind_umbra(box: Rect2) -> bool:
	var nearest := Vector2(clampf(_umbra_at.x, box.position.x, box.end.x), clampf(_umbra_at.y, box.position.y, box.end.y))
	return nearest.distance_to(_umbra_at) < _umbra_radius


## A height for cluster `cl` as far as it can get from the other clusters.
func _free_cluster_height(cl: Array) -> float:
	var best: float = 0.5 * _screen.y
	var best_gap: float = -1.0
	for attempt in 16:
		var y: float = randf_range(0.08, 0.92) * _screen.y
		var gap: float = INF
		for other in _clusters:
			if not is_same(other, cl):
				gap = minf(gap, absf(other[0].y - y))
		if gap >= CLUSTER_GAP * _screen.y:
			return y
		if gap > best_gap:
			best_gap = gap
			best = y
	return best
