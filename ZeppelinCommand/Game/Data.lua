-- Content: abilities, fighters, props and the map. Tuning lives here.
local _, ZC = ...
local Data = {}
ZC.Data = Data

---------------------------------------------------------------- aim curves
-- { tiles, aim modifier }. Each weapon and spell has its own shape.
local BOW      = { { 1, -35 }, { 3, -15 }, { 5, 0 }, { 8, 12 }, { 12, 5 } }
local SNIPE    = { { 1, -50 }, { 4, -25 }, { 7, 5 }, { 10, 20 }, { 14, 15 } }
local BOLT     = { { 1, 0 }, { 3, 12 }, { 6, 8 }, { 8, -10 }, { 11, -35 } }
local BLAST    = { { 1, 30 }, { 2, 25 }, { 4, 5 }, { 6, -30 } }
local HOLY     = { { 1, 5 }, { 5, 5 }, { 7, -5 }, { 9, -20 } }
local THROWN   = { { 1, 10 }, { 3, 12 }, { 5, 0 }, { 8, -25 } }
local SHADOW   = { { 1, -10 }, { 4, 8 }, { 7, 4 }, { 10, -20 } }

---------------------------------------------------------------- abilities
-- cost: action points needed. ends: using it ends the turn.
-- objectDamage: harm done to cover. anim: key into ZC.Units.ANIM.
Data.abilities = {
	heroic_strike = {
		name = "Heroic Strike", icon = "Ability_Rogue_Ambush", kind = "attack", melee = true, aim = 15,
		range = 1, damage = { 4, 6 }, cost = 1, ends = true, anim = "melee",
		text = "A heavy melee blow. Ignores cover.",
	},
	charge = {
		name = "Charge", icon = "Ability_Warrior_Charge", kind = "charge", melee = true, aim = 15,
		range = 9, damage = { 2, 4 }, cost = 1, ends = true, cooldown = 3, anim = "melee", daze = 1,
		text = "Rush a visible enemy and strike. A hit dazes them: -20 aim.",
	},
	taunt = {
		name = "Challenging Shout", icon = "Ability_BullRush", kind = "self", reach = 6, cost = 1, cooldown = 3, anim = "roar",
		text = "Enemies within 6 tiles must attack you next turn. You gain 2 armor until then. Does not end your turn.",
	},
	shoot = {
		name = "Steady Shot", icon = "Ability_Marksmanship", kind = "attack", range = 12, curve = BOW,
		damage = { 3, 5 }, cost = 1, ends = true, anim = "bow", bolt = "arrow",
		text = "A bow shot. Clumsy up close, reliable at mid to long range.",
	},
	aimed_shot = {
		name = "Aimed Shot", icon = "INV_Spear_07", kind = "attack", range = 14, curve = SNIPE, crit = 25,
		damage = { 5, 7 }, cost = 2, ends = true, cooldown = 2, anim = "bow", bolt = "arrow",
		text = "Needs both actions. Excellent at long range, poor up close.",
	},
	trap = {
		name = "Explosive Trap", icon = "Spell_Fire_SelfDestruct", kind = "trap", range = 5, radius = 1,
		damage = { 3, 4 }, objectDamage = 6, cost = 1, cooldown = 4, anim = "cast", ignite = 2,
		text = "Hide a trap on an empty tile up to 5 tiles away. It bursts when an enemy steps on it. Does not end your turn.",
	},
	frostbolt = {
		name = "Frostbolt", icon = "Spell_Frost_FrostBolt02", kind = "attack", range = 10, curve = BOLT,
		damage = { 3, 5 }, cost = 1, ends = true, anim = "cast", bolt = "frost", chill = 1,
		text = "Best at 3 to 6 tiles. A hit chills: -3 movement next turn.",
	},
	fire_blast = {
		name = "Fire Blast", icon = "Spell_Fire_Fireball", kind = "attack", range = 6, curve = BLAST, crit = 10,
		damage = { 4, 6 }, cost = 1, ends = true, cooldown = 2, anim = "cast", bolt = "fire",
		text = "Devastating point blank, hopeless at a distance.",
	},
	flamestrike = {
		name = "Flamestrike", icon = "Spell_Fire_SelfDestruct", kind = "aoe", range = 8, radius = 1,
		damage = { 2, 4 }, objectDamage = 6, cost = 1, ends = true, cooldown = 4, anim = "omni", ignite = 3,
		text = "Never misses. Hits everyone in the area, wrecks cover and leaves the ground burning.",
	},
	blink = {
		name = "Blink", icon = "Spell_Arcane_Blink", kind = "blink", range = 6, cost = 1, cooldown = 3, anim = "omni",
		text = "Teleport to a tile you can see, ignoring terrain and reaction shots.",
	},
	smite = {
		name = "Smite", icon = "Spell_Holy_HolySmite", kind = "attack", range = 9, curve = HOLY,
		damage = { 2, 4 }, cost = 1, ends = true, anim = "cast", bolt = "holy",
		text = "Steady at most ranges, weak at the far edge.",
	},
	heal = {
		name = "Flash Heal", icon = "Spell_Holy_FlashHeal", kind = "heal", range = 7, damage = { 4, 6 },
		cost = 1, ends = true, cooldown = 1, anim = "omni", bolt = "holy",
		text = "Restore health to an ally in sight, or to yourself.",
	},
	shield = {
		name = "Power Word: Shield", icon = "Spell_Holy_PowerWordShield", kind = "shield", range = 7, amount = 4,
		cost = 1, cooldown = 3, anim = "omni",
		text = "Absorb the next 4 damage on an ally. Does not end your turn.",
	},
	-- Paladin
	crusader_strike = {
		name = "Holy Strike", icon = "Spell_Holy_HolySmite", kind = "attack", melee = true, aim = 15,
		range = 1, damage = { 3, 5 }, cost = 1, ends = true, anim = "melee",
		text = "A blessed melee blow. Ignores cover.",
	},
	hammer = {
		name = "Hammer of Justice", icon = "Spell_Holy_SealOfMight", kind = "attack", range = 5, curve = THROWN, aim = 10,
		damage = { 1, 2 }, cost = 1, ends = true, cooldown = 4, anim = "cast", bolt = "holy", stun = 1,
		text = "A hit stuns: the target loses its next turn.",
	},
	holy_light = {
		name = "Holy Light", icon = "Spell_Holy_HolyBolt", kind = "heal", range = 5, damage = { 3, 5 },
		cost = 1, ends = true, cooldown = 2, anim = "omni", bolt = "holy",
		text = "Restore health to an ally in sight, or to yourself.",
	},
	-- Rogue
	sinister_strike = {
		name = "Sinister Strike", icon = "Spell_Shadow_RitualOfSacrifice", kind = "attack", melee = true, aim = 15,
		range = 1, damage = { 3, 5 }, cost = 1, ends = true, anim = "melee", crit = 15,
		text = "A quick, vicious stab. Ignores cover and often crits.",
	},
	throw = {
		name = "Throw", icon = "INV_ThrowingKnife_02", kind = "attack", range = 7, curve = THROWN, damage = { 2, 3 },
		cost = 1, ends = true, anim = "melee", bolt = "arrow",
		text = "A thrown knife. Good within 4 tiles.",
	},
	shadowstep = {
		name = "Shadowstep", icon = "Ability_Rogue_Sprint", kind = "blink", range = 7, cost = 1, cooldown = 3, anim = "omni",
		text = "Vanish and reappear on a tile you can see, without drawing reaction shots.",
	},
	evasion = {
		name = "Evasion", icon = "Spell_Shadow_ShadowWard", kind = "self", cost = 1, cooldown = 3, anim = "roar",
		text = "+30 dodge until your next turn. Does not end your turn.",
	},
	-- Shaman
	lightning_bolt = {
		name = "Lightning Bolt", icon = "Spell_Nature_Lightning", kind = "attack", range = 11, curve = SHADOW,
		damage = { 3, 5 }, cost = 1, ends = true, anim = "cast", bolt = "shock",
		text = "Best at 4 to 7 tiles.",
	},
	earth_shock = {
		name = "Earth Shock", icon = "Spell_Nature_EarthShock", kind = "attack", range = 5, curve = BLAST,
		damage = { 3, 5 }, cost = 1, ends = true, cooldown = 2, anim = "cast", bolt = "nature", daze = 1,
		text = "Strong up close. A hit dazes: -20 aim next turn.",
	},
	healing_wave = {
		name = "Healing Wave", icon = "Spell_Nature_MagicImmunity", kind = "heal", range = 7, damage = { 4, 5 },
		cost = 1, ends = true, cooldown = 2, anim = "omni", bolt = "nature",
		text = "Restore health to an ally in sight, or to yourself.",
	},
	-- Warlock
	shadow_bolt = {
		name = "Shadow Bolt", icon = "Spell_Shadow_ShadowBolt", kind = "attack", range = 10, curve = SHADOW,
		damage = { 3, 5 }, cost = 1, ends = true, anim = "cast", bolt = "shadow",
		text = "Best at 4 to 7 tiles, weak point blank.",
	},
	corruption = {
		name = "Corruption", icon = "Spell_Shadow_AbominationExplosion", kind = "attack", range = 9, curve = HOLY, aim = 15,
		damage = { 1, 1 }, cost = 1, ends = true, cooldown = 1, anim = "cast", bolt = "shadow", dot = { 3, 2 },
		text = "Rarely misses. The target rots for 2 damage a turn, 3 times. Ignores armor.",
	},
	rain_of_fire = {
		name = "Rain of Fire", icon = "Spell_Shadow_RainOfFire", kind = "aoe", range = 8, radius = 1,
		damage = { 1, 3 }, objectDamage = 4, cost = 1, ends = true, cooldown = 4, anim = "omni", ignite = 3,
		text = "Never misses. Scorches everyone in the area and leaves the ground burning.",
	},
	-- Druid
	wrath = {
		name = "Wrath", icon = "Spell_Nature_AbolishMagic", kind = "attack", range = 9, curve = BOLT,
		damage = { 3, 4 }, cost = 1, ends = true, anim = "cast", bolt = "nature",
		text = "Best at 3 to 6 tiles.",
	},
	moonfire = {
		name = "Moonfire", icon = "Spell_Nature_StarFall", kind = "attack", range = 12, curve = { { 1, 10 }, { 12, 10 } },
		damage = { 1, 2 }, cost = 1, ends = true, cooldown = 2, anim = "cast", bolt = "frost", dot = { 2, 1 },
		text = "Equally accurate at any range. Burns for 1 more damage a turn, twice.",
	},
	roots = {
		name = "Entangling Roots", icon = "Spell_Nature_StrangleVines", kind = "attack", range = 9, curve = HOLY, aim = 10,
		damage = { 1, 2 }, cost = 1, ends = true, cooldown = 3, anim = "cast", bolt = "nature", root = 1,
		text = "A hit holds the target in place for its next turn.",
	},
	rejuvenation = {
		name = "Rejuvenation", icon = "Spell_Nature_Rejuvenation", kind = "heal", range = 8, damage = { 3, 4 },
		cost = 1, ends = true, cooldown = 1, anim = "omni", bolt = "nature",
		text = "Restore health to an ally in sight, or to yourself.",
	},
	overwatch = {
		name = "Overwatch", icon = "Ability_Hunter_SniperShot", kind = "self", cost = 1, ends = true,
		text = "Attack the first enemy that moves in your sight, at -15 aim.",
	},
	hunker = {
		name = "Hunker Down", icon = "Ability_Warrior_DefensiveStance", kind = "self", cost = 1, ends = true,
		text = "Cover protects you for 20 more, and you can't be critically hit, until your next turn.",
	},
	-- Enemies
	axe_throw = {
		name = "Throw Axe", icon = "INV_Axe_03", kind = "attack", range = 8, curve = THROWN, damage = { 2, 4 },
		cost = 1, ends = true, anim = "melee", bolt = "axe",
	},
	troll_bow = {
		name = "Shoot", icon = "INV_Weapon_Bow_02", kind = "attack", range = 12, curve = BOW, damage = { 3, 4 },
		cost = 1, ends = true, anim = "bow", bolt = "arrow",
	},
	frenzy_strike = {
		name = "Frenzied Strike", icon = "Ability_Warrior_Cleave", kind = "attack", melee = true, aim = 10,
		range = 1, damage = { 3, 5 }, cost = 1, ends = true, anim = "melee",
	},
	hex_bolt = {
		name = "Hex Bolt", icon = "Spell_Shadow_ShadowBolt", kind = "attack", range = 9, curve = SHADOW,
		damage = { 2, 4 }, cost = 1, ends = true, anim = "cast", bolt = "shadow",
	},
	mend = {
		name = "Voodoo Mending", icon = "Spell_Nature_HealingWaveLesser", kind = "heal", range = 7,
		damage = { 3, 4 }, cost = 1, ends = true, cooldown = 2, anim = "omni", bolt = "nature",
	},
	maul = {
		name = "Maul", icon = "Ability_Druid_Maul", kind = "attack", melee = true, aim = 5, range = 1,
		damage = { 3, 5 }, cost = 1, ends = true, anim = "unarmed",
	},
	claw = {
		name = "Rend", icon = "Ability_Druid_Rake", kind = "attack", melee = true, aim = 10, range = 1,
		damage = { 2, 4 }, cost = 1, ends = true, anim = "unarmed",
	},
	rock_throw = {
		name = "Hurl Stone", icon = "INV_Stone_06", kind = "attack", range = 8, curve = THROWN, damage = { 2, 4 },
		cost = 1, ends = true, anim = "unarmed", bolt = "stone",
	},
	storm_bolt = {
		name = "Lightning Bolt", icon = "Spell_Nature_Lightning", kind = "attack", range = 9, curve = SHADOW,
		damage = { 2, 4 }, cost = 1, ends = true, anim = "cast", bolt = "shock",
	},
	grave_chill = {
		name = "Grave Chill", icon = "Spell_Frost_FrostBolt02", kind = "attack", range = 9, curve = BOLT,
		damage = { 2, 4 }, cost = 1, ends = true, anim = "cast", bolt = "frost", chill = 1,
	},
}
for id, ability in pairs(Data.abilities) do ability.id = id end

