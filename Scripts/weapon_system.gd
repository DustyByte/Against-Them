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
var weaponIndex: int = -1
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
	if not _swapping:   # mid-swap the animation follows the aim itself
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


## Charged Magazine: rounds put back into the selected weapon. Its card in
## the hanger crackles with electricity, and the count by Echo pops.
func add_ammo(amount: int) -> void:
	var added: int = weapon.add_ammo(amount)
	if added <= 0:
		return
	weapon.selfRefHangerCard.play_charge(added)
	update_weapon_state_indicator()
	ammoIndicatingLabel.pivot_offset = ammoIndicatingLabel.size * 0.5
	var tween := create_tween()
	tween.tween_property(ammoIndicatingLabel, "scale", Vector2(1.35, 1.35), 0.07)
	tween.tween_property(ammoIndicatingLabel, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_SINE)


func shoot() -> void:
	if _swapping or weapon.cdRemainig:
		return
	if weapon.isReloading:
		if weapon.ammoRemaining <= 0:
			return   # empty: has to finish reloading
		weapon.cancel_reload()   # bullets left (auto reload): firing cancels it
	
	if not walkOnShootTimerTime:
		change_player_speed_to(player.WALK_SPEED)
	walkOnShootTimerTime += onShootIncreaseTimerAmount
	
	var remainingAmmo: int = weapon.shoot_bullet()
	AchievementManager.register_weapon_fired(weapon.name)
	if remainingAmmo <= 0:
		weapon.reload()
		magEmptied.emit()
	
	update_weapon_state_indicator()
	global.FEATURE_AND_SUMMON_MANAGEMENT_SYSTEM.handle_shoot()


## A bolt being worked (lift, pull, push, lock), when the weapon in hand changes.
const SWAP_SOUND: AudioStream = preload("res://Assets/SFX/WeaponSwap.wav")
const SWAP_VOLUME_DB: float = -3.0
## Swap animation: the weapon in hand swings up to Echo's shoulder from
## wherever it aims, is traded for the next one up there, and the new one
## swings back down to the aim. No shooting until it is back.
const SWAP_LOWER_TIME: float = 0.09
const SWAP_RAISE_TIME: float = 0.12
var _swapping := false
var _swapTween: Tween
var _swapTo: Weapon = null


func select_weapon_by_index(wi: int) -> void:
	select_weapon(carryingWeapons[wi])


## Changes the weapon in hand, with the swap animation and sound (instant for
## the first weapon of a run).
func select_weapon(givenWeapon: Weapon) -> void:
	if weapon == null:
		_select_now(givenWeapon)
		return
	if _swapping:
		_finish_swap()   # a second swap mid-animation: settle the first at once
	if givenWeapon == weapon:
		return
	_swapping = true
	_swapTo = givenWeapon
	global.WORLD.audio_play(SWAP_SOUND, &"game_world", randf_range(0.95, 1.05), SWAP_VOLUME_DB)
	var old: Weapon = weapon
	_swapTween = create_tween()
	_swapTween.tween_method(_set_swap_pose.bind(old), 0.0, 1.0, SWAP_LOWER_TIME) 			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	_swapTween.tween_callback(_select_now.bind(givenWeapon))
	_swapTween.tween_method(_set_swap_pose.bind(givenWeapon), 1.0, 0.0, SWAP_RAISE_TIME) 			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_swapTween.tween_callback(_end_swap)


## Puts `w` `amount` of the way (0 = aiming, 1 = at the shoulder) between the
## current aim and pointing straight up, always swinging over the top: the
## muzzle rises through the front rather than through Echo.
func _set_swap_pose(amount: float, w: Weapon) -> void:
	w.update_direction(aimingTowards)   # side and flip for the current aim
	var aim: float = Vector2.RIGHT.angle_to(aimingTowards)
	var up: float
	if aimingTowards.x > 0:
		up = aim - fposmod(aim + PI * 0.5, TAU)   # turning counter-clockwise
	else:
		up = aim + fposmod(-PI * 0.5 - aim, TAU)  # turning clockwise
	w.rotation = lerpf(aim, up, amount)


func _end_swap() -> void:
	_swapping = false
	_swapTo = null
	weapon.update_direction(aimingTowards)


func _finish_swap() -> void:
	if _swapTween:
		_swapTween.kill()
	if _swapTo != null and _swapTo != weapon:
		_select_now(_swapTo)
	_end_swap()


func _select_now(next: Weapon) -> void:
	weapon = next
	weaponIndex = carryingWeapons.find(next)
	weapon.get_selected()
	weapon.visible = true
	weapon.update_direction(aimingTowards)
	for w in carryingWeapons:
		if w != next:
			w.get_deselected()
			w.visible = false
	update_weapon_state_indicator()


func _input(_event: InputEvent) -> void:
	if Input.is_action_just_pressed("X"):
		shoot()
	if Input.is_action_just_pressed("C"):
		weaponIndex += 1
		if weaponIndex == carryingWeapons.size():
			weaponIndex = 0
		
		select_weapon_by_index(weaponIndex)
		
		update_weapon_state_indicator()


func _ready() -> void:
	# The two weapons picked on the Descend screen, in hanger order.
	for weaponId in InventoryManager.equipped_weapons:
		var data: Dictionary = WEAPON_DATA.get_weapon(weaponId)
		if data.is_empty():
			continue
		var w: Weapon = load(data["scene"]).instantiate()
		add_child(w)
		carryingWeapons.append(w)
	if carryingWeapons.is_empty():   # never without a weapon
		var fallback: Weapon = load("res://Scenes/Weapons/rupture.tscn").instantiate()
		add_child(fallback)
		carryingWeapons.append(fallback)
	
	weaponIndex = 0
	select_weapon_by_index(weaponIndex)
	
	global.PLAYERS_WEAPON_SYSTEM = self
	global.ON_RUN_HUD.fireButton.button_down.connect(shoot)
	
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
