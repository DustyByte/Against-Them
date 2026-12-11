extends Camera2D

var isActive: bool = true
var noiseGenerator: FastNoiseLite = FastNoiseLite.new()
var shakeDuration: float = 0.3

## A one-off shake: jumps to its strength and eases to nothing over
## shakeDuration (the strongest current one wins).
var _trauma: float = 0.0
var _traumaFade: float = 0.0          # per second
## Steady rumbles held by their sources (e.g. a thick locked-on Wisp beam)
## until they set theirs back to 0. Shakes and rumbles don't add up: the
## camera shakes at whichever is strongest.
var _rumbles: Dictionary = {}         # source instance id -> strength


func activate() -> void:
	global.activeCamera = self
	isActive = true


func _ready() -> void:
	activate()


func shake(trauma: float) -> void:
	if trauma >= _trauma:
		_trauma = trauma
		_traumaFade = trauma / shakeDuration


func set_rumble(source: Object, strength: float) -> void:
	var id: int = source.get_instance_id()
	if strength > 0.0:
		_rumbles[id] = strength
	else:
		_rumbles.erase(id)


func _process(delta: float) -> void:
	var level: float = _trauma
	for id in _rumbles:
		level = maxf(level, _rumbles[id])
	_trauma = maxf(_trauma - _traumaFade * delta, 0.0)
	if level <= 0.0:
		offset = Vector2.ZERO
		return
	var t: float = Time.get_ticks_usec()
	offset.x = noiseGenerator.get_noise_1d(t) * level
	offset.y = noiseGenerator.get_noise_1d(t * 1.1) * level