---------------------------------------------------------------- fighters
-- display: creature display IDs (existing NPCs) for the 3D model.
Data.fighters = {
	warrior = {
		class = "WARRIOR", title = "Warrior", hp = 12, armor = 1, aim = 75, crit = 10, dodge = 0, move = 6,
		basic = "heroic_strike", abilities = { "heroic_strike", "charge", "taunt", "overwatch", "hunker" },
		Alliance = { name = "Brannoc", display = 3167 }, Horde = { name = "Gorrak", display = 4259 },
	},
	hunter = {
		class = "HUNTER", title = "Hunter", hp = 9, armor = 0, aim = 72, crit = 10, dodge = 5, move = 6,
		basic = "shoot", abilities = { "shoot", "aimed_shot", "trap", "overwatch", "hunker" },
		Alliance = { name = "Lyrien", display = 2306 }, Horde = { name = "Zulmak", display = 1373 },
	},
	mage = {
		class = "MAGE", title = "Mage", hp = 7, armor = 0, aim = 72, crit = 10, dodge = 0, move = 5,
		basic = "frostbolt",
		abilities = { "frostbolt", "fire_blast", "flamestrike", "blink", "overwatch", "hunker" },
		Alliance = { name = "Elspeth", display = 2970 }, Horde = { name = "Morvane", display = 2134 },
	},
	priest = {
		class = "PRIEST", title = "Priest", hp = 8, armor = 0, aim = 70, crit = 5, dodge = 0, move = 5,
		basic = "smite", abilities = { "smite", "heal", "shield", "overwatch", "hunker" },
		Alliance = { name = "Maribel", display = 1495 }, Horde = { name = "Tazjin", display = 4711 },
	},
	paladin = {
		class = "PALADIN", title = "Paladin", hp = 11, armor = 1, aim = 72, crit = 5, dodge = 0, move = 5,
		basic = "crusader_strike", abilities = { "crusader_strike", "hammer", "holy_light", "overwatch", "hunker" },
	},
	rogue = {
		class = "ROGUE", title = "Rogue", hp = 9, armor = 0, aim = 75, crit = 15, dodge = 10, move = 7,
		basic = "sinister_strike",
		abilities = { "sinister_strike", "throw", "shadowstep", "evasion", "overwatch", "hunker" },
	},
	shaman = {
		class = "SHAMAN", title = "Shaman", hp = 9, armor = 0, aim = 70, crit = 5, dodge = 0, move = 5,
		basic = "lightning_bolt", abilities = { "lightning_bolt", "earth_shock", "healing_wave", "overwatch", "hunker" },
	},
	warlock = {
		class = "WARLOCK", title = "Warlock", hp = 8, armor = 0, aim = 70, crit = 5, dodge = 0, move = 5,
		basic = "shadow_bolt", abilities = { "shadow_bolt", "corruption", "rain_of_fire", "overwatch", "hunker" },
	},
	druid = {
		class = "DRUID", title = "Druid", hp = 9, armor = 0, aim = 70, crit = 5, dodge = 5, move = 6,
		basic = "wrath", abilities = { "wrath", "moonfire", "roots", "rejuvenation", "overwatch", "hunker" },
	},

	-- Enemies. The tribe's or army's name goes in front of the title.
	axe_thrower = {
		title = "Axe Thrower", hp = 7, armor = 0, aim = 65, crit = 5, dodge = 0, move = 5,
		basic = "axe_throw", abilities = { "axe_throw" }, display = 4572, style = "ranged",
	},
	headhunter = {
		title = "Headhunter", hp = 6, armor = 0, aim = 65, crit = 10, dodge = 5, move = 5,
		basic = "troll_bow", abilities = { "troll_bow" }, display = 4574, style = "ranged",
	},
	berserker = {
		title = "Berserker", hp = 9, armor = 0, aim = 65, crit = 10, dodge = 5, move = 6,
		basic = "frenzy_strike", abilities = { "frenzy_strike" }, display = 4579, style = "melee", enrages = true,
	},
	witch_doctor = {
		title = "Witch Doctor", hp = 7, armor = 0, aim = 65, crit = 5, dodge = 0, move = 5,
		basic = "hex_bolt", abilities = { "hex_bolt", "mend" }, display = 4581, style = "ranged", healer = true,
	},
	furbolg_warrior = {
		title = "Warrior", hp = 11, armor = 0, aim = 63, crit = 5, dodge = 0, move = 5,
		basic = "maul", abilities = { "maul" }, display = 2000, style = "melee",
	},
	furbolg_avenger = {
		title = "Avenger", hp = 10, armor = 1, aim = 64, crit = 10, dodge = 0, move = 5,
		basic = "maul", abilities = { "maul" }, display = 2003, style = "melee", enrages = true,
	},
	furbolg_pathfinder = {
		title = "Pathfinder", hp = 8, armor = 0, aim = 64, crit = 5, dodge = 0, move = 5,
		basic = "rock_throw", abilities = { "rock_throw" }, display = 2000, style = "ranged",
	},
	furbolg_shaman = {
		title = "Shaman", hp = 8, armor = 0, aim = 65, crit = 5, dodge = 0, move = 5,
		basic = "storm_bolt", abilities = { "storm_bolt", "mend" }, display = 6746, style = "ranged", healer = true,
	},
	ghoul = {
		title = "Ghoul", hp = 8, armor = 0, aim = 70, crit = 5, dodge = 5, move = 8,
		basic = "claw", abilities = { "claw" }, display = 570, style = "melee",
	},
	skeleton = {
		title = "Flayer", hp = 9, armor = 1, aim = 62, crit = 5, dodge = 0, move = 5,
		basic = "frenzy_strike", abilities = { "frenzy_strike" }, display = 733, style = "melee",
	},
	bone_mage = {
		title = "Sorcerer", hp = 7, armor = 0, aim = 66, crit = 5, dodge = 0, move = 5,
		basic = "grave_chill", abilities = { "grave_chill" }, display = 11403, style = "ranged",
	},
	acolyte = {
		title = "Acolyte", hp = 8, armor = 0, aim = 64, crit = 5, dodge = 0, move = 5,
		basic = "hex_bolt", abilities = { "hex_bolt", "mend" }, display = 9790, style = "ranged", healer = true,
	},
}

