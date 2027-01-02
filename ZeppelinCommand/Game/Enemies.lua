-- More to fight: five armies, the lands they hold, the maps they are fought on, and the final bosses.
-- A foe's abilities after its basic attack are specials, used by the AI whenever they fit.
local _, ZC = ...
local Data = ZC.Data

local BOW    = { { 1, -35 }, { 3, -15 }, { 5, 0 }, { 8, 12 }, { 12, 5 } }
local BOLT   = { { 1, 0 }, { 3, 12 }, { 6, 8 }, { 8, -10 }, { 11, -35 } }
local THROWN = { { 1, 10 }, { 3, 12 }, { 5, 0 }, { 8, -25 } }

---------------------------------------------------------------- abilities
local abilities = {
	-- Satyrs: quick, hard to hit, and fond of poison
	poison_claw = { name = "Poisoned Claws", icon = "Ability_Rogue_DualWeild", kind = "attack", melee = true, aim = 10, range = 1,
		damage = { 2, 3 }, cost = 1, ends = true, anim = "unarmed", dot = { 2, 1 } },
	fel_bolt = { name = "Shadow Bolt", icon = "Spell_Shadow_ShadowBolt", kind = "attack", range = 9, curve = BOLT,
		damage = { 2, 4 }, cost = 1, ends = true, anim = "cast", bolt = "shadow" },
	hellfire_rain = { name = "Rain of Fire", icon = "Spell_Shadow_RainOfFire", kind = "aoe", range = 8, radius = 1, damage = { 1, 3 },
		objectDamage = 2, ignite = 1, cost = 1, ends = true, cooldown = 3, anim = "omni", bolt = "fire" },
	-- Ogres: few, huge and slow
	ogre_club = { name = "Crushing Club", icon = "INV_Mace_04", kind = "attack", melee = true, aim = 0, range = 1,
		damage = { 4, 6 }, cost = 1, ends = true, anim = "melee" },
	ground_slam = { name = "Ground Slam", icon = "Ability_ThunderClap", kind = "self", nova = "enemy", range = 1, damage = { 2, 3 }, daze = 1,
		cost = 1, ends = true, cooldown = 3, anim = "roar", bolt = "stone" },
	boulder = { name = "Hurl Boulder", icon = "INV_Stone_06", kind = "attack", range = 8, curve = THROWN, damage = { 3, 4 },
		cost = 1, ends = true, anim = "unarmed", bolt = "stone" },
	ogre_fire = { name = "Fireball", icon = "Spell_Fire_FlameBolt", kind = "attack", range = 9, curve = BOLT, damage = { 2, 4 }, dot = { 1, 1 },
		cost = 1, ends = true, anim = "cast", bolt = "fire" },
	-- Silithid: a swarm
	stinger = { name = "Sting", icon = "INV_Misc_MonsterFang_01", kind = "attack", melee = true, aim = 8, range = 1,
		damage = { 2, 3 }, cost = 1, ends = true, anim = "unarmed" },
	acid_spit = { name = "Acid Spit", icon = "Spell_Nature_Acid_01", kind = "attack", range = 6, curve = THROWN, damage = { 1, 3 }, mortal = 1,
		cost = 1, ends = true, anim = "unarmed", bolt = "nature" },
	-- Dark Iron: armor, rifles and dynamite
	rifle = { name = "Shoot", icon = "INV_Weapon_Rifle_01", kind = "attack", range = 12, curve = BOW, damage = { 2, 4 },
		cost = 1, ends = true, anim = "bow", bolt = "arrow" },
	iron_axe = { name = "Iron Axe", icon = "INV_Axe_02", kind = "attack", melee = true, aim = 8, range = 1,
		damage = { 3, 4 }, cost = 1, ends = true, anim = "melee" },
	dynamite = { name = "Dynamite", icon = "INV_Misc_Bomb_05", kind = "aoe", range = 7, radius = 1, damage = { 2, 3 }, objectDamage = 8,
		cost = 1, ends = true, cooldown = 3, anim = "unarmed", bolt = "fire" },
	golem_fist = { name = "Molten Fist", icon = "INV_Gauntlets_03", kind = "attack", melee = true, aim = 0, range = 1,
		damage = { 3, 5 }, cost = 1, ends = true, anim = "unarmed" },
	repair = { name = "Repair", icon = "Trade_Engineering", kind = "heal", range = 5, damage = { 3, 4 }, cost = 1, ends = true,
		cooldown = 2, anim = "omni", bolt = "stone" },
	-- Dragonkin: fire does nothing to them
	dragon_spit = { name = "Fire Spit", icon = "Spell_Fire_Fireball", kind = "attack", range = 6, curve = THROWN, damage = { 1, 3 },
		cost = 1, ends = true, anim = "unarmed", bolt = "fire" },
	cleave = { name = "Cleave", icon = "Ability_Warrior_Cleave", kind = "attack", melee = true, aim = 8, range = 1,
		damage = { 3, 5 }, cost = 1, ends = true, anim = "melee" },
	flame_breath = { name = "Flame Breath", icon = "Spell_Fire_Fire", kind = "aoe", range = 6, radius = 1, damage = { 1, 3 }, objectDamage = 2,
		ignite = 2, cost = 1, ends = true, cooldown = 3, anim = "cast", bolt = "fire" },
	-- Hakkar
	hakkar_claw = { name = "Rending Claws", icon = "Ability_Druid_Rake", kind = "attack", melee = true, aim = 15, range = 1,
		damage = { 3, 5 }, cost = 1, ends = true, anim = "unarmed" },
	corrupted_blood = { name = "Corrupted Blood", icon = "Spell_Shadow_CorpseExplode", kind = "attack", range = 10, curve = { { 1, 15 }, { 10, 15 } },
		damage = { 1, 2 }, plague = 3, cost = 1, cooldown = 2, anim = "cast", bolt = "shadow" },
	-- Onyxia
	whelp_bite = { name = "Bite", icon = "INV_Misc_MonsterFang_01", kind = "attack", melee = true, aim = 5, range = 1,
		damage = { 1, 2 }, cost = 1, ends = true, anim = "unarmed" },
	onyxia_claw = { name = "Cleave", icon = "Ability_Warrior_Cleave", kind = "attack", melee = true, aim = 12, range = 1,
		damage = { 4, 6 }, cost = 1, ends = true, anim = "unarmed" },
	onyxia_tail = { name = "Tail Sweep", icon = "INV_Misc_MonsterScales_05", kind = "self", nova = "enemy", range = 1, damage = { 1, 3 }, daze = 1,
		cost = 1, cooldown = 2, anim = "unarmed", bolt = "stone" },
	onyxia_breath = { name = "Flame Breath", icon = "Spell_Fire_Fire", kind = "aoe", range = 5, radius = 1, damage = { 3, 4 }, objectDamage = 3,
		ignite = 1, cost = 1, cooldown = 3, anim = "cast", bolt = "fire" },
	onyxia_fireball = { name = "Fireball", icon = "Spell_Fire_FlameBolt", kind = "attack", range = 14, curve = { { 1, 15 }, { 14, 15 } },
		damage = { 3, 5 }, cost = 1, anim = "cast", bolt = "fire" },
	-- Emperor Thaurissan
	imperial_mace = { name = "Ironfoe", icon = "INV_Hammer_07", kind = "attack", melee = true, aim = 12, range = 1,
		damage = { 4, 6 }, cost = 1, ends = true, anim = "melee" },
	flame_lash = { name = "Hand of Thaurissan", icon = "Spell_Fire_Fireball02", kind = "attack", range = 9, curve = { { 1, 10 }, { 9, 10 } },
		damage = { 2, 3 }, dot = { 2, 1 }, cost = 1, cooldown = 2, anim = "cast", bolt = "fire" },
	moira_smite = { name = "Mind Blast", icon = "Spell_Shadow_UnholyFrenzy", kind = "attack", range = 9, curve = BOLT,
		damage = { 2, 3 }, cost = 1, ends = true, anim = "cast", bolt = "shadow" },
	moira_heal = { name = "Heal", icon = "Spell_Holy_Heal", kind = "heal", range = 12, damage = { 4, 6 }, cost = 1, ends = true,
		cooldown = 2, anim = "omni", bolt = "holy" },
	flame_fist = { name = "Burning Fist", icon = "Spell_Fire_Immolation", kind = "attack", melee = true, aim = 8, range = 1,
		damage = { 2, 4 }, dot = { 1, 1 }, cost = 1, ends = true, anim = "unarmed" },
	-- King Gordok
	gordok_strike = { name = "Mortal Strike", icon = "Ability_Warrior_SavageBlow", kind = "attack", melee = true, aim = 10, range = 1,
		damage = { 4, 7 }, mortal = 1, cost = 1, ends = true, anim = "melee" },
	war_stomp = { name = "War Stomp", icon = "Ability_WarStomp", kind = "self", nova = "enemy", range = 1, damage = { 1, 3 }, daze = 1,
		cost = 1, cooldown = 2, anim = "roar", bolt = "stone" },
	observer_heal = { name = "Healing Wave", icon = "Spell_Nature_MagicImmunity", kind = "heal", range = 10, damage = { 4, 6 }, cost = 1, ends = true,
		cooldown = 2, anim = "omni", bolt = "nature" },
}
for id, ability in pairs(abilities) do ability.id = id Data.abilities[id] = ability end

