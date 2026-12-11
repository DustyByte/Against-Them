extends Node2D

@onready var expDrops: ExpDrops = $ExpDropMMI
var particleBP: PackedScene = preload("res://Scenes/Effects/particles_throw.tscn")
var GPUParticlePool: Array[GPUParticles2D] = []
var ASP2dPool: Array[AudioStreamPlayer2D] = []
var ASPPool: Array[AudioStreamPlayer] = []
var ASP2dPoolSize: int = 0
var ASPPoolSize: int = 0
var poolCount: int = 0
var elapsedTime: float = 0.0
## Seconds to survive to finish this run (Standard/Quickplay); 0 for Endless.
## The run HUD's timer counts down from it, or up when it is 0.
var survivalGoal: float = 0.0
## Floating damage numbers (global.add_damage_text). Made here, before any
## child is ready, so it is never missing when the first hit lands.
var damageNumbers: DamageNumbers = null
## Frozen enemies die by shattering; it also draws their ice dust.
var frozenShatter: FrozenShatter = null
## Keeps enemies from piling onto each other (they don't collide physically).
var enemyCrowd: EnemyCrowd = null
## Every bleed (Recall Dagger) and its drops (on_run_features.bleed_inflict).
var bleedSystem: BleedSystem = null
## Every burn and its flames (on_run_features.burn_inflict).
var burnSystem: BurnSystem = null
var echoDrops: EchoDrops = null
## Every lightning spark (lightning_effect.gd flashes), and the idle bolts.
var lightningSparks: LightningSparks = null
var lightningPool: Array[Lightning] = []
## Every stun (Surge) and its sparks.
var stunSystem: StunSystem = null
## Explosion bursts (and enemy 6's glow), reused instead of made per blast.
var explosionPool: ExplosionPool = null
## elapsedTime from which the next enemy 4 may leap. One leap at a time across
## the whole field: each leap pushes this forward by the shared cooldown.
var enemyLeapReadyAt: float = 0.0
## Clock for the enemy body animation in enemy.gdshader. Unlike the shader's
## own TIME it stops while the game is paused or the world is frozen. Wraps
## every 12 s, a whole number of every enemy animation's cycles (enemy 1: 1 s,
## enemy 4: 0.8 s, enemy 6: 0.6 / 0.65 s = 13 walk loops).
var enemyAnimTime: float = 0.0
const ENEMY_ANIM_TIME_WRAP: float = 12.0


func _init() -> void:
	damageNumbers = DamageNumbers.new()
	damageNumbers.name = "DamageNumbers"
	add_child(damageNumbers)
	enemyCrowd = EnemyCrowd.new()
	enemyCrowd.name = "EnemyCrowd"
	add_child(enemyCrowd)
	bleedSystem = BleedSystem.new()
	bleedSystem.name = "BleedSystem"
	add_child(bleedSystem)
	frozenShatter = FrozenShatter.new()
	frozenShatter.name = "FrozenShatter"
	add_child(frozenShatter)
	burnSystem = BurnSystem.new()
	burnSystem.name = "BurnSystem"
	add_child(burnSystem)
	lightningSparks = LightningSparks.new()
	lightningSparks.name = "LightningSparks"
	add_child(lightningSparks)
	stunSystem = StunSystem.new()
	stunSystem.name = "StunSystem"
	add_child(stunSystem)
	explosionPool = ExplosionPool.new()
	explosionPool.name = "ExplosionPool"
	add_child(explosionPool)
	echoDrops = EchoDrops.new()
	echoDrops.name = "EchoDrops"
	add_child(echoDrops)


func fill_gpu_particle_pool(amount: int) -> void:
	GPUParticlePool.resize(amount)

	for i in range(amount):
		var p: GPUParticles2D = particleBP.instantiate()
		add_child(p)
		p.emitting = false
		GPUParticlePool[i] = p


func get_throwable_gpu_particles() -> GPUParticles2D:
	var p: GPUParticles2D = GPUParticlePool[poolCount]

	poolCount += 1
	if poolCount == GPUParticlePool.size():
		poolCount = 0

	return p


func fill_audio_stream_player_2d_pool(amount: int) -> void:
	ASP2dPool.resize(amount)
	ASP2dPoolSize = amount
	for i in range(amount):
		ASP2dPool[i] = AudioStreamPlayer2D.new()
		ASP2dPool[i].process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(ASP2dPool[i])


## `pitch` 0 means normal pitch. Pitch and volume are set on every play: the
## players are reused, so a boosted sound must not leave later sounds boosted.
var nextASP2d: int = 0
func audio_2d_play(AS: AudioStream, enemyGlobalPosition: Vector2, sfxType: String, pitch: float = 0.0, vdb: float = 0.0) -> void:
	if not global.SFX_TYPES_PERM[sfxType]:
		return

	var player: AudioStreamPlayer2D = ASP2dPool[nextASP2d]
	player.global_position = enemyGlobalPosition
	player.stream = AS
	player.pitch_scale = pitch if pitch > 0.0 else 1.0
	player.volume_db = vdb
	player.play()

	nextASP2d = (nextASP2d+1) % ASP2dPoolSize