Data.squad = { "warrior", "hunter", "mage", "priest" }

---------------------------------------------------------------- props
-- breaks: what is left when it is broken; that can be broken too. Everything here can be attacked, burned or blown up.
Data.objects = {
	crate  = { name = "Supply crate", cover = 1, hp = 4, wood = true },
	barrel = { name = "Barrel", cover = 1, hp = 3, wood = true },
	keg    = { name = "Powder keg", cover = 1, hp = 1, wood = true, explodes = { radius = 1, damage = { 4, 5 } } },
	rubble = { name = "Broken stonework", cover = 1, hp = 5 },
	log    = { name = "Fallen log", cover = 1, hp = 4, wood = true },
	bush   = { name = "Thick bush", cover = 1, hp = 2, wood = true },
	fence  = { name = "Fence", cover = 1, hp = 3, wood = true },
	grave  = { name = "Gravestone", cover = 1, hp = 4 },
	bones  = { name = "Old bones", cover = 1, hp = 3 },
	cactus = { name = "Cactus", cover = 1, hp = 3 },
	tent   = { name = "Hide tent", cover = 2, hp = 4, wood = true },
	tree   = { name = "Tree", cover = 2, hp = 6, wood = true, breaks = "log" },
	crystal = { name = "Crystal", cover = 2, hp = 5 },
	rock   = { name = "Boulder", cover = 2, hp = 8, breaks = "rubble" },
	pillar = { name = "Broken pillar", cover = 2, hp = 6, breaks = "rubble" },
	ruin   = { name = "Ruined wall", cover = 2, hp = 8, breaks = "rubble" },
	brick  = { name = "Stone wall", cover = 2, hp = 8, breaks = "rubble" },
}