---------------------------------------------------------------- fighters
-- tall: the height in yards its model is brought to, since these come in every size.
local fighters = {
	satyr_trickster = { title = "Trickster", hp = 7, armor = 0, aim = 68, crit = 15, dodge = 15, move = 7,
		basic = "poison_claw", abilities = { "poison_claw" }, display = 11337, style = "melee", tall = 2.2 },
	satyr_stalker = { title = "Shadowstalker", hp = 8, armor = 0, aim = 68, crit = 20, dodge = 15, move = 7,
		basic = "poison_claw", abilities = { "poison_claw" }, display = 11336, style = "melee", tall = 2.3 },
	satyr_hellcaller = { title = "Hellcaller", hp = 8, armor = 0, aim = 65, crit = 5, dodge = 10, move = 5,
		basic = "fel_bolt", abilities = { "fel_bolt", "hellfire_rain" }, display = 11335, style = "ranged", tall = 2.3 },

	ogre_brute = { title = "Brute", hp = 12, armor = 0, aim = 60, crit = 5, dodge = 0, move = 4,
		basic = "boulder", abilities = { "boulder" }, display = 597, style = "ranged", tall = 2.8 },
	ogre_mauler = { title = "Mauler", hp = 14, armor = 1, aim = 62, crit = 5, dodge = 0, move = 5,
		basic = "ogre_club", abilities = { "ogre_club", "ground_slam" }, display = 11557, style = "melee", tall = 3 },
	ogre_mage = { title = "Ogre Mage", hp = 10, armor = 0, aim = 62, crit = 5, dodge = 0, move = 4,
		basic = "ogre_fire", abilities = { "ogre_fire" }, display = 11558, style = "ranged", tall = 2.8 },

	silithid_swarmer = { title = "Swarmer", hp = 6, armor = 0, aim = 72, crit = 5, dodge = 5, move = 7,
		basic = "stinger", abilities = { "stinger" }, display = 11107, style = "melee", tall = 1.3 },
	silithid_wasp = { title = "Wasp", hp = 5, armor = 0, aim = 72, crit = 5, dodge = 15, move = 8,
		basic = "stinger", abilities = { "stinger" }, display = 92, style = "melee", tall = 1.7 },
	silithid_reaver = { title = "Sandreaver", hp = 7, armor = 1, aim = 64, crit = 5, dodge = 0, move = 5,
		basic = "acid_spit", abilities = { "acid_spit" }, display = 11079, style = "ranged", tall = 1.8 },

	iron_slaver = { title = "Slaver", hp = 9, armor = 1, aim = 65, crit = 5, dodge = 0, move = 5,
		basic = "iron_axe", abilities = { "iron_axe" }, display = 7789, style = "melee" },
	iron_marksman = { title = "Marksman", hp = 7, armor = 0, aim = 64, crit = 10, dodge = 0, move = 4,
		basic = "rifle", abilities = { "rifle" }, display = 7765, style = "ranged" },
	iron_steamsmith = { title = "Steamsmith", hp = 7, armor = 0, aim = 63, crit = 5, dodge = 0, move = 5,
		basic = "rifle", abilities = { "rifle", "dynamite", "repair" }, display = 7796, style = "ranged", healer = true },
	iron_golem = { title = "War Golem", hp = 12, armor = 2, aim = 62, crit = 0, dodge = 0, move = 4,
		basic = "golem_fist", abilities = { "golem_fist" }, display = 10801, style = "melee", tall = 2.7, fireproof = true },

	dragon_broodling = { title = "Broodling", hp = 5, armor = 0, aim = 60, crit = 5, dodge = 10, move = 8,
		basic = "dragon_spit", abilities = { "dragon_spit" }, display = 457, style = "ranged", tall = 1.5, fireproof = true },
	dragon_spawn = { title = "Dragonspawn", hp = 10, armor = 1, aim = 60, crit = 5, dodge = 0, move = 5,
		basic = "cleave", abilities = { "cleave" }, display = 2554, style = "melee", tall = 2.5, fireproof = true },
	dragon_wyrmkin = { title = "Wyrmkin", hp = 8, armor = 0, aim = 65, crit = 5, dodge = 0, move = 5,
		basic = "ogre_fire", abilities = { "ogre_fire", "flame_breath" }, display = 8309, style = "ranged", tall = 2.5, fireproof = true },

	-- still: never moves or acts. art: our own picture, in case the model is missing.
	ritual_stone = { title = "Ritual Totem", hp = 9, armor = 0, aim = 0, crit = 0, dodge = -20, move = 0,
		abilities = {}, display = 15291, style = "still", still = true, art = "soulwell", tall = 2.2 },

	blood_priest = { title = "Blood Priest", hp = 8, armor = 0, aim = 65, crit = 5, dodge = 0, move = 5,
		basic = "hex_bolt", abilities = { "hex_bolt", "mend" }, display = 11221, style = "ranged", healer = true },
	hakkar = { title = "Hakkar the Soulflayer", hp = 52, armor = 1, aim = 74, crit = 10, dodge = 0, move = 6, ap = 3,
		basic = "hakkar_claw", abilities = { "hakkar_claw", "corrupted_blood" }, display = 15295, style = "melee", tall = 4.2, boss = true, enrages = true },

	onyxian_whelp = { title = "Whelp", hp = 3, armor = 0, aim = 60, crit = 0, dodge = 10, move = 7,
		basic = "whelp_bite", abilities = { "whelp_bite" }, display = 397, style = "melee", tall = 1.3, fireproof = true },
	onyxian_warder = { title = "Warder", hp = 11, armor = 1, aim = 62, crit = 5, dodge = 0, move = 5,
		basic = "cleave", abilities = { "cleave" }, display = 8711, style = "melee", tall = 2.6, fireproof = true },
	onyxia = { title = "Onyxia", hp = 72, armor = 1, aim = 76, crit = 10, dodge = 0, move = 6, ap = 3, fireproof = true,
		basic = "onyxia_claw", abilities = { "onyxia_claw", "onyxia_tail", "onyxia_breath" }, display = 8570, style = "melee", tall = 4, boss = true },

	moira = { title = "Princess Moira", hp = 14, armor = 0, aim = 68, crit = 5, dodge = 5, move = 5,
		basic = "moira_smite", abilities = { "moira_smite", "moira_heal" }, display = 8705, style = "ranged", healer = true },
	fireguard = { title = "Fireguard", hp = 8, armor = 0, aim = 64, crit = 5, dodge = 5, move = 6,
		basic = "flame_fist", abilities = { "flame_fist" }, display = 2172, style = "melee", tall = 2.3, fireproof = true },
	thaurissan = { title = "Emperor Thaurissan", hp = 54, armor = 1, aim = 74, crit = 10, dodge = 0, move = 6, ap = 3, fireproof = true,
		basic = "imperial_mace", abilities = { "imperial_mace", "flame_lash" }, display = 8807, style = "melee", tall = 2.4, boss = true },

	chorush = { title = "Cho'Rush the Observer", hp = 18, armor = 0, aim = 66, crit = 5, dodge = 0, move = 5,
		basic = "ogre_fire", abilities = { "ogre_fire", "observer_heal" }, display = 11537, style = "ranged", tall = 2.9, healer = true },
	gordok = { title = "King Gordok", hp = 72, armor = 1, aim = 74, crit = 10, dodge = 0, move = 6, ap = 3, enrages = true,
		basic = "gordok_strike", abilities = { "gordok_strike", "war_stomp" }, display = 11583, style = "melee", tall = 3.8, boss = true },
}
for id, fighter in pairs(fighters) do Data.fighters[id] = fighter end

