-- Talent trees for every class, and the abilities only talents teach. Content only.
local _, ZC = ...
local Data = ZC.Data

---------------------------------------------------------------- abilities only talents teach
local BOWS = { { 1, -35 }, { 3, -15 }, { 5, 0 }, { 8, 12 }, { 13, 5 } }
local SHORT = { { 1, 5 }, { 4, 10 }, { 7, 5 }, { 10, -20 } }
local taught = {
	chain_lightning = {
		name = "Chain Lightning", icon = "Spell_Nature_ChainLightning", kind = "attack", range = 10, curve = SHORT, aim = 5,
		damage = { 4, 6 }, cost = 1, ends = true, cooldown = 3, anim = "cast", bolt = "shock", jumps = 2, leap = 4,
		text = "A hit leaps on to two more enemies within 4 tiles of the last, for 1 less damage each time. The leaps never miss.",
	},
	rockbiter = {
		name = "Rockbiter Strike", icon = "Spell_Nature_RockBiter", kind = "attack", melee = true, aim = 15, range = 1,
		damage = { 4, 5 }, cost = 1, ends = true, anim = "melee",
		text = "A heavy melee blow. Ignores cover.",
	},
	stormstrike = {
		name = "Stormstrike", icon = "Ability_Shaman_Stormstrike", kind = "attack", melee = true, aim = 20, range = 1,
		damage = { 5, 7 }, cost = 1, ends = true, cooldown = 2, anim = "melee", storm = 1,
		text = "Ignores cover. A hit charges the target with lightning: every attack on it deals 2 more damage until the end of its next turn.",
	},
	chain_heal = {
		name = "Chain Heal", icon = "Spell_Nature_HealingWaveGreater", kind = "heal", range = 8, damage = { 3, 5 },
		cost = 1, ends = true, cooldown = 3, anim = "omni", bolt = "nature", jumps = 2, leap = 5,
		text = "Heals an ally, then leaps to two more wounded allies within 5 tiles of the last, for 1 less each time.",
	},
	mortal_strike = {
		name = "Mortal Strike", icon = "Ability_Warrior_SavageBlow", kind = "attack", melee = true, aim = 15, range = 1,
		damage = { 6, 9 }, cost = 1, ends = true, cooldown = 2, anim = "melee", mortal = 2,
		text = "Ignores cover. The wound is so deep that the target can't be healed for 2 turns.",
	},
	bloodthirst = {
		name = "Bloodthirst", icon = "Spell_Nature_BloodLust", kind = "attack", melee = true, aim = 20, range = 1,
		damage = { 4, 6 }, cost = 1, ends = true, cooldown = 2, anim = "melee", leech = 0.5, rush = true,
		text = "Ignores cover. Heals you for half the damage dealt. If it kills, you get an action back.",
	},
	shield_slam = {
		name = "Shield Slam", icon = "INV_Shield_05", kind = "attack", melee = true, aim = 15, range = 1,
		damage = { 3, 5 }, cost = 1, ends = true, cooldown = 4, anim = "melee", stun = 1,
		text = "Ignores cover. A hit stuns: the target loses its next turn.",
	},
	starfall = {
		name = "Starfall", icon = "Spell_Arcane_StarFire", kind = "self", nova = "enemy", range = 9, damage = { 2, 4 },
		cost = 1, ends = true, cooldown = 4, anim = "omni", bolt = "frost",
		text = "Stars strike every enemy you can see within 9 tiles. Never misses, and cover is no help.",
	},
	claw = {
		name = "Claw", icon = "Ability_Druid_Rake", kind = "attack", melee = true, aim = 15, range = 1, crit = 10,
		damage = { 4, 5 }, cost = 1, ends = true, anim = "unarmed",
		text = "A savage melee swipe. Ignores cover.",
	},
	pounce = {
		name = "Pounce", icon = "Ability_Druid_SupriseAttack", kind = "charge", leaping = true, melee = true, aim = 20, range = 7,
		damage = { 4, 6 }, cost = 1, ends = true, cooldown = 3, anim = "unarmed", stun = 1,
		text = "Leap onto an enemy you can see within 7 tiles, over anything in the way and without drawing reaction shots. A hit stuns.",
	},
	tranquility = {
		name = "Tranquility", icon = "Spell_Nature_Tranquility", kind = "self", nova = "ally", range = 7, damage = { 3, 4 },
		cost = 1, ends = true, cooldown = 5, anim = "omni", bolt = "nature",
		text = "Heals you and every ally within 7 tiles, whether you can see them or not.",
	},
	-- Hunter
	call_wolf = {
		name = "Call of the Wild", icon = "Ability_Mount_WhiteDireWolf", kind = "summon", summons = "wolf", range = 4,
		cost = 1, cooldown = 99, anim = "roar",
		text = "Call a wolf to fight beside you for the rest of the battle. Once per battle. Does not end your turn.",
	},
	kill_shot = {
		name = "Kill Shot", icon = "Ability_Hunter_Assassinate", kind = "attack", range = 13, curve = BOWS, aim = 10,
		damage = { 4, 6 }, cost = 1, ends = true, cooldown = 3, anim = "bow", bolt = "arrow", execute = true, rush = true,
		text = "Deals double damage to targets at half health or less. If it kills, you get an action back.",
	},
	wyvern_sting = {
		name = "Wyvern Sting", icon = "INV_Spear_02", kind = "attack", range = 11, curve = BOWS, aim = 10,
		damage = { 1, 1 }, cost = 1, ends = true, cooldown = 3, anim = "bow", bolt = "arrow", sleep = 2,
		text = "A hit puts the target to sleep for 2 turns. Any damage wakes it.",
	},
	-- Mage
	presence = {
		name = "Presence of Mind", icon = "Spell_Nature_EnchantArmor", kind = "self", cost = 0, cooldown = 4, anim = "omni", presence = true,
		text = "Free. Your next ability this turn costs its actions but does not end your turn, so you can cast twice.",
	},
	pyroblast = {
		name = "Pyroblast", icon = "Spell_Fire_Fireball02", kind = "attack", range = 12, curve = SHORT, aim = 10,
		damage = { 8, 11 }, cost = 2, ends = true, cooldown = 3, anim = "cast", bolt = "fire", dot = { 2, 2 },
		text = "Needs both actions. An enormous ball of fire that burns for 2 more damage a turn, twice.",
	},
	frost_nova = {
		name = "Frost Nova", icon = "Spell_Frost_FrostNova", kind = "self", nova = "enemy", range = 4, damage = { 1, 3 }, root = 1, chill = 1,
		cost = 1, cooldown = 4, anim = "omni", bolt = "frost",
		text = "Strikes every enemy you can see within 4 tiles and freezes them in place. Never misses. Does not end your turn.",
	},
	-- Rogue
	mutilate = {
		name = "Mutilate", icon = "Ability_Rogue_ShadowStrikes", kind = "attack", melee = true, aim = 15, range = 1, crit = 15,
		damage = { 5, 7 }, cost = 1, ends = true, cooldown = 2, anim = "melee", dot = { 3, 2 },
		text = "Ignores cover. Both daggers, both poisoned: 2 more damage a turn, 3 times.",
	},
	killing_spree = {
		name = "Killing Spree", icon = "Ability_Rogue_SliceDice", kind = "charge", leaping = true, melee = true, aim = 15, range = 7,
		damage = { 3, 5 }, cost = 1, ends = true, cooldown = 3, anim = "melee", spree = 2, leap = 5,
		text = "Step out of the shadows beside an enemy and strike, then do the same to two more within 5 tiles of each other.",
	},
	vanish = {
		name = "Vanish", icon = "Ability_Vanish", kind = "self", cost = 0, cooldown = 4, anim = "omni", stealth = 2,
		text = "Free. Enemies can't see or attack you for 2 turns, or until you attack. That attack is always a critical hit if it lands. Does not end your turn.",
	},
	-- Priest
	infusion = {
		name = "Power Infusion", icon = "Spell_Holy_PowerInfusion", kind = "shield", infuse = true, range = 8,
		cost = 1, ends = true, cooldown = 3, anim = "omni", bolt = "holy",
		text = "Give an ally one more action this turn, even if they have already finished.",
	},
	holy_nova = {
		name = "Holy Nova", icon = "Spell_Holy_HolyNova", kind = "self", nova = "both", range = 4, damage = { 3, 4 },
		cost = 1, ends = true, cooldown = 3, anim = "omni", bolt = "holy",
		text = "Heals you and every ally within 4 tiles, and burns every enemy you can see there for as much.",
	},
	mind_control = {
		name = "Mind Control", icon = "Spell_Shadow_ShadowWordDominate", kind = "attack", range = 9, curve = SHORT, aim = 10,
		damage = { 1, 1 }, cost = 1, ends = true, cooldown = 4, anim = "cast", bolt = "shadow", puppet = true, stun = 1,
		text = "A hit takes the target's mind: it attacks the nearest of its friends at once, then loses its next turn.",
	},
	-- Paladin
	lay_hands = {
		name = "Lay on Hands", icon = "Spell_Holy_LayOnHands", kind = "heal", range = 2, damage = { 30, 30 },
		cost = 1, cooldown = 99, anim = "omni", bolt = "holy",
		text = "Restore an ally within 2 tiles, or yourself, to full health. Once per battle. Does not end your turn.",
	},
	protection = {
		name = "Blessing of Protection", icon = "Spell_Holy_SealOfProtection", kind = "shield", immune = true, range = 7,
		cost = 1, cooldown = 5, anim = "omni", bolt = "holy",
		text = "Nothing can hurt the ally you bless, or you, until your next turn. Does not end your turn.",
	},
	divine_storm = {
		name = "Divine Storm", icon = "Spell_Holy_SealOfVengeance", kind = "self", nova = "enemy", range = 1, damage = { 4, 6 }, mends = 2,
		cost = 1, ends = true, cooldown = 2, anim = "melee", bolt = "holy",
		text = "Strikes every enemy next to you. Never misses. For each one struck, your most wounded ally recovers 2 health.",
	},
	-- Warlock
	seed = {
		name = "Seed of Corruption", icon = "Spell_Shadow_SeedOfDestruction", kind = "aoe", seed = true, range = 9, radius = 2,
		dot = { 3, 2 }, cost = 1, ends = true, cooldown = 4, anim = "omni", bolt = "shadow",
		text = "Every enemy in a wide area rots for 2 damage a turn, 3 times. Ignores armor and never misses. Your own side is safe.",
	},
	voidwalker = {
		name = "Summon Voidwalker", icon = "Spell_Shadow_SummonVoidWalker", kind = "summon", summons = "voidwalker", range = 4,
		cost = 1, cooldown = 99, anim = "omni",
		text = "Summon a tough demon that can taunt, for the rest of the battle. Once per battle. Does not end your turn.",
	},
	chaos_bolt = {
		name = "Chaos Bolt", icon = "Spell_Fire_SoulBurn", kind = "attack", range = 10, curve = { { 1, 0 }, { 10, 0 } }, sure = true,
		damage = { 6, 8 }, cost = 1, ends = true, cooldown = 3, anim = "cast", bolt = "fire",
		text = "Never misses, and neither cover nor armor is any help against it.",
	},
}
for id, ability in pairs(taught) do
	ability.id = "t_" .. id
	Data.abilities["t_" .. id] = ability
