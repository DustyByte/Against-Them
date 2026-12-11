extends Node


var b := Option.new("Lightning Strike", {
	lightningStats = {
		isSummon = true,
		damage = 20.0,
		afterAmmo = 2,
		amount = 1,
		chain = 0,
		chainDamageRetention = 0.5
	}
}, "Summon a lightning strike on a nearby enemy every 2nd weapon's shot. Lightning deals 20 Electro Damage.", 'I', "res://Assets/HUD Elements/OptionIcons/Lightning.png", true)

var ba := Option.new("Hexa Snail", {
	snailAmmount = 1,
	hexaSnailStats = {
		damage = 20,
		baseCD = 3,
		attackSpeed = 1.0
	}
}, "Summon a snail friend that strikes a random enemy with lightning every 3 seconds dealing 20 Electro Damage.", 'II.I', "res://Assets/HUD Elements/OptionIcons/Lightning.png")

var bb := Option.new("Chain Reaction", {}, 'Your Lighting chains to 1 additional enemy dealing half of the damage.', 'II.II', "res://Assets/HUD Elements/OptionIcons/Lightning.png")

## Up to 3 picks: 20% -> 30% -> 40% chance per strike, same description each time.
var bc := Option.new("Charged Magazine", {
	reloadChance = 0.2,   # per strike, first pick
	reloadChanceStep = 0.1,   # added by each later pick
	reloadAmmo = 2,
	maxPicks = 3
}, "Lightning strike has a chance to immediately reload 2 ammo into your weapon.", 'II.III', "res://Assets/HUD Elements/OptionIcons/Lightning.png")

var baa := Option.new('Aggresive Snail', {}, "Hexa-snail lightning damage is increased by 50%", 'III.I', "res://Assets/HUD Elements/OptionIcons/Lightning.png")

var bba := Option.new('More Power Rabit!', {}, 'Chained Lightning strikes now retains +5% damage.', 'III.II', "res://Assets/HUD Elements/OptionIcons/Lightning.png")

var baabbaa := Option.new('Hexa Adapt', {}, 'Hexa snails lightnings gains all the effects of your lightning.', 'IV.I', "res://Assets/HUD Elements/OptionIcons/Lightning.png")

var c := Option.new("Retribution", {
	retriStats = {
		isSummon = true,
		damage = 20.0,
		range = 600.0,
		severeJudgement = 0,
		harvestedVigor = 0
	}
}, "Summon a temporal space distortion near every enemy nearby dealing 20 Exotic Damage.", 'I', "res://Assets/HUD Elements/OptionIcons/Retri.png", true)

var ca := Option.new("Severe Judgement", {
	killMileStoneIncreaseDBy = 20.0   # flat Retribution damage added
}, 'Killing 70 enemies with Retribution increases Retribution Damage by 20 Exotic.', 'II.I', "res://Assets/HUD Elements/OptionIcons/Retri.png")

var cb := Option.new("Harvested Vigor", {
	killMileStoneIncreaseMaxHPBy = 50.0
}, "Killing 70 enemies with Retribution Increases your Max HP by 50.", 'II.II', "res://Assets/HUD Elements/OptionIcons/Retri.png")

var cacba := Option.new('Holy Might', {}, 'For every 100 HP you currently have, increase Retribution Damage by 10.', 'III.I', "res://Assets/HUD Elements/OptionIcons/Retri.png")

var d := Option.new("Silver Storm", {
	silStormStats = {
		isSummon = true,
		damage = 15.0,
		cd = 3.0
	}
}, "Summon & shoot out an ice storm every 3 seconds. Deals 15 Frost Damage to enemies on its path.", 'I', "res://Assets/HUD Elements/OptionIcons/SilverStorm.png", true)

var da := Option.new('Cold Wind', {}, "Freezes enemies on its path.", 'II.I', "res://Assets/HUD Elements/OptionIcons/SilverStorm.png")

var db := Option.new("Quicker Stroms", {}, "Reduce SilverStorm CD by 24%.", 'II.II', "res://Assets/HUD Elements/OptionIcons/SilverStorm.png")

## Up to 4 picks: 20% -> 40% -> 60% -> 80% chance per storm hit, same description each time.
var dadba := Option.new("Lightning Storm", {
	lightningChance = 0.2,   # added by each pick
	maxPicks = 4
}, 'Lightning has a 20% chance to fall on each enemy on the Storms path.', 'III.I', "res://Assets/HUD Elements/OptionIcons/SilverStorm.png")

