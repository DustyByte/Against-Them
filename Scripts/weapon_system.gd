extends Node2D


signal magEmptied

const WEAPON_DATA = preload("res://Scripts/weapon_data.gd")

@onready var player: CharacterBody2D = $"../.."
@onready var playerSpriteAnimationPlayer: AnimationPlayer = $"../SpriteandPlayerAnimations/AnimationPlayer"
@onready var weaponUpdateTimer: Timer = $Timer
@onready var ammoIndicatingLabel: Label = $AmmoIndicator
@onready var reloadProgressBar: ProgressBarCustom = $ReloadProgressBar
@onready var ammoIcon: Panel = $AmmoIcon
var carryingWeapons: Array[Weapon] = []
var weapon: Weapon = null
var updateInterval: float = 0.1
var walkOnShootTimerTime: float = 0.0
var onShootIncreaseTimerAmount: float = 0.2
var aimingTowards: Vector2 = Vector2.RIGHT
## True while the player aims by hand with the fire stick (on_run_hud.gd);
## auto aim at the nearest enemy waits until it is released.
var manualAim: bool = false


func handle_update_timer_timeout() -> void:
	if not manualAim:
		var nearestAttackable: Node2D = global.PLAYER.get_nearest_attackable_or_null()
		if nearestAttackable:
			_aim(global_position.direction_to(nearestAttackable.global_position))
	weaponUpdateTimer.start(updateInterval)


## Fire stick held: point the weapon (and Echo) the way the knob is pushed.
func set_manual_aim(direction: Vector2) -> void:
	manualAim = true
	_aim(direction)


## Fire stick released: back to auto aim, right away.
func clear_manual_aim() -> void:
	manualAim = false
	handle_update_timer_timeout()


func _aim(direction: Vector2) -> void:
	aimingTowards = direction
	player.selectedWeaponAimingTowards = direction
	weapon.update_direction(direction)


func change_player_speed_to(speed: float) -> void:
	player.speed = speed
	
	if speed == player.WALK_SPEED:
		playerSpriteAnimationPlayer.speed_scale = 0.70
		player.isWalking = true
		return
	
	playerSpriteAnimationPlayer.speed_scale = 1.25
	player.isWalking = false


func update_weapon_state_indicator() -> void:
	if weapon.ammoRemaining and not weapon.isReloading:   # auto reload shows its bar too
		ammoIndicatingLabel.visible = true
		ammoIcon.visible = true
		reloadProgressBar.visible = false
		ammoIndicatingLabel.text = str(weapon.ammoRemaining)
	else:
		ammoIndicatingLabel.visible = false
		ammoIcon.visible = false
		reloadProgressBar.visible = true


## Charged Magazine: rounds put back into the weapon; the count by Echo pops.
func add_ammo(amount: int) -> void:
	var added: int = weapon.add_ammo(amount)
	if added <= 0:
		return
	update_weapon_state_indicator()
	ammoIndicatingLabel.pivot_offset = ammoIndicatingLabel.size * 0.5
	var tween := create_tween()
	tween.tween_property(ammoIndicatingLabel, "scale", Vector2(1.35, 1.35), 0.07)
	tween.tween_property(ammoIndicatingLabel, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_SINE)


func shoot() -> void:
	if weapon.cdRemainig:
		return
	if weapon.isReloading:
		if weapon.ammoRemaining <= 0:
			return   # empty: has to finish reloading
		weapon.cancel_reload()   # bullets left (auto reload): firing cancels it
	
	if not walkOnShootTimerTime:
		change_player_speed_to(player.WALK_SPEED)
	walkOnShootTimerTime += onShootIncreaseTimerAmount
	
	var remainingAmmo: int = weapon.shoot_bullet()
	if remainingAmmo <= 0:
		weapon.reload()
		magEmptied.emit()
	
	update_weapon_state_indicator()
	global.FEATURE_AND_SUMMON_MANAGEMENT_SYSTEM.handle_shoot()


func _input(_event: InputEvent) -> void:
	if Input.is_action_just_pressed("X"):
		shoot()


func _ready() -> void:
	# The one weapon equipped in the Inventory. (Upgrades still go through
	# carryingWeapons, which holds just it.)
	var data: Dictionary = WEAPON_DATA.get_weapon(InventoryManager.equipped_weapon)
	if data.is_empty():
		data = WEAPON_DATA.get_weapon(WEAPON_DATA.DEFAULT_WEAPON)
	weapon = load(data["scene"]).instantiate()
	add_child(weapon)
	carryingWeapons.append(weapon)
	weapon.update_direction(aimingTowards)
	
	global.PLAYERS_WEAPON_SYSTEM = self
	global.ON_RUN_HUD.fireButton.button_down.connect(shoot)
	global.ON_RUN_HUD.set_fire_accent(weapon.accent())
	
	weaponUpdateTimer.one_shot = true
	weaponUpdateTimer.start(updateInterval)
	weaponUpdateTimer.timeout.connect(handle_update_timer_timeout)
	
	update_weapon_state_indicator()


func _process(delta: float) -> void:
	if walkOnShootTimerTime > 0:
		walkOnShootTimerTime -= delta
		if walkOnShootTimerTime <= 0:
			change_player_speed_to(player.RUN_SPEED)
			walkOnShootTimerTime = 0.0