end

---------------------------------------------------------------- talents
-- row 1 is open to all, row 2 needs 1 point in the tree, the capstone (row 3) needs 3.
-- stats: added to the fighter. mods: added to an ability (a table replaces). grant: a new ability.
Data.talents = {
	shaman = {
		{ name = "Elemental", icon = "Spell_Nature_Lightning",
			{ id = "concussion", row = 1, name = "Concussion", icon = "Spell_Fire_Fireball", mods = { lightning_bolt = { damage = 1 }, earth_shock = { damage = 1 } }, text = "Lightning Bolt and Earth Shock deal 1 more damage." },
			{ id = "storm_reach", row = 1, name = "Storm Reach", icon = "Spell_Nature_StormReach", mods = { lightning_bolt = { range = 2, aim = 8 } }, text = "Lightning Bolt gains 8 aim and 2 tiles of range." },
			{ id = "elemental_fury", row = 2, name = "Elemental Fury", icon = "Spell_Fire_Volcano", stats = { crit = 15 }, text = "+15 critical chance." },
			{ id = "reverberation", row = 2, name = "Reverberation", icon = "Spell_Frost_FrostWard", mods = { earth_shock = { cooldown = -1, range = 2 } }, text = "Earth Shock is ready a turn sooner and reaches 2 tiles further." },
			{ id = "chain_lightning", row = 3, name = "Chain Lightning", grant = "t_chain_lightning" } },
		{ name = "Enhancement", icon = "Spell_Nature_LightningShield",
			{ id = "rockbiter", row = 1, name = "Rockbiter Weapon", icon = "Spell_Nature_RockBiter", grant = "t_rockbiter" },
			{ id = "sh_toughness", row = 1, name = "Toughness", icon = "Spell_Holy_Devotion", stats = { hp = 3, armor = 1 }, text = "+3 health and +1 armor." },
			{ id = "ghost_wolf", row = 2, name = "Spirit of the Wolf", icon = "Spell_Nature_SpiritWolf", stats = { move = 2 }, text = "+2 movement." },
			{ id = "sh_anticipation", row = 2, name = "Anticipation", icon = "Spell_Nature_MirrorImage", stats = { dodge = 15 }, text = "+15 dodge." },
			{ id = "stormstrike", row = 3, name = "Stormstrike", grant = "t_stormstrike" } },
		{ name = "Restoration", icon = "Spell_Nature_MagicImmunity",
			{ id = "purification", row = 1, name = "Purification", icon = "Spell_Frost_WizardMark", stats = { heal = 2 }, text = "Your heals restore 2 more health." },
			{ id = "tidal_focus", row = 1, name = "Tidal Focus", icon = "Spell_Frost_ManaRecharge", mods = { healing_wave = { cooldown = -1, range = 2 } }, text = "Healing Wave is ready a turn sooner and reaches 2 tiles further." },
			{ id = "ancestral_healing", row = 2, name = "Ancestral Healing", icon = "Spell_Nature_UndyingStrength", stats = { ward = 1 }, text = "Anyone you heal gains 2 armor until your next turn." },
			{ id = "natures_guidance", row = 2, name = "Nature's Guidance", icon = "Spell_Frost_Stun", stats = { aim = 8 }, text = "+8 aim." },
			{ id = "chain_heal", row = 3, name = "Chain Heal", grant = "t_chain_heal" } },
	},
	warrior = {
		{ name = "Arms", icon = "Ability_Rogue_Eviscerate",
			{ id = "imp_heroic", row = 1, name = "Improved Heroic Strike", icon = "Ability_Rogue_Ambush", mods = { heroic_strike = { damage = 1 } }, text = "Heroic Strike deals 1 more damage." },
			{ id = "imp_charge", row = 1, name = "Improved Charge", icon = "Ability_Warrior_Charge", mods = { charge = { cooldown = -1, damage = 1 } }, text = "Charge deals 1 more damage and is ready a turn sooner." },
			{ id = "deflection", row = 2, name = "Deflection", icon = "Ability_Parry", stats = { dodge = 12 }, text = "+12 dodge." },
			{ id = "impale", row = 2, name = "Impale", icon = "Ability_SearingArrow", stats = { aim = 5, crit = 10 }, text = "+5 aim and +10 critical chance." },
			{ id = "mortal_strike", row = 3, name = "Mortal Strike", grant = "t_mortal_strike" } },
		{ name = "Fury", icon = "Ability_Warrior_InnerRage",
			{ id = "cruelty", row = 1, name = "Cruelty", icon = "Ability_Rogue_Eviscerate", stats = { crit = 12 }, text = "+12 critical chance." },
			{ id = "blood_craze", row = 1, name = "Blood Craze", icon = "Spell_Shadow_SummonImp", stats = { regen = 1 }, text = "Recover 1 health at the start of each turn." },
			{ id = "enrage", row = 2, name = "Enrage", icon = "Spell_Shadow_UnholyFrenzy", stats = { enrages = 1 }, text = "The first time you drop to half health you fly into a rage: +2 damage and +2 movement for the rest of the battle." },
			{ id = "intercept", row = 2, name = "Improved Intercept", icon = "Ability_Rogue_Sprint", stats = { move = 1 }, mods = { charge = { range = 3 } }, text = "+1 movement, and Charge reaches 3 tiles further." },
			{ id = "bloodthirst", row = 3, name = "Bloodthirst", grant = "t_bloodthirst" } },
		{ name = "Protection", icon = "Ability_Warrior_DefensiveStance",
			{ id = "wa_toughness", row = 1, name = "Toughness", icon = "Spell_Holy_Devotion", stats = { armor = 1 }, text = "+1 armor." },
			{ id = "shield_spec", row = 1, name = "Shield Specialization", icon = "INV_Shield_06", stats = { dodge = 10 }, text = "+10 dodge." },
			{ id = "last_stand", row = 2, name = "Last Stand", icon = "Spell_Holy_AshesToAshes", stats = { hp = 3 }, text = "+3 health." },
			{ id = "defiance", row = 2, name = "Defiance", icon = "Ability_Warrior_InnerRage", mods = { taunt = { cooldown = -1, reach = 3 } }, text = "Challenging Shout reaches 3 tiles further and is ready a turn sooner." },
			{ id = "shield_slam", row = 3, name = "Shield Slam", grant = "t_shield_slam" } },
	},
	druid = {
		{ name = "Balance", icon = "Spell_Nature_StarFall",
			{ id = "imp_wrath", row = 1, name = "Improved Wrath", icon = "Spell_Nature_AbolishMagic", mods = { wrath = { damage = 1 } }, text = "Wrath deals 1 more damage." },
			{ id = "natures_reach", row = 1, name = "Nature's Reach", icon = "Spell_Nature_NatureTouchGrow", mods = { wrath = { range = 2, aim = 5 }, moonfire = { range = 2, aim = 5 }, roots = { range = 2, aim = 5 } }, text = "Wrath, Moonfire and Entangling Roots gain 5 aim and 2 tiles of range." },
			{ id = "imp_moonfire", row = 2, name = "Improved Moonfire", icon = "Spell_Nature_StarFall", mods = { moonfire = { dot = { 3, 2 } } }, text = "Moonfire burns for 2 damage a turn, three times." },
			{ id = "vengeance", row = 2, name = "Vengeance", icon = "Spell_Nature_Purge", stats = { crit = 15 }, text = "+15 critical chance." },
			{ id = "starfall", row = 3, name = "Starfall", grant = "t_starfall" } },
		{ name = "Feral Combat", icon = "Ability_Racial_BearForm",
			{ id = "claw", row = 1, name = "Ferocity", icon = "Ability_Druid_Rake", grant = "t_claw" },
			{ id = "thick_hide", row = 1, name = "Thick Hide", icon = "INV_Misc_Pelt_Bear_03", stats = { armor = 1, hp = 2 }, text = "+1 armor and +2 health." },
			{ id = "feline_swiftness", row = 2, name = "Feline Swiftness", icon = "Spell_Nature_SpiritWolf", stats = { move = 2 }, text = "+2 movement." },
			{ id = "heart_wild", row = 2, name = "Heart of the Wild", icon = "Spell_Holy_BlessingOfAgility", stats = { hp = 3, aim = 5 }, text = "+3 health and +5 aim." },
			{ id = "pounce", row = 3, name = "Pounce", grant = "t_pounce" } },
		{ name = "Restoration", icon = "Spell_Nature_HealingTouch",
			{ id = "gift_nature", row = 1, name = "Gift of Nature", icon = "Spell_Nature_ProtectionformNature", stats = { heal = 2 }, text = "Your heals restore 2 more health." },
			{ id = "imp_roots", row = 1, name = "Nature's Grasp", icon = "Spell_Nature_NaturesWrath", mods = { roots = { cooldown = -1, aim = 10 } }, text = "Entangling Roots gains 10 aim and is ready a turn sooner." },
			{ id = "imp_rejuvenation", row = 2, name = "Improved Rejuvenation", icon = "Spell_Nature_Rejuvenation", mods = { rejuvenation = { hot = { 2, 1 } } }, text = "Rejuvenation keeps healing for 1 a turn, twice." },
			{ id = "barkskin", row = 2, name = "Barkskin", icon = "Spell_Nature_StoneClawTotem", stats = { armor = 1, dodge = 5 }, text = "+1 armor and +5 dodge." },
			{ id = "tranquility", row = 3, name = "Tranquility", grant = "t_tranquility" } },
	},
	hunter = {
		{ name = "Beast Mastery", icon = "Ability_Hunter_BeastTaming",
			{ id = "endurance", row = 1, name = "Endurance Training", icon = "Spell_Nature_Reincarnation", stats = { hp = 2 }, text = "+2 health." },
			{ id = "pathfinding", row = 1, name = "Pathfinding", icon = "Ability_Mount_JungleTiger", stats = { move = 1 }, text = "+1 movement." },
			{ id = "spirit_bond", row = 2, name = "Spirit Bond", icon = "Ability_Druid_DemoralizingRoar", stats = { regen = 1 }, text = "Recover 1 health at the start of each turn." },
			{ id = "ferocity", row = 2, name = "Ferocity", icon = "INV_Misc_MonsterClaw_04", stats = { pet = 1, crit = 8 }, text = "+8 critical chance. Your wolf has 2 more health and deals 1 more damage." },
			{ id = "call_wolf", row = 3, name = "Call of the Wild", grant = "t_call_wolf" } },
		{ name = "Marksmanship", icon = "Ability_Marksmanship",
			{ id = "lethal_shots", row = 1, name = "Lethal Shots", icon = "Ability_SearingArrow", stats = { crit = 10 }, text = "+10 critical chance." },
			{ id = "hawk_eye", row = 1, name = "Hawk Eye", icon = "Ability_TownWatch", mods = { shoot = { range = 2, aim = 5 }, aimed_shot = { range = 2, aim = 5 } }, text = "Steady Shot and Aimed Shot gain 5 aim and 2 tiles of range." },
			{ id = "mortal_shots", row = 2, name = "Ranged Specialization", icon = "INV_Weapon_Rifle_06", stats = { damage = 1 }, text = "Your attacks deal 1 more damage." },
			{ id = "imp_aimed", row = 2, name = "Improved Aimed Shot", icon = "INV_Spear_07", mods = { aimed_shot = { cooldown = -1, damage = 1 } }, text = "Aimed Shot deals 1 more damage and is ready a turn sooner." },
			{ id = "kill_shot", row = 3, name = "Kill Shot", grant = "t_kill_shot" } },
		{ name = "Survival", icon = "Ability_Hunter_SwiftStrike",
			{ id = "clever_traps", row = 1, name = "Clever Traps", icon = "Spell_Nature_TimeStop", mods = { trap = { damage = 2, range = 1 } }, text = "Explosive Trap deals 2 more damage and can be set 1 tile further away." },
			{ id = "hu_deterrence", row = 1, name = "Deterrence", icon = "Ability_Whirlwind", stats = { dodge = 10 }, text = "+10 dodge." },
			{ id = "trap_mastery", row = 2, name = "Trap Mastery", icon = "Ability_Ensnare", mods = { trap = { cooldown = -2 } }, text = "Explosive Trap is ready 2 turns sooner." },
			{ id = "surefooted", row = 2, name = "Surefooted", icon = "Ability_Kick", stats = { aim = 5, hp = 2 }, text = "+5 aim and +2 health." },
			{ id = "wyvern_sting", row = 3, name = "Wyvern Sting", grant = "t_wyvern_sting" } },
	},
	mage = {
		{ name = "Arcane", icon = "Spell_Holy_MagicalSentry",
			{ id = "arcane_focus", row = 1, name = "Arcane Focus", icon = "Spell_Holy_Devotion", stats = { aim = 8 }, text = "+8 aim." },
			{ id = "imp_blink", row = 1, name = "Improved Blink", icon = "Spell_Arcane_Blink", mods = { blink = { cooldown = -1, range = 2 } }, text = "Blink reaches 2 tiles further and is ready a turn sooner." },
			{ id = "arcane_mind", row = 2, name = "Arcane Instability", icon = "Spell_Shadow_Teleport", stats = { damage = 1 }, text = "Your attacks deal 1 more damage." },
			{ id = "mage_armor", row = 2, name = "Arcane Resilience", icon = "Spell_MageArmor", stats = { armor = 1 }, text = "+1 armor." },
			{ id = "presence", row = 3, name = "Presence of Mind", grant = "t_presence" } },
		{ name = "Fire", icon = "Spell_Fire_FireBolt02",
			{ id = "imp_fire_blast", row = 1, name = "Improved Fire Blast", icon = "Spell_Fire_Fireball", mods = { fire_blast = { damage = 1, cooldown = -1 } }, text = "Fire Blast deals 1 more damage and is ready a turn sooner." },
			{ id = "imp_flamestrike", row = 1, name = "Improved Flamestrike", icon = "Spell_Fire_SelfDestruct", mods = { flamestrike = { damage = 1, cooldown = -1 } }, text = "Flamestrike deals 1 more damage and is ready a turn sooner." },
			{ id = "ignite", row = 2, name = "Ignite", icon = "Spell_Fire_Incinerate", stats = { burn = 100 }, text = "Your hits burn for 1 damage a turn, twice." },
			{ id = "critical_mass", row = 2, name = "Critical Mass", icon = "Spell_Nature_WispHeal", stats = { crit = 12 }, text = "+12 critical chance." },
			{ id = "pyroblast", row = 3, name = "Pyroblast", grant = "t_pyroblast" } },
		{ name = "Frost", icon = "Spell_Frost_FrostBolt02",
			{ id = "imp_frostbolt", row = 1, name = "Piercing Ice", icon = "Spell_Frost_Frostbolt", mods = { frostbolt = { damage = 1 } }, text = "Frostbolt deals 1 more damage." },
			{ id = "arctic_reach", row = 1, name = "Arctic Reach", icon = "Spell_Shadow_DarkRitual", mods = { frostbolt = { range = 2, aim = 5 } }, text = "Frostbolt gains 5 aim and 2 tiles of range." },
			{ id = "frost_ward", row = 2, name = "Frost Warding", icon = "Spell_Frost_FrostWard", stats = { hp = 2, dodge = 5 }, text = "+2 health and +5 dodge." },
			{ id = "shatter", row = 2, name = "Shatter", icon = "Spell_Frost_FrostShock", stats = { shatter = 1 }, text = "Your attacks on chilled or rooted enemies deal 2 more damage." },
			{ id = "frost_nova", row = 3, name = "Frost Nova", grant = "t_frost_nova" } },
	},
	rogue = {
		{ name = "Assassination", icon = "Ability_Rogue_Eviscerate",
			{ id = "malice", row = 1, name = "Malice", icon = "Ability_Racial_BloodRage", stats = { crit = 10 }, text = "+10 critical chance." },
			{ id = "ruthlessness", row = 1, name = "Ruthlessness", icon = "Ability_Druid_Disembowel", mods = { sinister_strike = { damage = 1 } }, text = "Sinister Strike deals 1 more damage." },
			{ id = "vile_poisons", row = 2, name = "Vile Poisons", icon = "Ability_Rogue_FeignDeath", stats = { burn = 100 }, text = "Your hits poison for 1 damage a turn, twice." },
			{ id = "relentless", row = 2, name = "Relentless Strikes", icon = "Ability_Warrior_DecisiveStrike", stats = { killheal = 3 }, text = "A kill heals you for 3." },
			{ id = "mutilate", row = 3, name = "Mutilate", grant = "t_mutilate" } },
		{ name = "Combat", icon = "Ability_BackStab",
			{ id = "precision", row = 1, name = "Precision", icon = "Ability_Marksmanship", stats = { aim = 8 }, text = "+8 aim." },
			{ id = "lightning_reflexes", row = 1, name = "Lightning Reflexes", icon = "Spell_Nature_Invisibilty", stats = { dodge = 10 }, text = "+10 dodge." },
			{ id = "imp_evasion", row = 2, name = "Improved Evasion", icon = "Spell_Shadow_ShadowWard", stats = { dodge = 5 }, mods = { evasion = { cooldown = -1 } }, text = "+5 dodge, and Evasion is ready a turn sooner." },
			{ id = "aggression", row = 2, name = "Aggression", icon = "Ability_Racial_Avatar", stats = { damage = 1 }, text = "Your attacks deal 1 more damage." },
			{ id = "killing_spree", row = 3, name = "Killing Spree", grant = "t_killing_spree" } },
		{ name = "Subtlety", icon = "Ability_Stealth",
			{ id = "elusiveness", row = 1, name = "Elusiveness", icon = "Spell_Magic_LesserInvisibilty", mods = { shadowstep = { cooldown = -1, range = 2 } }, text = "Shadowstep reaches 2 tiles further and is ready a turn sooner." },
			{ id = "opportunity", row = 1, name = "Serrated Knives", icon = "INV_ThrowingKnife_02", mods = { throw = { damage = 1, range = 2, dot = { 2, 1 } } }, text = "Throw deals 1 more damage, reaches 2 tiles further and bleeds for 1 damage a turn, twice." },
			{ id = "camouflage", row = 2, name = "Camouflage", icon = "Ability_Stealth", stats = { move = 1, dodge = 5 }, text = "+1 movement and +5 dodge." },
			{ id = "deadliness", row = 2, name = "Deadliness", icon = "INV_Weapon_Crossbow_11", stats = { crit = 8, aim = 5 }, text = "+8 critical chance and +5 aim." },
			{ id = "vanish", row = 3, name = "Vanish", grant = "t_vanish" } },
	},
	priest = {
		{ name = "Discipline", icon = "Spell_Holy_WordFortitude",
			{ id = "imp_shield", row = 1, name = "Improved Shield", icon = "Spell_Holy_PowerWordShield", mods = { shield = { amount = 2 } }, text = "Power Word: Shield absorbs 2 more damage." },
			{ id = "unbreakable_will", row = 1, name = "Unbreakable Will", icon = "Spell_Magic_MageArmor", stats = { hp = 2 }, text = "+2 health." },
			{ id = "soul_warding", row = 2, name = "Soul Warding", icon = "Spell_Holy_PureOfHeart", mods = { shield = { cooldown = -1, range = 2 } }, text = "Power Word: Shield reaches 2 tiles further and is ready a turn sooner." },
			{ id = "mental_agility", row = 2, name = "Mental Agility", icon = "Ability_Hibernation", stats = { move = 1, aim = 4 }, text = "+1 movement and +4 aim." },
			{ id = "infusion", row = 3, name = "Power Infusion", grant = "t_infusion" } },
		{ name = "Holy", icon = "Spell_Holy_HolyBolt",
			{ id = "spiritual_healing", row = 1, name = "Spiritual Healing", icon = "Spell_Nature_MoonGlow", stats = { heal = 2 }, text = "Your heals restore 2 more health." },
			{ id = "searing_light", row = 1, name = "Searing Light", icon = "Spell_Holy_SearingLightPriest", mods = { smite = { damage = 1 } }, text = "Smite deals 1 more damage." },
			{ id = "inspiration", row = 2, name = "Inspiration", icon = "INV_Shield_06", stats = { ward = 1 }, text = "Anyone you heal gains 2 armor until your next turn." },
			{ id = "imp_heal", row = 2, name = "Improved Healing", icon = "Spell_Holy_Heal02", mods = { heal = { cooldown = -1, range = 2 } }, text = "Flash Heal is ready a turn sooner and reaches 2 tiles further." },
			{ id = "holy_nova", row = 3, name = "Holy Nova", grant = "t_holy_nova" } },
		{ name = "Shadow", icon = "Spell_Shadow_ShadowWordPain",
			{ id = "shadow_focus", row = 1, name = "Shadow Focus", icon = "Spell_Shadow_BurningSpirit", stats = { aim = 8 }, text = "+8 aim." },
			{ id = "darkness", row = 1, name = "Darkness", icon = "Spell_Shadow_Twilight", stats = { crit = 10 }, text = "+10 critical chance." },
			{ id = "sw_pain", row = 2, name = "Shadow Word: Pain", icon = "Spell_Shadow_ShadowWordPain", mods = { smite = { dot = { 3, 1 } } }, text = "Smite also leaves the target in pain: 1 damage a turn, 3 times." },
			{ id = "vampiric", row = 2, name = "Vampiric Embrace", icon = "Spell_Shadow_UnsummonBuilding", stats = { siphon = 1 }, mods = { smite = { leech = 0.25 } }, text = "Smite heals you for a quarter of the damage it deals, and your damage over time heals you for 1 each time it hurts." },
			{ id = "mind_control", row = 3, name = "Mind Control", grant = "t_mind_control" } },
	},
	paladin = {
		{ name = "Holy", icon = "Spell_Holy_HolyBolt",
			{ id = "healing_light", row = 1, name = "Healing Light", icon = "Spell_Holy_HolyBolt", stats = { heal = 2 }, text = "Your heals restore 2 more health." },
			{ id = "illumination", row = 1, name = "Illumination", icon = "Spell_Holy_GreaterHeal", mods = { holy_light = { cooldown = -1, range = 2 } }, text = "Holy Light reaches 2 tiles further and is ready a turn sooner." },
			{ id = "spiritual_focus", row = 2, name = "Spiritual Focus", icon = "Spell_Arcane_Blink", stats = { hp = 1, move = 1 }, text = "+1 health and +1 movement." },
			{ id = "devotion", row = 2, name = "Devotion", icon = "Spell_Holy_DevotionAura", stats = { ward = 1 }, text = "Anyone you heal gains 2 armor until your next turn." },
			{ id = "lay_hands", row = 3, name = "Lay on Hands", grant = "t_lay_hands" } },
		{ name = "Protection", icon = "Spell_Holy_DevotionAura",
			{ id = "pa_toughness", row = 1, name = "Toughness", icon = "Spell_Holy_Devotion", stats = { armor = 1 }, text = "+1 armor." },
			{ id = "redoubt", row = 1, name = "Redoubt", icon = "Ability_Defend", stats = { dodge = 10 }, text = "+10 dodge." },
			{ id = "imp_hammer", row = 2, name = "Improved Hammer of Justice", icon = "Spell_Holy_SealOfMight", mods = { hammer = { cooldown = -1, aim = 10 } }, text = "Hammer of Justice gains 10 aim and is ready a turn sooner." },
			{ id = "sacred_duty", row = 2, name = "Sacred Duty", icon = "Spell_Holy_DivineIntervention", stats = { hp = 4 }, text = "+4 health." },
			{ id = "protection", row = 3, name = "Blessing of Protection", grant = "t_protection" } },
		{ name = "Retribution", icon = "Spell_Holy_AuraOfLight",
			{ id = "benediction", row = 1, name = "Improved Holy Strike", icon = "Spell_Holy_HolySmite", mods = { crusader_strike = { damage = 1 } }, text = "Holy Strike deals 1 more damage." },
			{ id = "conviction", row = 1, name = "Conviction", icon = "Spell_Holy_RetributionAura", stats = { crit = 12 }, text = "+12 critical chance." },
			{ id = "pursuit", row = 2, name = "Pursuit of Justice", icon = "Spell_Holy_PersuitofJustice", stats = { move = 2 }, text = "+2 movement." },
			{ id = "vindication", row = 2, name = "Vindication", icon = "Spell_Holy_Vindication", mods = { crusader_strike = { daze = 1 } }, text = "Holy Strike dazes: -20 aim on the target's next turn." },
			{ id = "divine_storm", row = 3, name = "Divine Storm", grant = "t_divine_storm" } },
	},
	warlock = {
		{ name = "Affliction", icon = "Spell_Shadow_DeathCoil",
			{ id = "imp_corruption", row = 1, name = "Improved Corruption", icon = "Spell_Shadow_AbominationExplosion", mods = { corruption = { dot = { 3, 3 } } }, text = "Corruption rots for 3 damage a turn." },
			{ id = "suppression", row = 1, name = "Suppression", icon = "Spell_Shadow_UnsummonBuilding", stats = { aim = 8 }, text = "+8 aim." },
			{ id = "siphon_life", row = 2, name = "Siphon Life", icon = "Spell_Shadow_Requiem", stats = { siphon = 1 }, text = "Whenever your damage over time hurts an enemy, you recover 1 health." },
			{ id = "grim_reach", row = 2, name = "Grim Reach", icon = "Spell_Shadow_CallofBone", mods = { corruption = { range = 2 }, shadow_bolt = { range = 2, aim = 4 } }, text = "Corruption and Shadow Bolt reach 2 tiles further, and Shadow Bolt gains 4 aim." },
			{ id = "seed", row = 3, name = "Seed of Corruption", grant = "t_seed" } },
		{ name = "Demonology", icon = "Spell_Shadow_Metamorphosis",
			{ id = "demonic_embrace", row = 1, name = "Demonic Embrace", icon = "Spell_Shadow_Metamorphosis", stats = { hp = 2 }, text = "+2 health." },
			{ id = "fel_armor", row = 1, name = "Demon Armor", icon = "Spell_Shadow_RagingScream", stats = { armor = 1 }, text = "+1 armor." },
			{ id = "fel_vitality", row = 2, name = "Fel Vitality", icon = "Spell_Shadow_LifeDrain", stats = { regen = 1 }, text = "Recover 1 health at the start of each turn." },
			{ id = "unholy_power", row = 2, name = "Unholy Power", icon = "Spell_Shadow_ShadowWordDominate", stats = { pet = 1, aim = 5 }, text = "+5 aim. Your voidwalker has 2 more health and deals 1 more damage." },
			{ id = "voidwalker", row = 3, name = "Summon Voidwalker", grant = "t_voidwalker" } },
		{ name = "Destruction", icon = "Spell_Shadow_RainOfFire",
			{ id = "imp_shadow_bolt", row = 1, name = "Improved Shadow Bolt", icon = "Spell_Shadow_ShadowBolt", mods = { shadow_bolt = { damage = 1 } }, text = "Shadow Bolt deals 1 more damage." },
			{ id = "aftermath", row = 1, name = "Aftermath", icon = "Spell_Fire_Fire", mods = { rain_of_fire = { damage = 1, cooldown = -1 } }, text = "Rain of Fire deals 1 more damage and is ready a turn sooner." },
			{ id = "ruin", row = 2, name = "Ruin", icon = "Spell_Shadow_ShadowWordPain", stats = { crit = 15 }, text = "+15 critical chance." },
			{ id = "emberstorm", row = 2, name = "Emberstorm", icon = "Spell_Fire_SelfDestruct", stats = { burn = 100 }, text = "Your hits burn for 1 damage a turn, twice." },
			{ id = "chaos_bolt", row = 3, name = "Chaos Bolt", grant = "t_chaos_bolt" } },
	},
}

