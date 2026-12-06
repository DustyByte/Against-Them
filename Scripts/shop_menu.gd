extends "res://Scripts/tabbed_screen.gd"
## Shop screen: skins (bought with Echoes or unlocked by watching ads), and
## utilities (Anchor Shards from ads, Nova Charges for Echoes).

const ANCHOR_SHARD_CARD: PackedScene = preload("res://Scenes/HUD/anchor_shard_card.tscn")
const NOVA_CHARGE_CARD: PackedScene = preload("res://Scenes/HUD/nova_charge_card.tscn")
const SKIN_CARD: PackedScene = preload("res://Scenes/HUD/skin_card.tscn")
const CONFIRM_SCENE: PackedScene = preload("res://Scenes/HUD/upgrade_confirm.tscn")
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
	var nova := NOVA_CHARGE_CARD.instantiate()
	grid.add_child(nova)
	nova.purchase_requested.connect(_open_nova_purchase.bind(nova))
	_fill_last_row(grid)


func _open_nova_purchase(amount: int, card: Control) -> void:
	if _overlay != null:
		return
	_play_ui_sfx()
	var dialog := CONFIRM_SCENE.instantiate()
	_show_overlay(dialog)
	var message: String = tr("Buy a Nova Charge?") if amount == 1 else tr("Buy %d Nova Charges?") % amount
	dialog.setup_with_message("Nova Charge", message, InventoryManager.NOVA_CHARGE_PRICE * amount, MetaProgression.echoes)
	dialog.cancelled.connect(func():
		_play_ui_sfx()
		_close_overlay()
	)
	dialog.confirmed.connect(func():
		_play_ui_sfx()
		if InventoryManager.purchase_nova_charges(amount):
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
