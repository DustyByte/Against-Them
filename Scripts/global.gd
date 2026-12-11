extends Node

const GAME_VERSION: String = "2.3.1"

enum DAMAGE_TYPES {
	PHYSICAL,
	ELECTRO,
	FROST,
	INFERNO,
	EXOTIC,
	PLAYER_HIT,
	PLAYER_HEAL,
	# Elemental reactions (on_run_features.gd): the world's own physics.
	MELT,           # fire reaching a frozen enemy
	OVERLOAD,       # lightning striking a burning enemy
	SUPERCONDUCT,   # lightning striking a frozen enemy
	WILD_FIRE,      # a storm that caught fire from a burning enemy
}
## Damage number colours, by DAMAGE_TYPES. Bright, and kept off the blues and
## teals of the ground and enemies (damage_numbers.gd adds a dark outline too).
const DAMAGE_TYPE_COLORS: Array[Color] = [
	Color(1.0, 0.36, 0.32),    # PHYSICAL: bright red (was crimson, too dark on the ground)
	Color(1.0, 0.9, 0.35),     # ELECTRO: lightning yellow (was aquamarine, lost on teal enemies)
	Color(0.8, 0.95, 1.0),     # FROST: icy white-blue
	Color(1.0, 0.6, 0.2),      # INFERNO: orange
	Color(0.95, 0.5, 1.0),     # EXOTIC: bright violet
	Color(1.0, 0.2, 0.25),     # PLAYER_HIT
	Color(0.45, 1.0, 0.45),    # PLAYER_HEAL
	Color(1.0, 0.84, 0.72),    # MELT: steam-white peach
	Color(1.0, 0.32, 0.72),    # OVERLOAD: hot magenta
	Color(0.62, 0.62, 1.0),    # SUPERCONDUCT: ultraviolet
	Color(1.0, 0.45, 0.08),    # WILD_FIRE: deep flame orange
]
const EXP_DROP_TYPES: Dictionary = {
	TYPE_1 = {
		expAmount = 1,
		color = Color.DARK_SEA_GREEN
	},
	TYPE_2 = {
		expAmount = 10,
		color = Color(0.5, 0.62, 1.0)   # bright periwinkle; DARK_SLATE_BLUE vanished on the dark ground
	},
	TYPE_3 = {
		expAmount = 100,
		color = Color.CRIMSON
	}
}

const ENEMY_BOSS_BASE_STATS: Dictionary = {
	Type_1 = {
		hp = 2000.0,
		damage = 30.0
	},
	Type_4 = {
		hp = 3000.0,
		damage = 45.0
	},
	Type_7 = {
		hp = 2500.0,
		damage = 35.0
	},
	Type_5 = {
		hp = 2200.0,
		damage = 30.0
	},
	Type_3 = {
		hp = 2500.0,
		damage = 40.0
	}
}

const ENEMY_BASE_STATS: Dictionary = {
	Type_1 = {
		hp = 40.0,
		damage = 10.0
	},
	Type_4 = {
		hp = 60.0,
		damage = 15.0
	},
	Type_6 = {
		hp = 30.0,
		damage = 15.0
	},
	Type_7 = {   # prototype spitter; its blobs hit for `damage` too
		hp = 35.0,
		damage = 12.0
	},
	Type_5 = {   # bat flyer; its homing goo hits for `damage`
		hp = 30.0,
		damage = 12.0
	},
	Type_3 = {   # worm: melee only, between enemy 1 and 4 in HP
		hp = 50.0,
		damage = 15.0
	}
}
const ENEMY_BPS: Dictionary = {
	Type_1 = preload("res://Scenes/Enemies/enemy_1.tscn"),
	Type_4 = preload("res://Scenes/Enemies/enemy_4.tscn"),
	Type_6 = preload("res://Scenes/Enemies/enemy_6.tscn")
}
const ACTION_TO_PERFORM_TO_AUGMENT: Dictionary = {
	
}
const SHAKE_AMOUNTS: Dictionary = {
	LIGHTNING_STRIKE = 7
}
const FREQUENT_EFFECTS_BLUEPRINTS: Dictionary = {
	LIGHTNING_BLUEPRINT = preload("res://Scenes/Effects/lightning.tscn"),
	FREEZE = preload("res://Scenes/Effects/freeze.tscn"),
}
var WEAPON_STATS: Dictionary = {
	RUPTURE = {
		damage = 20.0,
		knockBackIntensity = 50.0,
		cd = 0.25,
		reloadTime = 3.0,
		maxAmmo = 7,
		damageType = DAMAGE_TYPES.PHYSICAL
	},
	TORCHER = {
		damage = 6.0,
		knockBackIntensity = 120.0,
		cd = 0.4,
		reloadTime = 2.0,
		maxAmmo = 11,
		damageType = DAMAGE_TYPES.INFERNO
	},
	SURGE = {   # prototype: a stunning shockwave cone (surge_wave.gd)
		damage = 12.0,
		knockBackIntensity = 200.0,   # Torcher's is 120
		cd = 1.0,
		reloadTime = 2.5,
		maxAmmo = 5,
		damageType = DAMAGE_TYPES.PHYSICAL
	}
}
var SFX_TYPES_PERM: Dictionary = {
	"ui" : true,
	"game_world" : true
}