-- more: added to (or taken from) the usual number of enemies.
Data.foes.satyrs = { plural = "satyrs", order = { "satyr_trickster", "satyr_hellcaller", "satyr_stalker", "satyr_trickster", "satyr_hellcaller", "satyr_stalker" } }
Data.foes.ogres = { plural = "ogres", more = -1, order = { "ogre_brute", "ogre_mauler", "ogre_mage", "ogre_mauler", "ogre_brute" } }
Data.foes.silithid = { plural = "silithid", more = 2, order = { "silithid_swarmer", "silithid_wasp", "silithid_reaver", "silithid_swarmer", "silithid_wasp", "silithid_swarmer", "silithid_reaver", "silithid_wasp" } }
Data.foes.dwarves = { plural = "dwarves", order = { "iron_marksman", "iron_slaver", "iron_steamsmith", "iron_golem", "iron_slaver", "iron_marksman" } }
Data.foes.dragonkin = { plural = "dragonkin", order = { "dragon_broodling", "dragon_spawn", "dragon_wyrmkin", "dragon_broodling", "dragon_spawn", "dragon_broodling" } }

-- Elites turn up once the guild has grown strong: one trait each, on top of more health and aim.
Data.elites = {
	{ id = "frenzied", name = "Frenzied", text = "Hits for 2 more once badly hurt.", perks = { enrages = true } },
	{ id = "ironhide", name = "Ironhide", text = "Takes 1 less damage from every hit.", armor = 1 },
	{ id = "swift", name = "Swift", text = "Moves 2 tiles further and is harder to hit.", move = 2, dodge = 10 },
	{ id = "vampiric", name = "Vampiric", text = "Heals for half the damage it deals.", perks = { leech = 0.5 } },
	{ id = "venomous", name = "Venomous", text = "Its hits keep hurting for two turns.", perks = { burn = 100 } },
	{ id = "warded", name = "Warded", text = "A shield soaks up the first 4 damage.", absorb = 4 },
	{ id = "spiked", name = "Spiked", text = "Melee attackers take 1 damage.", perks = { thorns = 1 } },
}
Data.Elite = {}
for _, elite in ipairs(Data.elites) do Data.Elite[elite.id] = elite end

