extends PanelContainer
## Shop card for a utility bought with Echoes (Nova Charge, Magnetar): how
## many the player owns, the price, and Buy 1 / Buy 5. The Shop asks for
## confirmation (purchase_requested). Set item_id before adding it to the
## tree; its name, icon and description come from item_data.gd.

signal purchase_requested(amount: int)

const TAP_MAX_DRAG: float = 24.0
const ItemData = preload("res://Scripts/item_data.gd")

var item_id: String = "nova_charge"

@onready var _owned_value: Label = $VBox/Top/Info/OwnedPill/HBox/Value
@onready var _price_value: Label = $VBox/PriceRow/Value
@onready var _buy1: Panel = $VBox/Buttons/Buy1
@onready var _buy5: Panel = $VBox/Buttons/Buy5

var _press_position: Vector2


func _ready() -> void:
	var item: Dictionary = ItemData.get_item(item_id)
	$VBox/Top/Info/NameLabel.text = String(item["name"]).to_upper()
	$VBox/Description.text = item["description"]
	$VBox/Top/IconFrame/Icon.texture = load(item["icon"])
	_price_value.text = tr("%d ECHOES") % _price()
	_wire(_buy1, 1)
	_wire(_buy5, 5)
	InventoryManager.utility_changed.connect(func(id: String, _total: int):
		if id == item_id:
			_refresh())
	MetaProgression.echoes_changed.connect(func(_total: int): _refresh())
	_refresh()


func _refresh() -> void:
	_owned_value.text = str(InventoryManager.get_item_amount(item_id))
	# Dim what the player can't afford (tapping still opens the dialog, which
	# says how many Echoes are missing).
	_buy1.modulate.a = 1.0 if MetaProgression.echoes >= _price() else 0.45
	_buy5.modulate.a = 1.0 if MetaProgression.echoes >= _price() * 5 else 0.45


func _price() -> int:
	return InventoryManager.utility_price(item_id)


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
