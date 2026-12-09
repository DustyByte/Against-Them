extends PanelContainer
## Shop card for one weapon (weapon_data.gd): its picture, name, a line about
## it, and its price in Echoes (or "Owned"). The Shop screen handles the
## purchase.

signal purchase_tapped(weapon_id: String)

const TAP_MAX_DRAG: float = 24.0
const PRICE_COLOR := Color(0.95, 0.88, 0.7, 1)
const SHORT_COLOR := Color(1.0, 0.55, 0.56, 1)

@onready var _image: TextureRect = $VBox/Stage/Pad/Image
@onready var _name_label: Label = $VBox/NameLabel
@onready var _desc: Label = $VBox/Desc
@onready var _options: VBoxContainer = $VBox/PurchaseArea/Options
@onready var _owned: PanelContainer = $VBox/PurchaseArea/Owned
@onready var _echoes_btn: Panel = $VBox/PurchaseArea/Options/EchoesButton
@onready var _price_value: Label = $VBox/PurchaseArea/Options/EchoesButton/HBox/Value

var weapon_id: String = ""
var _price: int = 0
var _press_positions: Dictionary = {}


func setup(weapon: Dictionary) -> void:
	weapon_id = weapon["id"]
	_price = weapon["price"]
	_name_label.text = String(weapon["name"]).to_upper()
	_desc.text = tr(String(weapon["description"]))
	_image.texture = load(weapon["image"])
	_price_value.text = str(_price)
	_connect_tap(_echoes_btn, func():
		if not InventoryManager.owns_weapon(weapon_id):
			purchase_tapped.emit(weapon_id))
	refresh()


## Owned weapons swap the price for "Owned"; an unaffordable price turns red.
func refresh() -> void:
	var owned: bool = InventoryManager.owns_weapon(weapon_id)
	# Hidden with alpha, not visibility, so owned cards keep the same height.
	_options.modulate.a = 0.0 if owned else 1.0
	_owned.visible = owned
	if not owned:
		_price_value.add_theme_color_override("font_color",
			PRICE_COLOR if MetaProgression.echoes >= _price else SHORT_COLOR)


func pulse_owned() -> void:
	await get_tree().process_frame
	_owned.pivot_offset = _owned.size * 0.5
	var tween := create_tween()
	tween.tween_property(_owned, "scale", Vector2(1.12, 1.12), 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(_owned, "scale", Vector2.ONE, 0.25)


## A tap is a touch released close to where it started, so dragging the grid
## to scroll doesn't count.
func _connect_tap(control: Control, action: Callable) -> void:
	control.gui_input.connect(func(event: InputEvent):
		if not (event is InputEventScreenTouch):
			return
		if event.is_pressed():
			_press_positions[control] = event.position
		elif event.position.distance_to(_press_positions.get(control, event.position)) <= TAP_MAX_DRAG:
			action.call()
	)