var e := Option.new("Recall Dagger", {
	recallKnifeStats = {
		isSummon = true,
		damage = 10.0,
		cd = 2.5,
		bleedDamage = 2.0,
		amount = 1,
		toStackMult = 0
	}
}, "Summon a large dagger that shoots outwards and flies back to you, dealing 10 Damage to enemies on its path. Inflicts bleed.", 'I', "res://Assets/HUD Elements/OptionIcons/RecallKnife.png", true)

var ea := Option.new('Heavy Dagger', {}, "Dagger gets a KnockBack effect.", 'II.I', "res://Assets/HUD Elements/OptionIcons/RecallKnife.png")

var eb := Option.new("Quick Draw", {}, "Dagger CD Reduced by 28%.", 'II.II', "res://Assets/HUD Elements/OptionIcons/RecallKnife.png") 

var eaeba := Option.new("Accumulate", {}, "Gain a stack for each enemy hit during the outward throw. Each stack increases the dagger's return damage by 2. Stacks reset on next throw.", 'III.I', "res://Assets/HUD Elements/OptionIcons/RecallKnife.png")

var eaebaa := Option.new("Soul Harvest", {}, "Get +50 max Hp for every 120 enemies killed using flying daggers.", 'IV.I', "res://Assets/HUD Elements/OptionIcons/RecallKnife.png")

var f := Option.new("Aura", {
	auraStats = {
		isSummon = true,
		damage = 10.0,
		cd = 1.0,
		range = 150.0,
		killMilestoneMult = 0,
		killCount = 0
	}
}, "Gain an aura that deals 10 Exotic damage to all nearby enemies.", 'I', "res://Assets/HUD Elements/OptionIcons/Aura.png", true)

var fa := Option.new("Rhythm Increase", {}, "Aura damage tick CD Reduced by 24%.", 'II.I', "res://Assets/HUD Elements/OptionIcons/Aura.png")

var fb := Option.new("Aura Farm", {}, "Aura Damage doubled.", 'II.II', "res://Assets/HUD Elements/OptionIcons/Aura.png")

var fc := Option.new("Broader Field", {}, "Aura range +25%", 'II.III', "res://Assets/HUD Elements/OptionIcons/Aura.png")

var fafbfca := Option.new("Overflowing Might", {}, 'Every 250 enemies killed by Aura increases weapon damage by 1', 'III.I', "res://Assets/HUD Elements/OptionIcons/Aura.png")

var g := Option.new("Miniature Star", {
	starAmount = 1,
	starStats = {
		isSummon = true,
		damage = 15.0,
		burnDamage = 4.0,
		cd = 4.0/TAU,
	}
}, "Summon a mini star that orbits around you and deals 15 Inferno Daamge. Inflicts burn.", 'I', "res://Assets/HUD Elements/OptionIcons/MiniStar.png", true)

var ga := Option.new("More Fusion", {}, "Star grows larger and hotter, dealing more damage.", 'II.I', "res://Assets/HUD Elements/OptionIcons/MiniStar.png")

var gb := Option.new("Faster Orbit", {}, "Star orbit time Reduced by 25%.", 'II.II', "res://Assets/HUD Elements/OptionIcons/MiniStar.png")

var gagba := Option.new("Anomaly", {}, "Star collapses into a black hole.", 'III.I', "res://Assets/HUD Elements/OptionIcons/MiniStar.png")

var gagbaa := Option.new("Feed the Monster", {},  "Black holes Event horizon enlargens by 10%", 'IV.I', "res://Assets/HUD Elements/OptionIcons/MiniStar.png")

var h := Option.new("Wisp", {
	orbStats = {
		isSummon = true,
		damage = 5.0,
		cd = 2.0,
		burnDamage = 4.0,
		beamThickness = 3.0,
		hasLock = false
	}
}, "Summon a Wisp that shoots a weak laser beam towards nearest enemy. Inflicts short burn.", 'I', "res://Assets/HUD Elements/OptionIcons/Wisp.png", true)

var ha := Option.new("Thiccer Beam", {}, "Increase Beam Thickness and damage", 'II.I', "res://Assets/HUD Elements/OptionIcons/Wisp.png")