## Like audio_2d_play, but on a player of its own that no other sound can
## take over (freed when it finishes). For a few long, important sounds (the
## Nova Charge, the Magnetar): through the shared pool, a crowd dying at once
## cycles every player and cuts them off.
func audio_2d_play_owned(AS: AudioStream, at: Vector2, sfxType: String, pitch: float = 0.0, vdb: float = 0.0) -> void:
	if not global.SFX_TYPES_PERM[sfxType]:
		return
	var player := AudioStreamPlayer2D.new()
	player.process_mode = Node.PROCESS_MODE_ALWAYS
	player.stream = AS
	player.pitch_scale = pitch if pitch > 0.0 else 1.0
	player.volume_db = vdb
	player.finished.connect(player.queue_free)
	add_child(player)
	player.global_position = at
	player.play()


func fill_audio_stream_player_pool(amount: int) -> void:
	ASPPool.resize(amount)
	ASPPoolSize = amount
	for i in range(amount):
		ASPPool[i] = AudioStreamPlayer.new()
		add_child(ASPPool[i])


var nextASP: int = 0
func audio_play(AS: AudioStream, sfxType: StringName, pitch: float = 0.0, vdb: float = 0.0) -> void:
	if not global.SFX_TYPES_PERM[sfxType]:
		return

	var player: AudioStreamPlayer = ASPPool[nextASP]
	player.stream = AS
	player.pitch_scale = pitch if pitch > 0.0 else 1.0
	player.volume_db = vdb
	player.play()

	nextASP = (nextASP+1) % ASPPoolSize


## Run music: a calm opening that builds, then plays its last two minutes on
## repeat (the loop point is set in the file's import settings). Keeps
## playing through pauses and level-up choices. Follows the Music setting.
const RUN_MUSIC: AudioStream = preload("res://Assets/Music/descend_music.wav")
const RUN_MUSIC_VOLUME_DB: float = -6.0   # was -4
var runMusic: AudioStreamPlayer = null


func _start_run_music() -> void:
	if not SettingsManager.settings.music:
		return
	runMusic = AudioStreamPlayer.new()
	runMusic.name = "RunMusic"
	runMusic.stream = RUN_MUSIC
	runMusic.process_mode = Node.PROCESS_MODE_ALWAYS
	runMusic.volume_db = -40.0
	add_child(runMusic)
	runMusic.play()
	var fadeIn := create_tween().tween_property(runMusic, "volume_db", RUN_MUSIC_VOLUME_DB, 2.0)
	fadeIn.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


## The run is over (results screen): the music fades away and stops.
func fade_out_run_music(time: float = 1.5) -> void:
	if runMusic == null or not runMusic.playing:
		return
	var fadeOut := create_tween()
	fadeOut.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)   # the tree is paused behind the results
	fadeOut.tween_property(runMusic, "volume_db", -60.0, time).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	fadeOut.tween_callback(runMusic.stop)


func _ready() -> void:
	DescendTransition.finish()   # world is in place; lift the loading veil
	global.WORLD = self
	global.TOTAL_ENEMY_KILLS = 0 # per-run count (shown on results)
	global.RUN_AD_REVIVES = 0
	global.RUN_ECHOES_PICKED = 0
	global.runGoalReached = false
	survivalGoal = global.mode_survival_goal()
	AchievementManager.start_run()
	var achievementBanners: Node = preload("res://Scripts/achievement_banner_presenter.gd").new()
	achievementBanners.name = "AchievementBannerPresenter"
	$CanvasLayer.add_child(achievementBanners)

	fill_gpu_particle_pool(10)
	fill_audio_stream_player_2d_pool(16)
	fill_audio_stream_player_pool(6)
	_start_run_music()


## A timed mode's clock ran out (Standard or Quickplay): freeze the run and
## open the results panel with a completion title. Endless never gets here.
func _complete_timed_mode() -> void:
	global.runGoalReached = true
	var manager: WaveManager = global.WAVE_MANAGER as WaveManager
	if manager != null:
		manager.stop_waves()
	get_tree().paused = true

	var layer := CanvasLayer.new()
	layer.layer = 2
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(layer)

	var results: Control = load("res://Scenes/HUD/descend_results.tscn").instantiate()
	layer.add_child(results)
	var cleared: int = 0
	if manager != null:
		cleared = maxi(manager.currentWave - 1, 0)
	results.set_stats(global.TOTAL_ENEMY_KILLS, cleared, elapsedTime, true)


func _process(delta: float) -> void:
	elapsedTime += delta
	if survivalGoal > 0.0 and not global.runGoalReached and elapsedTime >= survivalGoal:
		elapsedTime = survivalGoal   # the results show the full time, not a frame over
		_complete_timed_mode()
	enemyAnimTime = fmod(enemyAnimTime + delta, ENEMY_ANIM_TIME_WRAP)
	RenderingServer.global_shader_parameter_set(&"enemy_time", enemyAnimTime)
	if is_instance_valid(global.PLAYER):
		AchievementManager.register_run_time(elapsedTime, delta, global.PLAYER.stats.currentHP)