-- Affixes change a whole battle. Battle:Has(id) is where they take hold.
-- boss: true for final battles only, false for all others only.
Data.affixes = {
	{ id = "fortified", name = "Fortified", icon = "Ability_Warrior_DefensiveStance", text = "Enemies have a quarter more health." },
	{ id = "teeming", name = "Teeming", icon = "Spell_Nature_Regeneration", text = "A quarter more enemies." },
	{ id = "raging", name = "Raging", icon = "Ability_Racial_BloodRage", text = "Enemies at half health or less move faster and hit for 2 more." },
	{ id = "bolstering", name = "Bolstering", icon = "Ability_Warrior_BattleShout", text = "A dying enemy gives its friends within 3 tiles +2 health and +1 damage." },
	{ id = "bursting", name = "Bursting", icon = "Spell_Shadow_CorpseExplode", text = "Enemies burst when they die: 2 damage to fighters right beside them." },
	{ id = "sanguine", name = "Sanguine", icon = "Spell_Shadow_LifeDrain02", text = "Dead enemies leave a pool of blood. It heals enemies in it for 3 a turn, and hurts your fighters for 1." },
	{ id = "volcanic", name = "Volcanic", icon = "Spell_Fire_SelfDestruct", text = "Every other turn the ground erupts under two fighters. It turns red first.", boss = false },
	{ id = "necrotic", name = "Necrotic", icon = "Spell_Shadow_DeathCoil", text = "Enemy melee hits stop all healing on a fighter for a turn." },
	{ id = "quaking", name = "Quaking", icon = "Spell_Nature_Earthquake", text = "Every third round, fighters standing side by side at the end of your turn take 2 damage." },
	{ id = "grievous", name = "Grievous", icon = "Ability_BackStab", text = "Fighters below half health lose 1 health each turn until healed." },
	{ id = "tyrannical", name = "Tyrannical", icon = "Ability_Warrior_Challange", text = "The boss has a fifth more health and hits for 1 more.", boss = true },
}
Data.Affix = {}
for _, affix in ipairs(Data.affixes) do Data.Affix[affix.id] = affix end