var hb := Option.new("Quicker Strikes", {}, "Reduce Laser CD by 28%.", 'II.II', "res://Assets/HUD Elements/OptionIcons/Wisp.png")

var hba := Option.new("Focus", {}, "Locks on and Keeps beaming an enemy until it dies. No effect on Boss.", 'III.I', "res://Assets/HUD Elements/OptionIcons/Wisp.png")

var hahbaa := Option.new("Eliminate", {}, "While Focus is locked on, the beam starts over from its base thickness and damage (Thiccer Beam no longer counts and is no longer offered), then grows thicker and stronger every second for 10 seconds, up to 3x thickness and 60x damage.", 'IV.I', "res://Assets/HUD Elements/OptionIcons/Wisp.png")

## Overload itself (lightning on a burning enemy) is the world's own physics
## now (on_run_features.gd), so its explosion is a tier-I option.
## Up to 3 picks: 20% -> 40% -> 60% of the overload damage, same text each time.
var ia := Option.new("Overload Explosion", {
	overloadExplosion = true,
	overloadExplosionStep = 0.2,   # added by each pick
	maxPicks = 3
}, "Enemies killed by overload explode, dealing 20% of the overload damage to nearby enemies. Stacks up to 3 times.", 'I', "res://Assets/HUD Elements/OptionIcons/Overload.png", true)

var j := Option.new("Life", {
	maxHPIncrease = 50.0
}, "Max HP +50", 'I', "res://Assets/HUD Elements/OptionIcons/HP.png", true)

var ja := Option.new("Reaper’s Rebate", {}, "Killing 100 enemies Regains 20 HP.", 'II.I', "res://Assets/HUD Elements/OptionIcons/HP.png")

var jaa := Option.new("Regen", {}, "Regain 5 HP per 5 seconds", 'III.I', "res://Assets/HUD Elements/OptionIcons/HP.png")

var k := Option.new("Force", {
	weaponDamageMultiplier = 1.10
}, "Weapon Damage +10%", 'I', "res://Assets/HUD Elements/OptionIcons/StrongerWeapon.png", true)

var ka := Option.new("Rhythm", {}, "For every enemy killed there is a 1% chance to get +1% Weapon damage.", 'II.I', "res://Assets/HUD Elements/OptionIcons/StrongerWeapon.png")

var kb := Option.new("Heavy Impact", {}, "+20% weapon damage & + 30% knockback.", 'II.II', "res://Assets/HUD Elements/OptionIcons/StrongerWeapon.png")

var kaa := Option.new("Monster Hunter", {}, "Killing a boss increases weapon damage by +5% & increases chances of Rhythm", 'III.I', "res://Assets/HUD Elements/OptionIcons/StrongerWeapon.png")

var kakba := Option.new("Rhythm Accumulate", {}, "Ammo +1. If the chance to gain damage in Rhythm fails to trigger, then add the chance to next kill. Resets upon weapon damage gain from Rhythm.", 'III.II', "res://Assets/HUD Elements/OptionIcons/StrongerWeapon.png")

var kaakakbaa := Option.new("Overpowered", {}, "+50% weapon damage and +50% knockback.", 'IV.I', "res://Assets/HUD Elements/OptionIcons/StrongerWeapon.png")

var l := Option.new("Greed", {
	pickUpRangeBonus = 0.5   # of the base pickup range; adds up, never multiplies
}, "Pickup Range +50%", 'I', "res://Assets/HUD Elements/OptionIcons/Greed.png", true)

var la : = Option.new("Momentum Pickups", {}, "Picking up an exp has 0.5% chance to increases attack speed.", 'II.I', "res://Assets/HUD Elements/OptionIcons/Greed.png")

var laa := Option.new("Recycle", {}, "Picking up an exp has 5% chance to refill 1 ammo of the selected Weapon.", 'III.I', "res://Assets/HUD Elements/OptionIcons/Greed.png")

var m := Option.new("Faster", {}, "Increases weapon attack speed by 25%.", 'I', "res://Assets/HUD Elements/OptionIcons/Faster.png", true)

var ma := Option.new('Adrenaline', {}, "Taking damage increases movement speed & attack speed by 60% for 5 seconds.", 'II.I', "res://Assets/HUD Elements/OptionIcons/Faster.png")

