extends RefCounted
## Consumable items shown in the Inventory. Amounts come from InventoryManager.

const ITEMS: Array[Dictionary] = [
	{
		"id": "anchor_shard",
		"name": "Anchor Shard",
		"description": "Revives Echo once after falling in a run.",
		"icon": "res://Assets/HUD Elements/anchor_shard_icon.svg",
	},
	{
		"id": "nova_charge",
		"name": "Nova Charge",
		"description": "Wipes out everything inside a wide area.",
		"icon": "res://Assets/Weapons/Nova Charge/HighRes.png",
	},
	{
		"id": "magnetar",
		"name": "Magnetar",
		"description": "Use it during a run: every EXP drop on the field flies to Echo.",
		"icon": "res://Assets/HUD Elements/magnetar_icon.svg",
	},
]


static func get_item(item_id: String) -> Dictionary:
	for item: Dictionary in ITEMS:
		if item["id"] == item_id:
			return item
	return {}