---------------------------------------------------------------- lands
Data.biomes.ash = { grass = "ash", tree = "deadtree", lava = true, rock = { 0.5, 0.44, 0.42 }, glass = { 1, 0.45, 0.2 } }
Data.biomes.hive = { grass = "sand", tree = "deadtree", water = { 0.7, 1, 0.3 }, rock = { 0.85, 0.66, 0.5 }, glass = { 0.8, 0.5, 1 } }
Data.biomes.marsh = { grass = "grass", tree = "deadtree", water = { 0.7, 0.8, 0.5 }, rock = { 0.58, 0.62, 0.52 }, leaf = { 0.8, 0.85, 0.6 }, glass = { 0.6, 1, 0.8 } }

-- Saved campaigns refer to zones by their number, so only ever add to the end.
for _, zone in ipairs({
	{ zone = "Azshara", mapID = 1447, x = 0.36, y = 0.38, foes = "satyrs", tribe = "Haldarr", biome = "forest",
		titles = { "Satyrs among the ruins", "Laughter in the dark" } },
	{ zone = "Desolace", mapID = 1443, x = 0.15, y = 0.56, foes = "satyrs", tribe = "Hatefury", biome = "blight",
		titles = { "The Hatefury ride out", "A caravan lost to satyrs" } },
	{ zone = "Feralas", mapID = 1444, x = 0.15, y = 0.69, foes = "ogres", tribe = "Gordunni", biome = "forest",
		titles = { "Ogres on the road", "The Gordunni are hungry" } },
	{ zone = "Badlands", mapID = 1418, x = 0.88, y = 0.54, foes = "ogres", tribe = "Dustbelcher", biome = "desert",
		titles = { "Dustbelcher raid", "Boulders in the pass" } },
	{ zone = "Silithus", mapID = 1451, x = 0.16, y = 0.82, foes = "silithid", tribe = "Hive'Ashi", biome = "hive",
		titles = { "The hive stirs", "The sand is moving" } },
	{ zone = "Un'Goro Crater", mapID = 1449, x = 0.22, y = 0.80, foes = "silithid", tribe = "Gorishi", biome = "jungle",
		titles = { "Something buzzes in the crater", "A tunnel opens" } },
	{ zone = "Searing Gorge", mapID = 1427, x = 0.84, y = 0.53, foes = "dwarves", tribe = "Dark Iron", biome = "ash",
		titles = { "The Dark Iron march", "A slave train in the gorge" } },
	{ zone = "Loch Modan", mapID = 1432, x = 0.90, y = 0.48, foes = "dwarves", tribe = "Dark Iron", biome = "forest",
		titles = { "Saboteurs at the dam", "Smoke over the loch" } },
	{ zone = "Burning Steppes", mapID = 1428, x = 0.86, y = 0.59, foes = "dragonkin", tribe = "Flamescale", biome = "ash",
		titles = { "Wings over the steppes", "The brood hunts" } },
	{ zone = "Dustwallow Marsh", mapID = 1445, x = 0.32, y = 0.64, foes = "dragonkin", tribe = "Firemane", biome = "marsh",
		titles = { "Fire in the marsh", "Firemane on the move" } },
	{ zone = "Zul'Gurub", mapID = 1434, x = 0.87, y = 0.77, shift = { 0.03, -0.035 }, foes = "trolls", tribe = "Hakkari", biome = "jungle", lair = "hakkar",
		titles = { "The Blood God wakes" } },
	{ zone = "Onyxia's Lair", mapID = 1445, x = 0.32, y = 0.64, shift = { 0.02, 0.05 }, foes = "dragonkin", tribe = "Onyxian", biome = "ash", lair = "onyxia",
		titles = { "The Broodmother stirs" } },
	{ zone = "Blackrock Depths", mapID = 1427, x = 0.85, y = 0.56, shift = { 0.02, 0.03 }, foes = "dwarves", tribe = "Dark Iron", biome = "ash", lair = "thaurissan",
		titles = { "The Emperor on his throne" } },
	{ zone = "Dire Maul", mapID = 1444, x = 0.15, y = 0.69, shift = { 0.03, -0.03 }, foes = "ogres", tribe = "Gordok", biome = "forest", lair = "gordok",
		titles = { "The King of the Gordok" } },
}) do table.insert(Data.zones, zone) end

