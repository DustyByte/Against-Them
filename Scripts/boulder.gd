class_name Boulder
extends StaticBody2D

## One boulder of the world, placed and recycled by grass.gd as world blocks
## are made and freed (it keeps a pool, so walking around allocates nothing).
## There are a few kinds (different rocks); a pooled node takes whichever kind
## it is placed as.
##
## - Solid on physics layer 1: Echo walks around it, and bullets that hit world
##   objects (Rupture, Torcher, icicles) stop on it, sparking in its avgColor.
## - Enemies are steered around its footprint by EnemyCrowd (they don't use
##   physics), registered by grass.gd.
## - Its origin sits between the footprint's front and back edges, so the
##   y-sorted world draws Echo and enemies behind it or in front of it by where
##   they stand, and nobody can stand where that would look wrong.
## - Drawn as one sprite (Assets/World Objects/Rock 1-4.png), its cast shadow
##   (Rock1-4_shadow.png) on the ground below everything that walks (z -2: over
##   the ground, under grass, Echo and enemies), plus a few real
##   grass blades at its base, swaying with the field's wind shader and drawn
##   in front of it.
##
## The body itself is never scaled (physics bodies dislike it): size and
## mirroring go on the sprite and blades, and the collision shape is rebuilt.
##
## Per kind, everything below is from its footprint centre, unflipped, at
## size 1, in world px (texture px x its KIND_SCALES).