---------------------------------------------------------------- companions
Data.fighters.wolf = {
	title = "Wolf", hp = 6, armor = 0, aim = 72, crit = 10, dodge = 10, move = 8, pet = true,
	basic = "pet_bite", abilities = { "pet_bite", "overwatch", "hunker" }, display = 447,
}
Data.fighters.voidwalker = {
	title = "Voidwalker", hp = 9, armor = 0, aim = 68, crit = 0, dodge = 0, move = 5, pet = true,
	basic = "pet_torment", abilities = { "pet_torment", "taunt", "overwatch", "hunker" }, display = 1132,
}
Data.abilities.pet_bite = {
	id = "pet_bite", name = "Bite", icon = "Ability_Druid_FerociousBite", kind = "attack", melee = true, aim = 15, range = 1,
	damage = { 3, 4 }, cost = 1, ends = true, anim = "unarmed", text = "A savage bite. Ignores cover.",
}
Data.abilities.pet_torment = {
	id = "pet_torment", name = "Torment", icon = "Spell_Shadow_GatherShadows", kind = "attack", melee = true, aim = 15, range = 1,
	damage = { 2, 4 }, cost = 1, ends = true, anim = "unarmed", daze = 1, text = "Ignores cover. A hit dazes: -20 aim next turn.",
}
