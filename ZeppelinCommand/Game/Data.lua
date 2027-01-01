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
		name = "Challenging Shout", icon = "Ability_BullRush", kind = "self", cost = 1, cooldown = 3, anim = "roar",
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
		text = "Hide a trap on an empty tile. It bursts when an enemy steps on it. Does not end your turn.",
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
	overwatch = {
		name = "Overwatch", icon = "Ability_Hunter_SniperShot", kind = "self", cost = 1, ends = true,
		text = "Attack the first enemy that moves in your sight, at -15 aim.",
	},
	hunker = {
		name = "Hunker Down", icon = "Ability_Warrior_DefensiveStance", kind = "self", cost = 1, ends = true,
		text = "Cover protects you for 20 more, and you can't be critically hit, until your next turn.",
	},
	-- Trolls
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
	axe_thrower = {
		title = "Gurubashi Axe Thrower", hp = 7, armor = 0, aim = 65, crit = 5, dodge = 0, move = 5,
		basic = "axe_throw", abilities = { "axe_throw" }, display = 4572, style = "ranged",
	},
	headhunter = {
		title = "Gurubashi Headhunter", hp = 6, armor = 0, aim = 65, crit = 10, dodge = 5, move = 5,
		basic = "troll_bow", abilities = { "troll_bow" }, display = 4574, style = "ranged",
	},
	berserker = {
		title = "Gurubashi Berserker", hp = 9, armor = 0, aim = 65, crit = 10, dodge = 5, move = 6,
		basic = "frenzy_strike", abilities = { "frenzy_strike" }, display = 4579, style = "melee", enrages = true,
	},
	witch_doctor = {
		title = "Gurubashi Witch Doctor", hp = 7, armor = 0, aim = 65, crit = 5, dodge = 0, move = 5,
		basic = "hex_bolt", abilities = { "hex_bolt", "mend" }, display = 4581, style = "ranged", healer = true,
	},
}

Data.squad = { "warrior", "hunter", "mage", "priest" }

---------------------------------------------------------------- props
Data.objects = {
	crate  = { name = "Supply crate", cover = 1, hp = 4, wood = true },
	keg    = { name = "Powder keg", cover = 1, hp = 1, wood = true, explodes = { radius = 1, damage = { 4, 5 } } },
	rubble = { name = "Broken stonework", cover = 1, hp = 8 },
	ruin   = { name = "Ruined wall", cover = 2, hp = 12 },
	palm   = { name = "Jungle palm", cover = 2, hp = 6, wood = true },
}

---------------------------------------------------------------- map
-- Rows run from the far edge (highest y) to the near edge (y = 1).
Data.maps = {
	ruins = {
		name = "Gurubashi Ruins", zone = "Stranglethorn Vale",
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
		squad = { { 2, 2 }, { 2, 1 }, { 1, 1 }, { 1, 2 } },
		enemies = {
			{ "axe_thrower", 8, 9, pod = 1 }, { "berserker", 7, 10, pod = 1 }, { "axe_thrower", 10, 7, pod = 1 },
			{ "witch_doctor", 12, 11, pod = 2 }, { "headhunter", 11, 10, pod = 2 }, { "berserker", 12, 9, pod = 2 },
		},
	},
}