var mb := Option.new('Rapid Manifestation', {}, "All Summon CD Reduced by 28%.", 'II.II', "res://Assets/HUD Elements/OptionIcons/Faster.png")

var mamba := Option.new("Summon Adrenaline", {}, "Taking Damage now increases attack speed of Summons as well for 5 seconds.", 'III.I', "res://Assets/HUD Elements/OptionIcons/Faster.png")

var n := Option.new("Gravity Bomb", {
	gravityBombStats = {
		isSummon = true,
		amount = 1,
		damage = 5.0,
		cd = 5.0,
		hitCD = 0.5,
		damageType = global.DAMAGE_TYPES.EXOTIC,
		pullStrength = 90.0,
		duration = 3.0,
		range = 1.3,
		hasResonance = false
	}
}, "Throws a gravity bomb to a random place creating a gravity zone.", 'I', "res://Assets/HUD Elements/OptionIcons/GravityBomb.png", true)

var na := Option.new("Crushing Weight", {}, "Gravity zone damage tick CD Reduced by 28%.", 'II.I', "res://Assets/HUD Elements/OptionIcons/GravityBomb.png")

var nb := Option.new("Extended Singularity", {}, "Gravity zone radius increases by 10%.", 'II.II', "res://Assets/HUD Elements/OptionIcons/GravityBomb.png")

var nc := Option.new("Lasting Anomaly", {}, "Gravity zone remains active for 1 second longer.", 'II.III', "res://Assets/HUD Elements/OptionIcons/GravityBomb.png")

var nanbnca := Option.new("Resonance", {}, "Gravity zone resonates. Any damage dealt to an enemy within the zone is also applied to all other enemies inside the zone.", 'III.I', "res://Assets/HUD Elements/OptionIcons/GravityBomb.png")

var fieryFieldIconPath: String = "res://Assets/HUD Elements/OptionIcons/FireField.png"
var o := Option.new("Fiery Field", {
	fieryFieldStats = {
		isSummon = true,
		amount = 1,
		damage = 7.0,
		burnDamage = 2.0,
		hitCD = 0.74,
		duration = 2.5,
		cd = 5.0,
		radius = 150.0,
		hasBrittleVeins = false
	}
}, "Drop a Bomb that ignites the ground on fire.", 'I', fieryFieldIconPath, true)

var oa := Option.new("Quicker Wildfire", {}, "Reduce drop CD by 0.8 sec.", 'II.I', fieryFieldIconPath)

var ob := Option.new("Brittle Veins", {}, "When dropped over frozen enemies, they explode into 3 ice shards, causing bleed upon hitting enemy.", 'II.II', fieryFieldIconPath)

var oaa := Option.new("Rapid Ignition", {}, "Fire Area radius +20%. Increase damage by 3.", 'III.I', fieryFieldIconPath)

var oaoba := Option.new("Relentless Pulse", {}, "Damage tick CD Reduced by 33%.", 'III.II', fieryFieldIconPath)

var cryoliteIconPath: String = "res://Assets/HUD Elements/OptionIcons/Cryolite.png"
var p := Option.new("Cryolite", {
	cryoliteStats = {
		isSummon = true,
		amount = 1,
		damage = 15.0,
		cd = 0.75,
		knockBackIntensity = 25.0,
		damageType = global.DAMAGE_TYPES.FROST,
		freezeDuration = 2.0,
		lifeSteal = 0.0,
		icicleExplosion = false
	}
}, "Summon a Crystal that shoots out icicles towards enemy dealing 10 Frost damage & Freezing them.", 'I', cryoliteIconPath, true)

var pa := Option.new("Cryolite II", {}, 'For every 20 HP you currently have, increase Icicle damage by 5.', 'II.I', cryoliteIconPath)

var pb := Option.new("Cryo Increase", {}, "Throw one additional Icicle.", 'II.II', cryoliteIconPath)

var pc := Option.new("Colder", {}, "Increase freeze duration", 'II.III', cryoliteIconPath)

var pbpca := Option.new("Icicle Explosion", {}, "Frozen enemies killed with icicle, explodes into more icicles.", 'III.I', cryoliteIconPath)

var papba := Option.new("Life Steal", {}, 'Take 0.1% amount of damage dealt from an Icicle and add it to your HP.', 'III.II', cryoliteIconPath)

