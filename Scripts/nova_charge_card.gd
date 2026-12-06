extends PanelContainer
## Shop card for Nova Charges: how many the player owns, the price in Echoes,
## and Buy 1 / Buy 5. The Shop asks for confirmation (purchase_requested).

signal purchase_requested(amount: int)

const TAP_MAX_DRAG: float = 24.0

@onready var _owned_value: Label = $VBox/Top/Info/OwnedPill/HBox/Value
@onready var _price_value: Label = $VBox/PriceRow/Value
@onready var _buy1: Panel = $VBox/Buttons/Buy1
@onready var _buy5: Panel = $VBox/Buttons/Buy5

var _press_position: Vector2


func _ready() -> void:
	_price_value.text = tr("%d ECHOES") % InventoryManager.NOVA_CHARGE_PRICE
	_wire(_buy1, 1)
	_wire(_buy5, 5)
	InventoryManager.nova_charges_changed.connect(func(_total: int): _refresh())
	MetaProgression.echoes_changed.connect(func(_total: int): _refresh())
	_refresh()


func _refresh() -> void:
	_owned_value.text = str(InventoryManager.nova_charges)
	# Dim what the player can't afford (tapping still opens the dialog, which
	# says how many Echoes are missing).
	_buy1.modulate.a = 1.0 if MetaProgression.echoes >= InventoryManager.NOVA_CHARGE_PRICE else 0.45
	_buy5.modulate.a = 1.0 if MetaProgression.echoes >= InventoryManager.NOVA_CHARGE_PRICE * 5 else 0.45


## Taps only (a drag scrolls the grid).
func _wire(button: Panel, amount: int) -> void:
	button.gui_input.connect(func(event: InputEvent):
		if not (event is InputEventScreenTouch):
			return
		if event.is_pressed():
			_press_position = event.position
		elif event.position.distance_to(_press_position) <= TAP_MAX_DRAG:
			purchase_requested.emit(amount)
	)


## The owned count pops after a purchase.
func pulse_owned() -> void:
	_owned_value.pivot_offset = _owned_value.size * 0.5
	var tween := create_tween()
	tween.tween_property(_owned_value, "scale", Vector2(1.3, 1.3), 0.1)
	tween.tween_property(_owned_value, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_SINE)