var IS_HEPTIC_FEEDBACK_PERMITTED: bool = true
const DEATH_CORRODE_SHADER_MATERIAL: ShaderMaterial = preload("res://Shaders/Material/enemy_death_corrode.tres")
const FREEZE_SHADER_MATERIAL: ShaderMaterial = preload("res://Shaders/Material/freeze_shader_mat.tres")
const ON_RUN_FEATURES: Script = preload("res://Scripts/on_run_features.gd")
const ENEMY_DEATH_STREAM_01: AudioStream = preload("res://Assets/SFX/EnemyDying01.wav")
const ENEMY_DEATH_STREAM_02: AudioStream = preload("res://Assets/SFX/EnemyDying02.wav")
const ENEMY_DEATH_STREAM_03: AudioStream = preload("res://Assets/SFX/GranularExplosion.wav")

var FEATURE_AND_SUMMON_MANAGEMENT_SYSTEM: Node = null
var PLAYER: Player = null
var PLAYERS_WEAPON_SYSTEM: Node2D = null
var WORLD: Node2D = null
var ON_RUN_HUD: Control = null
var PROGRESSION_CHOICE_SYSTEM: Node = null
var DETECTOR: BodyDetect = null
var activeCamera: Camera2D = null
var WAVE_MANAGER: Node = null
var TOTAL_ENEMY_KILLS: int = 0

## Descend mode, chosen on the Descend screen before the run starts.
## Endless: no finish line, submitted to the leaderboards (kills, wave, time).
## Standard: survive STANDARD_SECONDS to finish the descend.
## Quickplay: survive QUICKPLAY_SECONDS, with doubled EXP gain.
## Waveless: no waves, enemies keep pouring in; no finish line, ranked on its
## own leaderboard by survival time.
## (New modes go at the end, so the existing values never change.)
## Options offered on each level-up.
const LEVEL_UP_OPTIONS: int = 4

enum GAME_MODE { ENDLESS, STANDARD, QUICKPLAY, WAVELESS }
var gameMode: int = GAME_MODE.ENDLESS
const STANDARD_SECONDS: float = 900.0
const QUICKPLAY_SECONDS: float = 420.0
const QUICKPLAY_EXP_MULTIPLIER: float = 2.0
## Set once a timed mode's goal is met; freezes spawning and blocks further deaths.
var runGoalReached: bool = false

func is_standard_mode() -> bool:
	return gameMode == GAME_MODE.STANDARD

func is_quickplay_mode() -> bool:
	return gameMode == GAME_MODE.QUICKPLAY

func is_waveless_mode() -> bool:
	return gameMode == GAME_MODE.WAVELESS

## Endless and Waveless descends are submitted to the leaderboards (Waveless
## to its own board only).
func is_ranked_mode() -> bool:
	return gameMode == GAME_MODE.ENDLESS or gameMode == GAME_MODE.WAVELESS

## Seconds to survive to finish the run; 0 means no time limit (Endless, Waveless).
func mode_survival_goal() -> float:
	match gameMode:
		GAME_MODE.STANDARD: return STANDARD_SECONDS
		GAME_MODE.QUICKPLAY: return QUICKPLAY_SECONDS
	return 0.0

func mode_exp_multiplier() -> float:
	return QUICKPLAY_EXP_MULTIPLIER if gameMode == GAME_MODE.QUICKPLAY else 1.0

## Ad revives used this run; capped by MAX_AD_REVIVES_PER_RUN. Anchor Shard
## revives have no limit (as many as the player owns).
var RUN_AD_REVIVES: int = 0
## Echoes picked up off the field this run (echo_drops.gd), already banked.
var RUN_ECHOES_PICKED: int = 0
const MAX_AD_REVIVES_PER_RUN: int = 2
## Scales every enemy's chase speed (their speeds relative to each other stay
## the same). At 1.2, enemy 1 runs 180 px/s.
const ENEMY_SPEED_MULTIPLIER: float = 1.2

## Every enemy's size: each sets its root scale to this in _ready, and
## anything that sets an enemy's scale outright multiplies by it.
const ENEMY_SIZE: float = 0.7

const DAMAGE_TEXT_OFFSET: Vector2 = Vector2(40.0, -40.0) * ENEMY_SIZE
func add_damage_text(globalPosEnemy: Vector2, damage: float, damageType: int, isCrit: bool = false) -> void:
	WORLD.damageNumbers.add(globalPosEnemy + DAMAGE_TEXT_OFFSET, damage, damageType, isCrit)


func freeze_world(duration: float):
	Engine.time_scale = 0.0 
	await get_tree().create_timer(duration, true, false, true).timeout
	Engine.time_scale = 1.0


func vibrate_handheld(duration_ms: int, amplitude: float) -> void:
	if IS_HEPTIC_FEEDBACK_PERMITTED:
		Input.vibrate_handheld(duration_ms, amplitude)


## The whole game's loudness: every sound and the run music play through the
## Master bus, turned down this much. Home's music makes up for it, so it
## stays as loud as before (home.gd).
const MASTER_VOLUME_DB: float = -3.0

func _ready() -> void:
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index(&"Master"), MASTER_VOLUME_DB)
	# Initialize AdMob for rewarded ads
	if OS.get_name() in ["Android", "iOS"]:
		AdMobManager.initialize()