var hastenBeastIconPath: String = "res://Assets/HUD Elements/OptionIcons/HastenTheBeast.png"
var q := Option.new("Hasten The Beast", {}, "All Summon CD Reduced by 28%.", 'I', hastenBeastIconPath, true)

#var qa := Option.new("Conductive Hallows", {}, "All summon attack speed +15%. Summons Have a 33% Chance to Summon a lightning strike on a random enemy.")
#
#var qb := Option.new("Glowing Hallows", {}, "All Summons Attack Speed +10%. summons have 35% chance to Call down a fire field bomb.")
#
#var qaqba := Option.new("Sync", {}, "All Summon gains attack speed equivalent to your attack speed")

var enrageBeast: String = "res://Assets/HUD Elements/OptionIcons/EnrageTheBeast.png"
var r := Option.new("Enrage The Beast", {}, "All Summon damage +30%", 'I', enrageBeast, true)

var slashIconPath: String = "res://Assets/HUD Elements/OptionIcons/Slash.png"
## Up to SLASH_MAX_PICKS picks: each throws one more slash, spread around Echo.
var s := Option.new("Slash", {
	slashStats = {
		isSummon = true,
		damage = 15.0,
		cd = 2.5,
		bleedDamage = 2.0,
		amount = 1,
		range = 420.0,      # px the crescent flies
		rift = false,       # Sekaizan
		riftDamage = 30.0
	}
}, "Throws a wide slash outwards dealing physical damage.", 'I', slashIconPath, true)

var sa := Option.new("Flurry", {}, "Reduce Slash CD by 25%.", 'II.I', slashIconPath)

## Up to 3 picks, +35% of the base range each.
var sb := Option.new("Long Reach", {
	rangeStep = 0.35,
	maxPicks = 3
}, "Slashes travel 35% further.", 'II.II', slashIconPath)

var sasba := Option.new("Sekaizan", {}, "Where a slash forms, space is cut open. The tear lingers for 2.5 seconds, dealing 30 Exotic Damage to nearby enemies every 0.5 seconds.", 'III.I', slashIconPath)

var allOptions: Array[Option] = []

## Options from a tree Echo has already picked from (Lightning, Wisp, ...) are
## this many times as likely to be offered as the rest, so a build can grow
## deeper instead of spreading thin. 1.0 = no preference.
const PICKED_TREE_WEIGHT: float = 2.5
## Once picked, these options are this many times likelier again on top of
## PICKED_TREE_WEIGHT, so they show up more often than the rest of their tree
## (Recall Dagger: each pick adds a dagger).
const PICKED_OPTION_WEIGHTS: Dictionary = { "Recall Dagger": 2.9 }   # 2.9: offered in ~60% of level-ups once picked
## Option name -> the name of the first option of its tree (built in _ready).
var _treeOf: Dictionary = {}
## Trees picked from this run (root name -> true).
var _pickedTrees: Dictionary = {}
## Options picked this run (name -> true).
var _pickedOptions: Dictionary = {}


## Called with every option Echo takes: its tree becomes favoured.
func register_pick(option: Option) -> void:
	_pickedTrees[_treeOf.get(option.name, option.name)] = true
	_pickedOptions[option.name] = true


func _option_weight(option: Option) -> float:
	var weight: float = PICKED_TREE_WEIGHT if _pickedTrees.has(_treeOf.get(option.name, option.name)) else 1.0
	if _pickedOptions.has(option.name):
		weight *= PICKED_OPTION_WEIGHTS.get(option.name, 1.0)
	return weight


## Options that only do something once Echo has a summon: they aren't offered
## before then. The cooldown ones need a summon with a cooldown (Lightning
## Strike has none).
func _needs_missing_summon(option: Option) -> bool:
	var features: Node = global.FEATURE_AND_SUMMON_MANAGEMENT_SYSTEM
	match option.name:
		"Hasten The Beast", "Rapid Manifestation", "Summon Adrenaline":
			return features._summon_cooldown_keys().is_empty()
		"Enrage The Beast":
			return not features.has_summon()
	return false