---------------------------------------------------------------- map
-- Rows run from the far edge (highest y) to the near edge (y = 1).
Data.maps = {
	ruins = {
		name = "Overgrown Ruins", zone = "Stranglethorn Vale",
		heights = {
			"00000001122222",
			"00000001122222",
			"00000001122222",
			"00000001111111",
			"00000001111111",
			"00000000000000",
			"01110000000000",
			"01110000000000",
			"01110000000110",
			"00000000000110",
			"00000000000000",
			"00000000000000",
		},
		-- C crate, K keg, R rubble, S ruin, T palm, w water, , dirt
		props = {
			"T..T....S....S",
			"......R......S",
			".C.K...R.S..R.",
			"..,..T..S...K.",
			"T.,R.....R.R..",
			"..,C.,.ww..R.T",
			"R.,,,.www.,...",
			".R.K,.ww.,,C..",
			"....C,,,,,R...",
			"C...,S..R....C",
			"..,R.,.C...T..",
			"..,,,.T.......",
		},
		squad = { { 2, 2 }, { 2, 1 }, { 1, 1 }, { 1, 2 }, { 3, 1 } },
		-- Where enemies start. Each pod wakes together when spotted.
		pods = {
			{ { 8, 9 }, { 7, 10 }, { 10, 7 } },
			{ { 12, 11 }, { 11, 10 }, { 12, 9 } },
		},
	},
	hollow = {
		name = "The Hollow",
		heights = {
			"22221100000000",
			"22221100000000",
			"22211000001111",
			"11110000001111",
			"11100000001111",
			"00000000000110",
			"00000000000000",
			"00000111000000",
			"00000111000000",
			"00000110000000",
			"00000000000000",
			"00000000000000",
		},
		props = {
			"T.R..T...T...T",
			"....R...,....R",
			"R..C...,,.R...",
			"..R...T,..C..T",
			"T....,,,.....R",
			"..C.R,..T.....",
			".....,....C.T.",
			"T.S,,.R.......",
			"...,......R..C",
			".C.,.R..K...T.",
			"..,,...C......",
			"..,..T....R...",
		},
		squad = { { 2, 2 }, { 1, 1 }, { 2, 1 }, { 1, 2 }, { 3, 1 } },
		pods = {
			{ { 4, 11 }, { 3, 11 }, { 5, 10 } },
			{ { 12, 9 }, { 13, 10 }, { 11, 8 } },
		},
	},
	graves = {
		name = "The Burial Ground",
		heights = {
			"00000000000000",
			"00000111110000",
			"00000122210000",
			"00000122210000",
			"00000111110000",
			"00000000000000",
			"00000000000000",
			"11000000000011",
			"11000000000011",
			"00000000000000",
			"00000000000000",
			"00000000000000",
		},
		props = {
			"T...R...R...T.",
			"...R.......R..",
			".T...R...S....",
			"...C.S.....C..",
			"R......,...R.T",
			"...R...,..R...",
			"T....,,,,..C..",
			"..R..,K.,R....",
			"....R,..,...R.",
			".T...,.R,.S...",
			"...C.,,,....T.",
			"..T.....R.....",
		},
		squad = { { 2, 2 }, { 1, 1 }, { 2, 1 }, { 1, 2 }, { 3, 2 } },
		pods = {
			{ { 7, 9 }, { 9, 8 }, { 5, 11 } },
			{ { 8, 10 }, { 12, 10 }, { 11, 9 } },
		},
	},
}

