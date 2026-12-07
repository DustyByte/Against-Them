extends "res://Scripts/tabbed_screen.gd"
## Shop screen: skins (bought with Echoes or unlocked by watching ads), and
## utilities (Anchor Shards from ads; Nova Charges and Magnetars for Echoes).

const ANCHOR_SHARD_CARD: PackedScene = preload("res://Scenes/HUD/anchor_shard_card.tscn")
const UTILITY_CARD: PackedScene = preload("res://Scenes/HUD/nova_charge_card.tscn")   # any utility bought with Echoes
const SKIN_CARD: PackedScene = preload("res://Scenes/HUD/skin_card.tscn")
const CONFIRM_SCENE: PackedScene = preload("res://Scenes/HUD/purchase_confirm.tscn")
const SkinData = preload("res://Scripts/skin_data.gd")

var _skin_cards: Array = []


## Add a name here to get a new tab and page.
func _tab_names() -> Array[String]:
	return ["Skins", "Utilities"]   # the first opens with the shop

func _translate_tab_names() -> bool:
	return false   # SKINS and UTILITIES stay English in every language


func _populate() -> void:
	_populate_skins()
	_populate_utilities()
	MetaProgression.echoes_changed.connect(func(_total: int): _refresh_skin_cards())
	InventoryManager.skins_changed.connect(_refresh_skin_cards)


func _populate_skins() -> void:
	var grid: GridContainer = _grids["Skins"]
	for skin: Dictionary in SkinData.SKINS:
		var card := SKIN_CARD.instantiate()
		grid.add_child(card)
		card.setup(skin)
		card.preview_tapped.connect(func(id: String): _open_skin_viewer(SkinData.get_skin(id)))
		card.purchase_tapped.connect(_open_skin_purchase)
		card.ad_tapped.connect(func(_id: String):
			if _overlay == null:
				_play_ui_sfx()
				card.watch_ad())
		_skin_cards.append(card)
	_fill_last_row(grid)


func _populate_utilities() -> void:
	var grid: GridContainer = _grids["Utilities"]
	grid.add_child(ANCHOR_SHARD_CARD.instantiate())
	for id in ["nova_charge", "magnetar"]:
		var card := UTILITY_CARD.instantiate()
		card.item_id = id
		grid.add_child(card)
		card.purchase_requested.connect(_open_utility_purchase.bind(id, card))
	_fill_last_row(grid)


## "Buy a X?" / "Buy %d Xs?" for each utility (keys in strings.csv).
const PURCHASE_MESSAGES: Dictionary = {
	"nova_charge": ["Nova Charge", "Buy a Nova Charge?", "Buy %d Nova Charges?"],
	"magnetar": ["Magnetar", "Buy a Magnetar?", "Buy %d Magnetars?"],
}


func _open_utility_purchase(amount: int, id: String, card: Control) -> void:
	if _overlay != null:
		return
	_play_ui_sfx()
	var dialog := CONFIRM_SCENE.instantiate()
	_show_overlay(dialog)
	var texts: Array = PURCHASE_MESSAGES[id]
	var message: String = tr(texts[1]) if amount == 1 else tr(texts[2]) % amount
	dialog.setup_with_message(texts[0], message, InventoryManager.utility_price(id) * amount, MetaProgression.echoes)
	dialog.cancelled.connect(func():
		_play_ui_sfx()
		_close_overlay()
	)
	dialog.confirmed.connect(func():
		_play_ui_sfx()
		if InventoryManager.purchase_utility(id, amount):
			card.pulse_owned()
		_close_overlay()
	)


func _refresh_skin_cards() -> void:
	for card in _skin_cards:
		card.refresh()


func _open_skin_purchase(skin_id: String) -> void:
	if _overlay != null or InventoryManager.owns_skin(skin_id):
		return
	_play_ui_sfx()
	var skin: Dictionary = SkinData.get_skin(skin_id)
	var dialog := CONFIRM_SCENE.instantiate()
	_show_overlay(dialog)
	dialog.setup_with_message(skin["name"], "Unlock this skin for Echo?", skin["price"], MetaProgression.echoes)
	dialog.cancelled.connect(func():
		_play_ui_sfx()
		_close_overlay()
	)
	dialog.confirmed.connect(func():
		_play_ui_sfx()
		InventoryManager.purchase_skin(skin_id, skin["price"])
		_close_overlay()
	)