const TEXTURES: Array[Texture2D] = [
	preload("res://Assets/World Objects/Rock 1.png"),
	preload("res://Assets/World Objects/Rock 2.png"),
	preload("res://Assets/World Objects/Rock 3.png"),
	preload("res://Assets/World Objects/Rock 4.png"),
]
## Each rock's art is drawn this much bigger than its texture (the small ones
## are lifted a little so they read as rocks, not pebbles).
const KIND_SCALES: Array[float] = [1.0, 1.3, 1.4, 1.5]
## Each rock's cast shadow, drawn on the ground layer.
const SHADOWS: Array[Texture2D] = [
	preload("res://Assets/World Objects/Rock1_shadow.png"),
	preload("res://Assets/World Objects/Rock2_shadow.png"),
	preload("res://Assets/World Objects/Rock3_shadow.png"),
	preload("res://Assets/World Objects/Rock4_shadow.png"),
]
## Where each shadow's top-left sits on its rock's texture, in texture px (as
## in the RockN_preview.png drawings).
const SHADOW_POSITIONS: Array[Vector2] = [Vector2(418, 276), Vector2(26, 54), Vector2(103, 36), Vector2(44, 8)]
## Light comes from the left in the world, so a shadow always falls to the
## right: a mirrored rock never mirrors its shadow, it gets its own (as in the
## RockN_H-flipped_preview.png drawings). Per kind: [texture, top-left on the
## mirrored rock's texture in px, drawn mirrored]. Rock 2's is its usual
## shadow mirrored; Rock 4 is symmetric, so null: its usual shadow, as is.
const FLIPPED_SHADOWS: Array = [
	[preload("res://Assets/World Objects/Rock1_H-flipped_shadow.png"), Vector2(391, 207), false],
	[preload("res://Assets/World Objects/Rock2_shadow.png"), Vector2(24, 54), true],
	[preload("res://Assets/World Objects/Rock3_H-flipped_shadow.png"), Vector2(79, 39), false],
	null,
]
## Where the footprint centre is on each texture, in texture px (the sprite's
## offset: minus that point): mid-way between the front of its base and a
## point well back under its bulk.
const SPRITE_OFFSETS: Array[Vector2] = [Vector2(-262, -380), Vector2(-146, -140), Vector2(-91, -107), Vector2(-68, -76)]
## Where it stands on the ground: an oval around its base, shallow in front,
## reaching well back under its bulk, so a crowd stands clear of it instead of
## hugging a flat picture. Only its convex hull is used (these are convex
## already), so there is no pocket for enemies to wedge into, and pushing out
## of a convex shape always has one clear way out. (Kind 0's at size 1 is
## also saved on the scene's CollisionPolygon2D so it shows in the editor;
## setup() replaces it with the sized, mirrored one. Update both if it changes.)
const FOOT_OUTLINES: Array = [
	[   # Rock 1: tall crag, crack lines, dark pit
		Vector2(250, 0), Vector2(231, 21.4), Vector2(176.8, 39.6), Vector2(95.7, 51.7),
		Vector2(0, 56), Vector2(-95.7, 51.7), Vector2(-176.8, 39.6), Vector2(-231, 21.4),
		Vector2(-250, 0), Vector2(-231, -57.4), Vector2(-176.8, -106.1), Vector2(-95.7, -138.6),
		Vector2(0, -150), Vector2(95.7, -138.6), Vector2(176.8, -106.1), Vector2(231, -57.4),
	],
	[   # Rock 2: long low stone lying on its side
		Vector2(182, 0), Vector2(168.1, 22.4), Vector2(128.7, 41.4), Vector2(69.6, 54),
		Vector2(0, 58.5), Vector2(-69.6, 54), Vector2(-128.7, 41.4), Vector2(-168.1, 22.4),
		Vector2(-182, 0), Vector2(-168.1, -47.3), Vector2(-128.7, -87.3), Vector2(-69.6, -114.1),
		Vector2(0, -123.5), Vector2(69.6, -114.1), Vector2(128.7, -87.3), Vector2(168.1, -47.3),
	],
	[   # Rock 3: small mound
		Vector2(123.2, 0), Vector2(113.8, 12.9), Vector2(87.1, 23.8), Vector2(47.1, 31),
		Vector2(0, 33.6), Vector2(-47.1, 31), Vector2(-87.1, 23.8), Vector2(-113.8, 12.9),
		Vector2(-123.2, 0), Vector2(-113.8, -27.9), Vector2(-87.1, -51.5), Vector2(-47.1, -67.3),
		Vector2(0, -72.8), Vector2(47.1, -67.3), Vector2(87.1, -51.5), Vector2(113.8, -27.9),
	],
	[   # Rock 4: small rock with the nebula glass
		Vector2(99, 0), Vector2(91.5, 11.5), Vector2(70, 21.2), Vector2(37.9, 27.7),
		Vector2(0, 30), Vector2(-37.9, 27.7), Vector2(-70, 21.2), Vector2(-91.5, 11.5),
		Vector2(-99, 0), Vector2(-91.5, -24.1), Vector2(-70, -44.5), Vector2(-37.9, -58.2),
		Vector2(0, -63), Vector2(37.9, -58.2), Vector2(70, -44.5), Vector2(91.5, -24.1),
	],
]
static var _hulls: Array[PackedVector2Array] = []
## Grass blades along the front of its base: offset and blade size.
const BLADE_SPOTS: Array = [
	[
		Vector3(-212.5, 24.5, 1.1), Vector3(-141.7, 41.1, 1.3), Vector3(-70.8, 48.7, 1.1), Vector3(0, 51, 1.2),
		Vector3(70.8, 48.7, 1.0), Vector3(141.7, 41.1, 1.2), Vector3(212.5, 24.5, 1.1),
	],
	[
		Vector3(-154.7, 24.3, 1.0), Vector3(-92.8, 43.8, 1.2), Vector3(-30.9, 51.1, 1.0), Vector3(30.9, 51.1, 1.1),
		Vector3(92.8, 43.8, 0.9), Vector3(154.7, 24.3, 1.1),
	],
	[
		Vector3(-104.7, 10.7, 1.0), Vector3(-34.9, 25.2, 1.2), Vector3(34.9, 25.2, 1.0), Vector3(104.7, 10.7, 1.1),
	],
	[
		Vector3(-84.2, 8.3, 1.0), Vector3(-28, 21.3, 1.2), Vector3(28, 21.3, 1.0), Vector3(84.2, 8.3, 1.1),
	],
]
const MAX_BLADES: int = 8
## Grass is left out of these ovals (its base, and a strip just in
## front), so none pokes through and the cleared patch follows the rock's
## shape instead of a square. Centre (position) and radii (size).
const CLEAR_OVALS: Array = [
	[Rect2(0, -47, 270, 113.3), Rect2(0, 56, 275, 14)],
	[Rect2(0, -32.5, 196.6, 100.1), Rect2(0, 58.5, 200.2, 18.2)],
	[Rect2(0, -19.6, 133.1, 58.5), Rect2(0, 33.6, 135.5, 19.6)],
	[Rect2(0, -16.5, 106.9, 51.2), Rect2(0, 30, 108.9, 21)],
]

@onready var _sprite: Sprite2D = $Sprite2D
@onready var _shadow: Sprite2D = $Shadow
@onready var _blades: MultiMeshInstance2D = $Blades
@onready var _shape: CollisionPolygon2D = $CollisionPolygon2D
var _blade_buffer := PackedFloat32Array()
## EnemyCrowd obstacle ids while placed (grass.gd), empty when pooled.
var obstacle_ids: Array[int] = []


