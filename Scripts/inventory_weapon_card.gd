extends PanelContainer
## Inventory cell for an owned weapon: its picture, name and an Equip button
## that shows "Equipped" on the weapon Echo carries into a run.

signal equip_tapped(weapon_id: String)

const TAP_MAX_DRAG: float = 24.0

@onready var _image: TextureRect = $VBox/Stage/Pad/Image
@onready var _name_label: Label = $VBox/NameLabel
@onready var _button: Panel = $VBox/EquipButton
@onready var _button_label: Label = $VBox/EquipButton/Label

var weapon_id: String = ""
var _press_positions: Dictionary = {}


func setup(weapon: Dictionary) -> void:
	weapon_id = weapon["id"]
	_name_label.text = String(weapon["name"]).to_upper()
	_image.texture = load(weapon["image"])
	_connect_tap(_button, func(): equip_tapped.emit(weapon_id))
	refresh()


func refresh() -> void:
	var equipped: bool = InventoryManager.equipped_weapon == weapon_id
	_button_label.text = "EQUIPPED" if equipped else "EQUIP"
	_button.modulate.a = 0.45 if equipped else 1.0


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
