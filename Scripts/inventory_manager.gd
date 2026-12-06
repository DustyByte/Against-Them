extends Node
## What the player owns from the Shop: Anchor Shards (plus the daily limit on
## earning them through rewarded ads), Nova Charges (bought with Echoes, dropped
## from the run HUD) and purchased skins. Saved to user://.

signal anchor_shards_changed(total: int)
signal nova_charges_changed(total: int)
signal daily_ads_changed(used: int, limit: int)
signal skins_changed
signal equipped_skin_changed(skin_id: String)
signal skin_ads_changed(skin_id: String, watched: int)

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
var _ads_watched_today: int = 0
var _ads_date: String = ""   # local date ("YYYY-MM-DD") the counter belongs to
var _owned_skins: Array[String] = []
var _skin_ads: Dictionary = {}   # skin id -> rewarded ads watched toward unlocking it
var equipped_skin: String = "default"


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
	if amount <= 0 or not MetaProgression.spend_echoes(NOVA_CHARGE_PRICE * amount):
		return false
	nova_charges += amount
	_save()
	nova_charges_changed.emit(nova_charges)
	return true


## Uses one Nova Charge (dropped in a run). False if the player has none.
func use_nova_charge() -> bool:
	if nova_charges <= 0:
		return false
	nova_charges -= 1
	_save()
	nova_charges_changed.emit(nova_charges)
	return true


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


# --- Items --------------------------------------------------------------------

## How many of an item (see item_data.gd) the player has.
func get_item_amount(item_id: String) -> int:
	match item_id:
		"anchor_shard":
			return anchor_shards
		"nova_charge":
			return nova_charges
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
	_ads_watched_today = 0
	_ads_date = ""
	_owned_skins.clear()
	_skin_ads.clear()
	equipped_skin = "default"
	_load()
	anchor_shards_changed.emit(anchor_shards)
	nova_charges_changed.emit(nova_charges)
	skins_changed.emit()
	equipped_skin_changed.emit(equipped_skin)


## Empties the inventory (used when the account is deleted). The daily ad
## counter is kept, so deleting an account doesn't reset the ad limit.
func reset_progress() -> void:
	anchor_shards = 0
	nova_charges = 0
	_owned_skins.clear()
	_skin_ads.clear()
	equipped_skin = "default"
	_save()
	anchor_shards_changed.emit(anchor_shards)
	nova_charges_changed.emit(nova_charges)
	skins_changed.emit()
	equipped_skin_changed.emit(equipped_skin)


# --- Saving -------------------------------------------------------------------

func _load() -> void:
	var save_file := ConfigFile.new()
	var error: Error = save_file.load(SAVE_PATH)
	if error == OK:
		anchor_shards = maxi(int(save_file.get_value(SAVE_SECTION, "anchor_shards", 0)), 0)
		nova_charges = maxi(int(save_file.get_value(SAVE_SECTION, "nova_charges", 0)), 0)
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
	elif error != ERR_FILE_NOT_FOUND:
		push_warning("Could not load inventory save: %s" % error_string(error))
	_roll_day_if_needed()


func _save() -> void:
	var save_file := ConfigFile.new()
	save_file.set_value(SAVE_SECTION, "version", SAVE_VERSION)
	save_file.set_value(SAVE_SECTION, "anchor_shards", anchor_shards)
	save_file.set_value(SAVE_SECTION, "nova_charges", nova_charges)
	save_file.set_value(SAVE_SECTION, "ads_watched_today", _ads_watched_today)
	save_file.set_value(SAVE_SECTION, "ads_date", _ads_date)
	save_file.set_value(SAVE_SECTION, "owned_skins", _owned_skins)
	save_file.set_value(SAVE_SECTION, "equipped_skin", equipped_skin)
	save_file.set_value(SAVE_SECTION, "skin_ads", _skin_ads)
	var error: Error = save_file.save(SAVE_PATH)
	if error != OK:
		push_error("Could not save inventory: %s" % error_string(error))
