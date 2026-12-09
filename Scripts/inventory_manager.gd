extends Node
## What the player owns from the Shop: Anchor Shards (plus the daily limit on
## earning them through rewarded ads), utilities bought with Echoes and used
## from the run HUD (Nova Charges, Magnetars), purchased skins and weapons,
## and the two weapons carried into a run. Saved to user://.

signal anchor_shards_changed(total: int)
signal nova_charges_changed(total: int)
## Any utility's count changed (nova_charge, magnetar).
signal utility_changed(item_id: String, total: int)
signal daily_ads_changed(used: int, limit: int)
signal skins_changed
signal equipped_skin_changed(skin_id: String)
signal skin_ads_changed(skin_id: String, watched: int)
signal weapons_changed
signal equipped_weapons_changed

const WeaponData = preload("res://Scripts/weapon_data.gd")

const SAVE_PATH: String = "user://inventory.cfg"
const SAVE_SECTION: String = "inventory"
const SAVE_VERSION: int = 1

## Rewarded ads that can be watched for Anchor Shards per day. The count
## resets at the phone's local midnight.
const DAILY_AD_LIMIT: int = 10

var anchor_shards: int = 0
var nova_charges: int = 0
## Echoes for one Nova Charge in the Shop.
const NOVA_CHARGE_PRICE: int = 50
var magnetars: int = 0
## Echoes for one Magnetar.
const MAGNETAR_PRICE: int = 40
var _ads_watched_today: int = 0
var _ads_date: String = ""   # local date ("YYYY-MM-DD") the counter belongs to
var _owned_skins: Array[String] = []
var _skin_ads: Dictionary = {}   # skin id -> rewarded ads watched toward unlocking it
var equipped_skin: String = "default"
var _owned_weapons: Array[String] = []   # bought ones; starters are always owned
## The two weapons carried into a run, in hanger order.
var equipped_weapons: Array[String] = WeaponData.DEFAULT_LOADOUT.duplicate()


func _ready() -> void:
	_load()


# --- Anchor Shards ------------------------------------------------------------

func add_anchor_shards(amount: int) -> void:
	if amount <= 0:
		return
	anchor_shards += amount
	_save()
	anchor_shards_changed.emit(anchor_shards)


## Uses one shard. Returns false if the player has none.
func use_anchor_shard() -> bool:
	if anchor_shards <= 0:
		return false
	anchor_shards -= 1
	_save()
	anchor_shards_changed.emit(anchor_shards)
	return true


# --- Nova Charges ---------------------------------------------------------------

## Buys `amount` Nova Charges with Echoes. False if there aren't enough Echoes.
func purchase_nova_charges(amount: int) -> bool:
	return purchase_utility("nova_charge", amount)


## Uses one Nova Charge (dropped in a run). False if the player has none.
func use_nova_charge() -> bool:
	return use_utility("nova_charge")


# --- Utilities (bought with Echoes, used in a run) ----------------------------

## Echoes for one of a utility.
func utility_price(item_id: String) -> int:
	match item_id:
		"nova_charge":
			return NOVA_CHARGE_PRICE
		"magnetar":
			return MAGNETAR_PRICE
	return 0


## Buys `amount` of a utility with Echoes. False if there aren't enough.
func purchase_utility(item_id: String, amount: int) -> bool:
	var price: int = utility_price(item_id)
	if amount <= 0 or price <= 0 or not MetaProgression.spend_echoes(price * amount):
		return false
	_set_utility(item_id, get_item_amount(item_id) + amount)
	return true


## Uses one of a utility. False if the player has none.
func use_utility(item_id: String) -> bool:
	var have: int = get_item_amount(item_id)
	if have <= 0 or utility_price(item_id) <= 0:
		return false
	_set_utility(item_id, have - 1)
	return true


func _set_utility(item_id: String, total: int) -> void:
	match item_id:
		"nova_charge":
			nova_charges = total
		"magnetar":
			magnetars = total
	_save()
	_emit_utility(item_id)


func _emit_utility(item_id: String) -> void:
	var total: int = get_item_amount(item_id)
	if item_id == "nova_charge":
		nova_charges_changed.emit(total)
	utility_changed.emit(item_id, total)


# --- Skins --------------------------------------------------------------------

func owns_skin(skin_id: String) -> bool:
	return skin_id == "default" or skin_id in _owned_skins


## Owned skins in purchase order, not counting the default.
func owned_skins() -> Array[String]:
	return _owned_skins.duplicate()