---------------------------------------------------------------- lands
-- Ground textures, tree and tints per kind of country.
Data.biomes = {
	jungle = { grass = "grass", tree = "palm", water = { 1, 1, 1 }, rock = { 0.72, 0.78, 0.66 }, glass = { 0.5, 1, 0.7 } },
	forest = { grass = "grass", tree = "pine", water = { 1, 1, 1 }, rock = { 0.75, 0.76, 0.74 }, glass = { 0.6, 0.8, 1 } },
	fel    = { grass = "felgrass", tree = "deadtree", water = { 0.6, 1, 0.3 }, rock = { 0.6, 0.66, 0.5 }, leaf = { 1, 0.9, 0.5 }, glass = { 0.55, 1, 0.25 } },
	snow   = { grass = "snow", tree = "pine", water = { 0.9, 0.95, 1 }, rock = { 0.88, 0.94, 1.05 }, leaf = { 0.75, 0.9, 0.95 }, glass = { 0.55, 0.85, 1 } },
	blight = { grass = "blight", tree = "deadtree", water = { 0.9, 0.75, 0.35 }, rock = { 0.72, 0.62, 0.48 }, leaf = { 1.1, 0.75, 0.45 }, glass = { 1, 0.7, 0.3 } },
	desert = { grass = "sand", tree = "palm", water = { 1, 1, 1 }, rock = { 0.95, 0.76, 0.52 }, glass = { 1, 0.85, 0.5 } },
}