---------------------------------------------------------------- kinds of mission
-- chance: out of 100, once the first days are over. pay: of the usual gold.
Data.missions = {
	clear = { name = "Clear the area", text = "Defeat every enemy.", chance = 40, pay = 1 },
	rescue = { name = "Rescue", text = "Free the captive before round 8. They will join you.", chance = 20, pay = 0.8 },
	ritual = { name = "Stop the ritual", text = "Destroy the totem. It keeps calling enemies.", chance = 20, pay = 1.25 },
	hold = { name = "Hold the line", text = "Survive two more waves.", chance = 20, pay = 1.25 },
	boss = { name = "Final battle", text = "", chance = 0, pay = 1 },
}
Data.missionOrder = { "rescue", "ritual", "hold" }

---------------------------------------------------------------- final bosses
-- A campaign hunts one of these. foes: the boss's followers, worth two clues instead of one, and seen more often.
-- To add one: an entry here, a zone with lair = its key, a fighter with boss = true, and its script in Bosses.lua.
Data.bosses = {
	hakkar = { name = "Hakkar the Soulflayer", short = "Hakkar", unit = "hakkar", foes = "trolls", map = "temple", clues = 14, guards = 4, level = 4,
		hunt = "Win missions to find the lair of Hakkar. Troll missions give two clues, the others one.",
		text = "Slay Hakkar. Spread out, for his blood spreads between fighters. When he gathers blood, get out of his sight.",
		followers = "his faithful", wait = "He waits for you. Win here to win the campaign.",
		victory = "The Blood God is dead, and the drums have fallen silent." },
	onyxia = { name = "Onyxia", short = "Onyxia", unit = "onyxia", foes = "dragonkin", map = "lair", clues = 14, guards = 4, level = 5,
		order = { "onyxian_warder" },
		hunt = "Win missions to find the lair of Onyxia. Dragonkin missions give two clues, the others one.",
		text = "Slay Onyxia. Wounded, she takes to the air, out of reach of melee. Get off the red ground before her turn.",
		followers = "her brood", wait = "She waits for you. Win here to win the campaign.",
		victory = "The Broodmother's head hangs at the city gates." },
	-- court: who stands beside the boss.
	thaurissan = { name = "Emperor Dagran Thaurissan", short = "Thaurissan", unit = "thaurissan", foes = "dwarves", map = "throne", clues = 14, guards = 3, level = 4,
		court = { { "moira", 9, 11 } },
		hunt = "Win missions to find the way to Thaurissan. Dwarf missions give two clues, the others one.",
		text = "Slay the Emperor. Moira heals him, but her death enrages him. Kill his fireguards to break his shield of flame.",
		followers = "his court", wait = "He waits for you. Win here to win the campaign.",
		victory = "The throne of Shadowforge is empty, and the forges grow cold." },
	gordok = { name = "King Gordok", short = "Gordok", unit = "gordok", foes = "ogres", map = "arena", clues = 14, guards = 3, level = 4,
		court = { { "chorush", 9, 10 } },
		hunt = "Win missions to find the way to King Gordok. Ogre missions give two clues, the others one.",
		text = "Slay the King. Get out of the path of his charge: if he hits no one, he is left reeling and takes more damage.",
		followers = "his court", wait = "He waits for you. Win here to win the campaign.",
		victory = "The King is dead. Long live the new King of the Gordok: you." },
}