func give_selectable_options(amountOfOptionsToReturn: int) -> Array[Option]:
	var availableOptions: Array[Option] = []
	for option in allOptions:
		if option.isAvailable and not _needs_missing_summon(option):
			availableOptions.append(option)
	
	amountOfOptionsToReturn = clamp(amountOfOptionsToReturn, 0, availableOptions.size())
	# Weighted draw without repeats (Efraimidis-Spirakis): each option gets the
	# key u^(1 / weight) and the highest keys win, so a weight of 2.5 makes an
	# option that much likelier to be drawn first.
	var keyed: Array = []
	for option in availableOptions:
		keyed.append([pow(randf(), 1.0 / _option_weight(option)), option])
	keyed.sort_custom(func(a, b): return a[0] > b[0])
	var picked: Array[Option] = []
	for i in amountOfOptionsToReturn:
		picked.append(keyed[i][1])
	return picked


func _ready() -> void:
#region Lightning
	baa.augment_child(baabbaa)
	bba.augment_child(baabbaa)
	ba.augment_children([baa])
	bb.augment_children([bba])
	b.augment_children([ba, bb, bc])
#endregion
	
#region Retribution
	c.augment_children([ca, cb])
	ca.augment_child(cacba)
	cb.augment_child(cacba)
#endregion
	
#region Silver Storm
	d.augment_children([da, db])
	da.augment_child(dadba)
	db.augment_child(dadba)
#endregion
	
#region Recall Dagger
	e.augment_children([ea, eb])
	ea.augment_child(eaeba)
	eb.augment_child(eaeba)
	eaeba.augment_child(eaebaa)
#endregion
	
#region Aura
	f.augment_children([fa, fb, fc])
	fa.augment_child(fafbfca)
	fb.augment_child(fafbfca)
	fc.augment_child(fafbfca)
#endregion
	
#region Star
	g.augment_children([ga, gb])
	ga.augment_child(gagba)   # Anomaly: only after More Fusion x5 (see FEATURE_AND_SUMMON_MANAGEMENT_SYSTEM)
	gagba.augment_child(gagbaa)
#endregion
	
#region Wisp
	h.augment_children([ha, hb])
	hb.augment_child(hba)
	hba.augment_child(hahbaa)
#endregion
	
#region Cryolite
	p.augment_children([pa, pb, pc])
	pa.augment_child(papba)
	pb.augment_children([papba, pbpca])
	pc.augment_child(pbpca)
#endregion
	
#region Stronger Weapon
	k.augment_children([ka, kb])
	ka.augment_children([kaa, kakba])
	kb.augment_child(kakba)
	kaa.augment_child(kaakakbaa)
	kakba.augment_child(kaakakbaa)
#endregion
	
#region Faster
	m.augment_children([ma, mb])
	ma.augment_child(mamba)
	mb.augment_child(mamba)
#endregion
	
#region Gravity Bomb
	n.augment_children([na, nb, nc])
	na.augment_child(nanbnca)
	nb.augment_child(nanbnca)
	nc.augment_child(nanbnca)
#endregion
	
#region Fiery Field
	o.augment_children([oa, ob])
	oa.augment_children([oaa, oaoba])
	ob.augment_child(oaoba)
#endregion
	
#region Slash
	s.augment_children([sa, sb])
	sa.augment_child(sasba)
	sb.augment_child(sasba)
#endregion
	
#region Life
	j.augment_child(ja)
	ja.augment_child(jaa)
#endregion
	
#region Greed
	l.augment_child(la)
	la.augment_child(laa)
#endregion
	
#region Hasten The Beast
	#q.augment_children([qa, qb])
	#qa.augment_child(qaqba)
	#qb.augment_child(qaqba)
#endregion
	
	var properties: Array[Dictionary] = get_property_list()
	var optionStringName: StringName = &"Option"
	for prop in properties:
		if prop.class_name == optionStringName:
			var value = get(prop.name)
			allOptions.append(value)
	_map_trees()
	
	global.PROGRESSION_CHOICE_SYSTEM = self


## Fills _treeOf: every option under a tree's first option (one that is no
## other option's child) maps to that first option's name.
func _map_trees() -> void:
	var isChild: Dictionary = {}
	for option in allOptions:
		for child in option.children:
			isChild[child] = true
	for option in allOptions:
		if isChild.has(option):
			continue
		var stack: Array[Option] = [option]
		while not stack.is_empty():
			var o: Option = stack.pop_back()
			if _treeOf.has(o.name):
				continue
			_treeOf[o.name] = option.name
			stack.append_array(o.children)