Data.foes = {
	trolls = {
		plural = "trolls",
		order = { "axe_thrower", "berserker", "witch_doctor", "headhunter", "axe_thrower", "berserker" },
	},
	furbolgs = {
		plural = "furbolgs",
		order = { "furbolg_pathfinder", "furbolg_warrior", "furbolg_shaman", "furbolg_avenger", "furbolg_pathfinder", "furbolg_warrior" },
	},
	undead = {
		plural = "undead",
		order = { "ghoul", "bone_mage", "skeleton", "acolyte", "ghoul", "bone_mage" },
	},
}

-- mapID: the zone's map in the client. x, y: its rough place on the map of Azeroth, if the client won't say.
Data.zones = {
	{ zone = "Stranglethorn Vale", mapID = 1434, x = 0.83, y = 0.80, foes = "trolls", tribe = "Gurubashi", biome = "jungle",
		titles = { "War drums in the jungle", "Raiders on the coast road", "A blood ritual at the ruins" } },
	{ zone = "The Hinterlands", mapID = 1425, x = 0.89, y = 0.37, foes = "trolls", tribe = "Vilebranch", biome = "forest",
		titles = { "Vilebranch on the warpath", "Travelers taken at the pass" } },
	{ zone = "Tanaris", mapID = 1446, x = 0.28, y = 0.81, foes = "trolls", tribe = "Sandfury", biome = "desert",
		titles = { "Sandfury raid the caravans", "Bones in the dunes" } },
	{ zone = "Felwood", mapID = 1448, x = 0.20, y = 0.29, foes = "furbolgs", tribe = "Deadwood", biome = "fel",
		titles = { "Crazed furbolg pack", "Corruption spreads from the grove" } },
	{ zone = "Ashenvale", mapID = 1440, x = 0.18, y = 0.37, foes = "furbolgs", tribe = "Foulweald", biome = "forest",
		titles = { "Foulweald ambush", "Totems on the road" } },
	{ zone = "Winterspring", mapID = 1452, x = 0.27, y = 0.23, foes = "furbolgs", tribe = "Winterfall", biome = "snow",
		titles = { "Winterfall on the hunt", "Firewater frenzy" } },
	{ zone = "Western Plaguelands", mapID = 1422, x = 0.85, y = 0.26, foes = "undead", tribe = "Scourge", biome = "blight",
		titles = { "The cauldrons are lit again", "The dead walk the fields" } },
	{ zone = "Eastern Plaguelands", mapID = 1423, x = 0.93, y = 0.24, foes = "undead", tribe = "Scourge", biome = "blight",
		titles = { "A necromancer's procession", "Plague cart sighted" } },
	{ zone = "Duskwood", mapID = 1431, x = 0.82, y = 0.72, foes = "undead", tribe = "Restless", biome = "forest",
		titles = { "Graves torn open", "Lights in the cemetery" } },
}
Data.home = {
	Alliance = { name = "Stormwind", mapID = 1453, x = 0.79, y = 0.64 },
	Horde = { name = "Orgrimmar", mapID = 1454, x = 0.31, y = 0.44 },
}