func equip_skin(skin_id: String) -> void:
	if not owns_skin(skin_id) or skin_id == equipped_skin:
		return
	equipped_skin = skin_id
	_save()
	equipped_skin_changed.emit(skin_id)


# --- Weapons ------------------------------------------------------------------

func owns_weapon(weapon_id: String) -> bool:
	return WeaponData.is_starter(weapon_id) or weapon_id in _owned_weapons


## Spends Echoes and unlocks the weapon. False if already owned, unknown or
## the player can't afford it.
func purchase_weapon(weapon_id: String) -> bool:
	var weapon: Dictionary = WeaponData.get_weapon(weapon_id)
	if weapon.is_empty() or owns_weapon(weapon_id):
		return false
	if not MetaProgression.spend_echoes(int(weapon["price"])):
		return false
	_owned_weapons.append(weapon_id)
	_save()
	weapons_changed.emit()
	return true


## Sets the two weapons carried into a run. Ignored unless both are owned and
## different.
func equip_weapons(loadout: Array[String]) -> void:
	if loadout.size() != WeaponData.LOADOUT_SIZE or loadout[0] == loadout[1]:
		return
	for weapon_id in loadout:
		if not owns_weapon(weapon_id):
			return
	if loadout == equipped_weapons:
		return
	equipped_weapons = loadout.duplicate()
	_save()
	equipped_weapons_changed.emit()


## Falls back to the starters if the saved loadout isn't valid any more.
func _validate_loadout() -> void:
	var ok: bool = equipped_weapons.size() == WeaponData.LOADOUT_SIZE 			and equipped_weapons[0] != equipped_weapons[1]
	for weapon_id in equipped_weapons:
		ok = ok and owns_weapon(weapon_id)
	if not ok:
		equipped_weapons = WeaponData.DEFAULT_LOADOUT.duplicate()


# --- Items --------------------------------------------------------------------

## How many of an item (see item_data.gd) the player has.
func get_item_amount(item_id: String) -> int:
	match item_id:
		"anchor_shard":
			return anchor_shards
		"nova_charge":
			return nova_charges
		"magnetar":
			return magnetars
	return 0


## Rewarded ads watched so far toward unlocking a skin.
func skin_ads_watched(skin_id: String) -> int:
	return int(_skin_ads.get(skin_id, 0))


## Call when a rewarded ad watched for a skin pays out. Counts it, and unlocks
## the skin once `ads_needed` have been watched. Returns true if it unlocked.
func register_skin_ad(skin_id: String, ads_needed: int) -> bool:
	if owns_skin(skin_id):
		return false
	var watched: int = skin_ads_watched(skin_id) + 1
	_skin_ads[skin_id] = watched
	var unlocked: bool = watched >= ads_needed
	if unlocked:
		_owned_skins.append(skin_id)
	_save()
	skin_ads_changed.emit(skin_id, watched)
	if unlocked:
		skins_changed.emit()
	return unlocked


## Spends Echoes and unlocks the skin. Returns false if already owned or the
## player can't afford it.
func purchase_skin(skin_id: String, price: int) -> bool:
	if owns_skin(skin_id) or not MetaProgression.spend_echoes(price):
		return false
	_owned_skins.append(skin_id)
	_save()
	skins_changed.emit()
	return true


# --- Daily ad limit -----------------------------------------------------------

func ads_watched_today() -> int:
	_roll_day_if_needed()
	return _ads_watched_today


func ads_left_today() -> int:
	return maxi(DAILY_AD_LIMIT - ads_watched_today(), 0)


func can_watch_ad_today() -> bool:
	return ads_left_today() > 0


## Call when a rewarded ad for a shard pays out: counts it toward today's
## limit and grants the shard.
func register_ad_reward() -> void:
	_roll_day_if_needed()
	_ads_watched_today += 1
	_save()
	daily_ads_changed.emit(_ads_watched_today, DAILY_AD_LIMIT)
	add_anchor_shards(1)


func _roll_day_if_needed() -> void:
	var today: String = Time.get_date_string_from_system()
	if _ads_date != today:
		_ads_date = today
		_ads_watched_today = 0
		_save()
		daily_ads_changed.emit(0, DAILY_AD_LIMIT)


