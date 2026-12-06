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
		"description": "Drag it onto the field during a run: a blast that hits everything in a wide area for huge damage.",
		"icon": "res://Assets/HUD Elements/nova_charge_icon.svg",
	},
]