## Placed at `at` (its footprint centre) as rock `kind`, `size` times as big,
## mirrored or not. The same `seed` gives the same blades, so a boulder looks
## the same when the player comes back. `grass_mesh` and `grass_material` are
## the field's own.
func setup(at: Vector2, kind: int, size: float, flip: bool, seed: int, grass_mesh: Mesh, grass_material: Material) -> void:
	position = at
	var mirror: float = -1.0 if flip else 1.0
	_sprite.texture = TEXTURES[kind]
	_sprite.offset = SPRITE_OFFSETS[kind]
	_sprite.scale = Vector2(mirror * KIND_SCALES[kind] * size, KIND_SCALES[kind] * size)
	var shadow: Array = shadow_layout(kind, flip)
	_shadow.texture = shadow[0]
	_shadow.offset = shadow[1]
	_shadow.flip_h = shadow[2]
	_shadow.scale = Vector2.ONE * KIND_SCALES[kind] * size   # never mirrored: see FLIPPED_SHADOWS
	_blades.scale = Vector2(mirror * size, size)

	_shape.polygon = footprint(Vector2.ZERO, kind, size, flip)

	if _blades.multimesh == null:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_2D
		mm.use_custom_data = true
		mm.mesh = grass_mesh
		mm.instance_count = MAX_BLADES
		_blades.multimesh = mm
		_blades.material = grass_material
		_blade_buffer.resize(MAX_BLADES * 12)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var shown: int = 0
	for spot: Vector3 in BLADE_SPOTS[kind]:
		if rng.randf() < 0.25:
			continue   # leave some out, so no two boulders look the same
		var s: float = spot.z * rng.randf_range(0.9, 1.1)
		var bi: int = shown * 12
		# 2x4 transform (scale only), then custom data: r = which grass texture.
		_blade_buffer[bi] = -s if rng.randf() < 0.5 else s
		_blade_buffer[bi + 3] = spot.x + rng.randf_range(-6.0, 6.0)
		_blade_buffer[bi + 5] = s
		_blade_buffer[bi + 7] = spot.y
		_blade_buffer[bi + 8] = rng.randi_range(0, 4)
		shown += 1
	_blades.multimesh.buffer = _blade_buffer
	_blades.multimesh.visible_instance_count = shown


## True if grass at `point` would sit under boulder `kind` placed at `at`.
## Static, for the worker thread that makes a block's grass.
static func covers(point: Vector2, at: Vector2, kind: int, size: float, flip: bool) -> bool:
	var local: Vector2 = (point - at) / size
	if flip:
		local.x = -local.x
	for oval: Rect2 in CLEAR_OVALS[kind]:
		var d: Vector2 = (local - oval.position) / oval.size
		if d.x * d.x + d.y * d.y < 1.0:
			return true
	return false


## Its footprint (the convex hull of its FOOT_OUTLINES row) placed at `at`,
## for its collision and EnemyCrowd. Main thread.
static func footprint(at: Vector2, kind: int, size: float, flip: bool) -> PackedVector2Array:
	if _hulls.is_empty():
		for outline in FOOT_OUTLINES:
			var hull: PackedVector2Array = Geometry2D.convex_hull(PackedVector2Array(outline))
			hull.resize(hull.size() - 1)   # convex_hull repeats the first point last
			_hulls.append(hull)
	var hull: PackedVector2Array = _hulls[kind]
	var out := PackedVector2Array()
	out.resize(hull.size())
	var mirror: float = -1.0 if flip else 1.0
	for i in hull.size():
		out[i] = at + Vector2(hull[i].x * mirror, hull[i].y) * size
	return out


## Its shadow as the Shadow sprite draws it (scale never mirrored):
## [texture, offset in texture px from the footprint centre, flip_h].
static func shadow_layout(kind: int, flip: bool) -> Array:
	var entry = FLIPPED_SHADOWS[kind] if flip else null
	if entry == null:   # unmirrored rock, or a symmetric one: its usual shadow
		return [SHADOWS[kind], SPRITE_OFFSETS[kind] + SHADOW_POSITIONS[kind], false]
	# The mirrored rock's texture px x lands at (x - width - offset.x) from the
	# footprint centre (the sprite mirrors round it).
	var width: float = TEXTURES[kind].get_width()
	var off: Vector2 = SPRITE_OFFSETS[kind]
	return [entry[0], Vector2(entry[1].x - width - off.x, off.y + entry[1].y), entry[2]]


## Its art rect in the world, for spacing boulders and clearing grass: the
## whole texture and its cast shadow, placed as setup() draws them. Static:
## used off the main thread while a block is generated.
static func art_rect_at(at: Vector2, kind: int, size: float, flip: bool) -> Rect2:
	var k: float = KIND_SCALES[kind] * size
	var r: Rect2 = Rect2(SPRITE_OFFSETS[kind] * k, Vector2(TEXTURES[kind].get_size()) * k)
	if flip:
		r.position.x = -r.end.x
	var shadow: Array = shadow_layout(kind, flip)
	r = r.merge(Rect2(shadow[1] * k, Vector2(shadow[0].get_size()) * k))
	r.position += at
	return r
