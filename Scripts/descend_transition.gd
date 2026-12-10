extends CanvasLayer

## Full-screen veil shown between the Home screen and world.tscn. Godot's
## default frame during a scene swap is plain black; this replaces it with the
## game's own dark backdrop plus a randomly picked gameplay hint. It stays up
## until the world calls finish(), then fades away quickly.
##
## Autoloaded as DescendTransition.

const HINTS: Array[String] = [
	"Collect exp drops to level up.",
	"Your weapon auto-aims. Drag the fire stick when you want to manually aim.",
	"Reload your weapon before committing to a crowd.",
	"Bosses hit harder than regular enemies.",
	"Anchor Shards revive you.",
	"Check the Satellite on orbit for Anchor Shards.",
	"Beware of your position during early phase of waves.",
	"Stop shooting and prioritize escaping when you're surrounded.",
	"Utilities such as Nova Charge are draggable: drag one onto the field, or tap it to drop it at the center.",
	# Elemental reactions (on_run_features.gd)
	"Different elements react with each other differently.",
	"Fire reaching a frozen enemy makes it melt in a burst of damage.",
	"Freezing a burning enemy puts its fire out.",
	"Freezing a bleeding enemy stops its bleeding.",
	"A storm passing through a burning enemy becomes a wild fire, leaving the ground behind it burning.",
	"Lightning striking a burning enemy causes an overload.",
	"Lightning striking a frozen enemy causes superconduct.",
]
## First two descends always show the core-loop hint; later ones pick randomly.
const FIRST_RUN_HINT_COUNT: int = 2
const FADE_OUT_TIME: float = 0.3
## A scene load can stall the main thread for a second or more. A plain Tween
## would swallow the whole fade on the first fat delta, so step it by hand and
## cap the per-frame amount: the fade always takes at least ~9 frames.
const MAX_FADE_STEP: float = 1.0 / 30.0

@onready var _veil: Control = $Veil
@onready var _hint: Label = $Veil/HintCenter/Hint

var _active: bool = false
var _shown: float = 1.0
var _hold_frames: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process(false)
	_veil.visible = false


## Call just before switching from Home into the run.
func begin() -> void:
	set_process(false)
	var run_number: int = MetaProgression.register_run_started()
	_hint.text = _hint_for(run_number)
	_shown = 1.0
	_veil.modulate.a = 1.0
	_veil.visible = true
	_active = true


## The first two runs teach the core loop; after that the pool rotates.
func _hint_for(run_number: int) -> String:
	if run_number <= FIRST_RUN_HINT_COUNT:
		return HINTS[0]
	return HINTS.pick_random()


## Call from world's _ready, once the run scene is fully in place.
func finish() -> void:
	if not _active:
		return
	_active = false
	_shown = 1.0
	_hold_frames = 1   # let the world draw once under an opaque veil
	_veil.modulate.a = 1.0
	set_process(true)


func _process(delta: float) -> void:
	if _hold_frames > 0:
		_hold_frames -= 1
		return

	_shown = maxf(_shown - minf(delta, MAX_FADE_STEP) / FADE_OUT_TIME, 0.0)
	_veil.modulate.a = _shown
	if _shown <= 0.0:
		set_process(false)
		_veil.hide()
