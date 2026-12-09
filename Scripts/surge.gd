extends Weapon

## Surge: fires a shockwave (surge_wave.gd) that hurts, pushes back and stuns
## everything in a cone in front of it.

var surgeWaveBluePrintPath: String = "res://Scenes/Weapons/surge_wave.tscn"
@onready var muzzleFlash: Sprite2D = $"../MuzzleFlash"
@onready var WeaponShootAS: AudioStreamPlayer = $AudioStreamPlayer
var muzzleFlashColor: Color = Color(0.7, 0.92, 1.0, 1.0)


func shoot_bullet(gunHoldersKnockBackIntensityBuff: float = 0,  gunHoldersDamageBuff: float = 0, towards: Vector2 = currentlyPointingTowards) -> int:
	global.activeCamera.shake(14.0)
	muzzleFlash.flash(muzzleFlashColor, barrel.global_position)
	gunHolder.get_knocked_back(-currentlyPointingTowards, stats.knockBackIntensity * 0.3)
	
	if global.SFX_TYPES_PERM["game_world"]:
		WeaponShootAS.pitch_scale = randf_range(1.15, 1.35)
		WeaponShootAS.play()
	
	return shoot_bullet_only(gunHoldersKnockBackIntensityBuff, gunHoldersDamageBuff, towards)


func _ready() -> void:
	setup(global.WEAPON_STATS.SURGE.duplicate_deep(), surgeWaveBluePrintPath)
