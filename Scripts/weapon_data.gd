extends RefCounted
## Every weapon Echo can carry. Starters are always owned; the rest are sold in
## the Shop's Weapons tab for "price" Echoes. Two are carried into a run,
## picked on the Descend screen (InventoryManager.equipped_weapons).

const WEAPONS: Array[Dictionary] = [
	{
		"id": "rupture",
		"name": "Rupture",
		"description": "Fires fast, hard-hitting rounds.",
		"scene": "res://Scenes/Weapons/rupture.tscn",
		"image": "res://Assets/Weapons/Rupture/HomeUse.png",
		"icon": "res://Assets/Weapons/Rupture/RuptureHangerUse.png",
		"price": 0,
		"starter": true,
	},
	{
		"id": "torcher",
		"name": "Torcher",
		"description": "Sprays fire that burns and pushes enemies back.",
		"scene": "res://Scenes/Weapons/torcher.tscn",
		"image": "res://Assets/Weapons/Torcher/HomeUse.png",
		"icon": "res://Assets/Weapons/Torcher/OnHangerUse.png",
		"price": 0,
		"starter": true,
	},
	{
		"id": "surge",
		"name": "Surge",
		"description": "Shoots a shockwave that stuns, damages and pushes enemies back.",
		"scene": "res://Scenes/Weapons/surge.tscn",
		"image": "res://Assets/Weapons/Surge/HomeUse.png",
		"icon": "res://Assets/Weapons/Surge/OnHangerUse.png",
		"price": 1000,
		"starter": false,
	},
]

## Carried when nothing valid is saved.
const DEFAULT_LOADOUT: Array[String] = ["rupture", "torcher"]
const LOADOUT_SIZE: int = 2


## A weapon by id. Empty if unknown.
static func get_weapon(weapon_id: String) -> Dictionary:
	for weapon: Dictionary in WEAPONS:
		if weapon["id"] == weapon_id:
			return weapon
	return {}


static func is_starter(weapon_id: String) -> bool:
	return get_weapon(weapon_id).get("starter", false)