## Re-reads the save file (after a cloud save replaced it).
func reload_from_disk() -> void:
	anchor_shards = 0
	nova_charges = 0
	magnetars = 0
	_ads_watched_today = 0
	_ads_date = ""
	_owned_skins.clear()
	_skin_ads.clear()
	equipped_skin = "default"
	_owned_weapons.clear()
	equipped_weapons = WeaponData.DEFAULT_LOADOUT.duplicate()
	_load()
	anchor_shards_changed.emit(anchor_shards)
	_emit_utility("nova_charge")
	_emit_utility("magnetar")
	skins_changed.emit()
	equipped_skin_changed.emit(equipped_skin)
	weapons_changed.emit()
	equipped_weapons_changed.emit()


## Empties the inventory (used when the account is deleted). The daily ad
## counter is kept, so deleting an account doesn't reset the ad limit.
func reset_progress() -> void:
	anchor_shards = 0
	nova_charges = 0
	magnetars = 0
	_owned_skins.clear()
	_skin_ads.clear()
	equipped_skin = "default"
	_owned_weapons.clear()
	equipped_weapons = WeaponData.DEFAULT_LOADOUT.duplicate()
	_save()
	anchor_shards_changed.emit(anchor_shards)
	_emit_utility("nova_charge")
	_emit_utility("magnetar")
	skins_changed.emit()
	equipped_skin_changed.emit(equipped_skin)
	weapons_changed.emit()
	equipped_weapons_changed.emit()


# --- Saving -------------------------------------------------------------------

func _load() -> void:
	var save_file := ConfigFile.new()
	var error: Error = save_file.load(SAVE_PATH)
	if error == OK:
		anchor_shards = maxi(int(save_file.get_value(SAVE_SECTION, "anchor_shards", 0)), 0)
		nova_charges = maxi(int(save_file.get_value(SAVE_SECTION, "nova_charges", 0)), 0)
		magnetars = maxi(int(save_file.get_value(SAVE_SECTION, "magnetars", 0)), 0)
		_ads_watched_today = maxi(int(save_file.get_value(SAVE_SECTION, "ads_watched_today", 0)), 0)
		_ads_date = str(save_file.get_value(SAVE_SECTION, "ads_date", ""))
		for skin_id in save_file.get_value(SAVE_SECTION, "owned_skins", []):
			_owned_skins.append(str(skin_id))
		var skin_ads = save_file.get_value(SAVE_SECTION, "skin_ads", {})
		if skin_ads is Dictionary:
			for skin_id in skin_ads:
				_skin_ads[str(skin_id)] = maxi(int(skin_ads[skin_id]), 0)
		equipped_skin = str(save_file.get_value(SAVE_SECTION, "equipped_skin", "default"))
		if not owns_skin(equipped_skin):
			equipped_skin = "default"
		for weapon_id in save_file.get_value(SAVE_SECTION, "owned_weapons", []):
			if not WeaponData.get_weapon(str(weapon_id)).is_empty():
				_owned_weapons.append(str(weapon_id))
		var loadout = save_file.get_value(SAVE_SECTION, "equipped_weapons", [])
		if loadout is Array and loadout.size() == WeaponData.LOADOUT_SIZE:
			equipped_weapons.clear()
			for weapon_id in loadout:
				equipped_weapons.append(str(weapon_id))
		_validate_loadout()
	elif error != ERR_FILE_NOT_FOUND:
		push_warning("Could not load inventory save: %s" % error_string(error))
	_roll_day_if_needed()


func _save() -> void:
	var save_file := ConfigFile.new()
	save_file.set_value(SAVE_SECTION, "version", SAVE_VERSION)
	save_file.set_value(SAVE_SECTION, "anchor_shards", anchor_shards)
	save_file.set_value(SAVE_SECTION, "nova_charges", nova_charges)
	save_file.set_value(SAVE_SECTION, "magnetars", magnetars)
	save_file.set_value(SAVE_SECTION, "ads_watched_today", _ads_watched_today)
	save_file.set_value(SAVE_SECTION, "ads_date", _ads_date)
	save_file.set_value(SAVE_SECTION, "owned_skins", _owned_skins)
	save_file.set_value(SAVE_SECTION, "equipped_skin", equipped_skin)
	save_file.set_value(SAVE_SECTION, "skin_ads", _skin_ads)
	save_file.set_value(SAVE_SECTION, "owned_weapons", _owned_weapons)
	save_file.set_value(SAVE_SECTION, "equipped_weapons", equipped_weapons)
	var error: Error = save_file.save(SAVE_PATH)
	if error != OK:
		push_error("Could not save inventory: %s" % error_string(error))