---------------------------------------------------------------- maps
Data.maps.canyon = {
	name = "The Narrow Pass",
	heights = {
		"22211000001122",
		"22211000001122",
		"22110000001112",
		"11100000000111",
		"11000000000000",
		"00000011000000",
		"00000011000000",
		"00000000000011",
		"11000000000011",
		"11000000000000",
		"00000000000000",
		"00000000000000",
	},
	props = {
		"..T..R...R..T.",
		"......,.......",
		"...R..,..R....",
		".R....,...R..R",
		"...C.,,,..S...",
		"T..R.,...R...C",
		"ww...,.R....T.",
		"www..,,..C....",
		"R...R.,,...R..",
		"...C...,.K....",
		"....R..,..C.T.",
		"....,,,.......",
	},
	squad = { { 2, 2 }, { 1, 1 }, { 2, 1 }, { 1, 2 }, { 3, 1 } },
	pods = { { { 7, 9 }, { 5, 9 }, { 9, 8 } }, { { 8, 11 }, { 6, 11 }, { 9, 12 } } },
}
Data.maps.outpost = {
	name = "The Old Outpost",
	heights = {
		"00000111111000",
		"00000111111000",
		"00000111111000",
		"00000111111000",
		"00000000000000",
		"00000000000000",
		"00110000000000",
		"00110000001100",
		"00000000001100",
		"00000000000000",
		"00000000000000",
		"00000000000000",
	},
	props = {
		".T...S.C..S...",
		"...C........R.",
		".....S.K..S..T",
		"T....SR..RS...",
		"..R....,,.....",
		"....C..,,..C..",
		".T.....,,....R",
		"......R,.R....",
		"C...R..,....ww",
		"...K..,,...Cww",
		".....S,....R..",
		"....,,,.......",
	},
	squad = { { 2, 2 }, { 1, 1 }, { 2, 1 }, { 1, 2 }, { 3, 1 } },
	pods = { { { 8, 8 }, { 6, 7 }, { 11, 7 } }, { { 7, 11 }, { 9, 11 }, { 9, 10 } } },
}
-- boss: where the boss waits. Only for final battles.
Data.maps.throne = {
	name = "The Imperial Seat",
	heights = {
		"00001111110000",
		"00001111110000",
		"00001111110000",
		"00000000000000",
		"00000000000000",
		"00000000000000",
		"00000000000000",
		"00000000000000",
		"00000000000000",
		"00000000000000",
		"00000000000000",
		"00000000000000",
	},
	props = {
		"S.S........S.S",
		"..............",
		"R............R",
		"...S......S...",
		"ww....,,....ww",
		"ww.R..,,..R.ww",
		"...S..,,..S...",
		"ww....,,....ww",
		"ww.C..,,..C.ww",
		"...S..,,..S...",
		".R....,,....R.",
		".....,,,,.....",
	},
	squad = { { 7, 2 }, { 7, 1 }, { 8, 1 }, { 8, 2 }, { 6, 2 } },
	pods = { { { 5, 7 }, { 10, 7 }, { 7, 8 } }, { { 5, 9 }, { 10, 9 }, { 9, 8 } } },
	boss = { 7, 11 },
}
Data.maps.arena = {
	name = "The Gordok Seat",
	heights = {
		"22222222222222",
		"21100000000112",
		"21000000000012",
		"20000000000002",
		"20000000000002",
		"20000000000002",
		"20000000000002",
		"20000000000002",
		"20000000000002",
		"21000000000012",
		"21100000000112",
		"00000000000000",
	},
	props = {
		"T...R....R...T",
		"..............",
		"....C....C....",
		"..............",
		"...S......S...",
		".R..........R.",
		"......KK......",
		"...R......R...",
		"...S......S...",
		".....C..C.....",
		"......,,......",
		".....,,,,.....",
	},
	squad = { { 7, 2 }, { 7, 1 }, { 8, 1 }, { 8, 2 }, { 6, 2 } },
	pods = { { { 5, 8 }, { 10, 8 }, { 7, 8 } }, { { 4, 9 }, { 11, 9 }, { 8, 9 } } },
	boss = { 7, 10 },
}
Data.maps.lair = {
	name = "The Broodmother's Cavern",
	heights = {
		"22200000000222",
		"22100000000122",
		"11000000000011",
		"00000000000000",
		"00000000000000",
		"00000000000000",
		"00000000000000",
		"00000000000000",
		"10000000000001",
		"10000000000001",
		"00000000000000",
		"00000000000000",
	},
	props = {
		"..............",
		"..R........R..",
		"..............",
		"ww..S....S..ww",
		"w............w",
		"......,,......",
		"..S...,,...S..",
		"......,,......",
		"...R..,,..R...",
		".....C,,C.....",
		"...R.,,,,.R...",
		"....,,,,,,....",
	},
	squad = { { 7, 2 }, { 7, 1 }, { 8, 1 }, { 8, 2 }, { 6, 2 } },
	pods = { { { 5, 7 }, { 10, 7 }, { 7, 8 } }, { { 9, 7 }, { 4, 8 }, { 11, 8 } } },
	boss = { 7, 10 },
}
Data.maps.temple = {
	name = "The Altar of the Blood God",
	heights = {
		"00002222220000",
		"00002222220000",
		"00001222210000",
		"00001111110000",
		"00001111110000",
		"00000000000000",
		"00000000000000",
		"00000000000000",
		"00000000000000",
		"00000000000000",
		"00000000000000",
		"00000000000000",
	},
	props = {
		"T.R........R.T",
		"...S......S...",
		"T..S......S..T",
		"R............R",
		"....S....S....",
		"..S...,,...S..",
		"ww....,,....ww",
		".C..S.,,.S..C.",
		"......,,......",
		"..R.C.,,.C.R..",
		"....,,,,......",
		"....,,........",
	},
	squad = { { 5, 2 }, { 5, 1 }, { 6, 1 }, { 6, 2 }, { 7, 2 } },
	pods = { { { 6, 8 }, { 9, 8 }, { 7, 7 } }, { { 4, 9 }, { 11, 9 }, { 8, 10 } } },
	boss = { 7, 11 },
}
