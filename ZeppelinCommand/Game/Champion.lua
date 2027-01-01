-- What makes one fighter different from the next: talents, gear and weapon upgrades.
-- Everything here is content plus the sums that turn it into battle numbers.
local _, ZC = ...
local Data = ZC.Data
local Champion = {}
ZC.Champion = Champion

---------------------------------------------------------------- abilities only talents teach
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
		name = "Chain Heal", icon = "Spell_Nature_HealingWaveGreater", kind = "heal", range = 8, damage = { 4, 6 },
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
		damage = { 3, 5 }, cost = 1, ends = true, cooldown = 3, anim = "melee", stun = 1,
		text = "Ignores cover. A hit stuns: the target loses its next turn.",
	},
	starfall = {
		name = "Starfall", icon = "Spell_Arcane_StarFire", kind = "self", nova = "enemy", range = 9, damage = { 2, 4 },
		cost = 1, ends = true, cooldown = 4, anim = "omni", bolt = "frost",
		text = "Stars strike every enemy you can see within 9 tiles. Never misses, and cover is no help.",
	},
	claw = {
		name = "Claw", icon = "Ability_Druid_Rake", kind = "attack", melee = true, aim = 15, range = 1, crit = 10,
		damage = { 3, 5 }, cost = 1, ends = true, anim = "unarmed",
		text = "A savage melee swipe. Ignores cover.",
	},
	pounce = {
		name = "Pounce", icon = "Ability_Druid_SupriseAttack", kind = "charge", leaping = true, melee = true, aim = 20, range = 7,
		damage = { 4, 6 }, cost = 1, ends = true, cooldown = 3, anim = "unarmed", stun = 1,
		text = "Leap onto an enemy you can see within 7 tiles, over anything in the way and without drawing reaction shots. A hit stuns.",
	},
	tranquility = {
		name = "Tranquility", icon = "Spell_Nature_Tranquility", kind = "self", nova = "ally", range = 7, damage = { 3, 5 },
		cost = 1, ends = true, cooldown = 4, anim = "omni", bolt = "nature",
		text = "Heals you and every ally within 7 tiles, whether you can see them or not.",
	},
}
for id, ability in pairs(taught) do
	ability.id = "t_" .. id
	Data.abilities["t_" .. id] = ability
end

---------------------------------------------------------------- talents
-- row 1 is open to all, row 2 needs 1 point in the tree, the capstone (row 3) needs 3.
-- stats: added to the fighter. mods: added to an ability (a table replaces). grant: a new ability.
Champion.NEEDS = { 0, 1, 3 }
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
			{ id = "sh_toughness", row = 1, name = "Toughness", icon = "Spell_Holy_Devotion", stats = { hp = 2, armor = 1 }, text = "+2 health and +1 armor." },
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
			{ id = "last_stand", row = 2, name = "Last Stand", icon = "Spell_Holy_AshesToAshes", stats = { hp = 4 }, text = "+4 health." },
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
			{ id = "thick_hide", row = 1, name = "Thick Hide", icon = "INV_Misc_Pelt_Bear_03", stats = { armor = 1, hp = 1 }, text = "+1 armor and +1 health." },
			{ id = "feline_swiftness", row = 2, name = "Feline Swiftness", icon = "Spell_Nature_SpiritWolf", stats = { move = 2 }, text = "+2 movement." },
			{ id = "heart_wild", row = 2, name = "Heart of the Wild", icon = "Spell_Holy_BlessingOfAgility", stats = { hp = 3, aim = 5 }, text = "+3 health and +5 aim." },
			{ id = "pounce", row = 3, name = "Pounce", grant = "t_pounce" } },
		{ name = "Restoration", icon = "Spell_Nature_HealingTouch",
			{ id = "gift_nature", row = 1, name = "Gift of Nature", icon = "Spell_Nature_ProtectionformNature", stats = { heal = 2 }, text = "Your heals restore 2 more health." },
			{ id = "imp_roots", row = 1, name = "Nature's Grasp", icon = "Spell_Nature_NaturesWrath", mods = { roots = { cooldown = -1, aim = 10 } }, text = "Entangling Roots gains 10 aim and is ready a turn sooner." },
			{ id = "imp_rejuvenation", row = 2, name = "Improved Rejuvenation", icon = "Spell_Nature_Rejuvenation", mods = { rejuvenation = { hot = { 2, 2 } } }, text = "Rejuvenation keeps healing for 2 a turn, twice." },
			{ id = "barkskin", row = 2, name = "Barkskin", icon = "Spell_Nature_StoneClawTotem", stats = { armor = 1, dodge = 5 }, text = "+1 armor and +5 dodge." },
			{ id = "tranquility", row = 3, name = "Tranquility", grant = "t_tranquility" } },
	},
}
local talentById = {}
for class, trees in pairs(Data.talents) do
	for index, tree in ipairs(trees) do
		for _, talent in ipairs(tree) do
			assert(not talentById[talent.id], talent.id)
			talent.tree, talent.class = index, class
			if talent.grant then
				local ability = Data.abilities[talent.grant]
				talent.icon, talent.text = talent.icon or ability.icon, ability.text
			end
			talentById[talent.id] = talent
		end
	end
end
Champion.Talent = talentById

---------------------------------------------------------------- gear
local BLADE = { warrior = true, paladin = true, rogue = true }
local HAMMER = { shaman = true, paladin = true, warrior = true }
local BOW = { hunter = true }
local STAFF = { mage = true, priest = true, warlock = true, druid = true, shaman = true }
local HEAVY = { warrior = true, paladin = true, hunter = true, shaman = true }
local LEATHER = { rogue = true, druid = true }
local CLOTH = { mage = true, priest = true, warlock = true }

-- item: the real item, for its icon and its looks. tier 1 to 4 is how rare; type is what an upgrade must fit.
Data.items = {
	cruel_barb = { name = "Cruel Barb", item = 5191, slot = "weapon", type = "blade", classes = BLADE, tier = 1, stats = { damage = 1 } },
	dalrend = { name = "Dal'Rend's Sacred Charge", item = 12940, slot = "weapon", type = "blade", classes = BLADE, tier = 2, stats = { damage = 1, crit = 8 } },
	thunderfury = { name = "Thunderfury", item = 19019, slot = "weapon", type = "blade", classes = BLADE, tier = 4, stats = { damage = 2, icy = 50, aim = 5 } },
	smite_hammer = { name = "Smite's Mighty Hammer", item = 7230, slot = "weapon", type = "hammer", classes = HAMMER, tier = 1, stats = { damage = 1 } },
	malown = { name = "Malown's Slam", item = 13393, slot = "weapon", type = "hammer", classes = HAMMER, tier = 2, stats = { damage = 1, hp = 2 } },
	sulfuras = { name = "Sulfuras, Hand of Ragnaros", item = 17182, slot = "weapon", type = "hammer", classes = HAMMER, tier = 4, stats = { damage = 2, burn = 100 } },
	venomstrike = { name = "Venomstrike", item = 6469, slot = "weapon", type = "bow", classes = BOW, tier = 1, stats = { damage = 1 } },
	blackcrow = { name = "Blackcrow", item = 12651, slot = "weapon", type = "bow", classes = BOW, tier = 2, stats = { damage = 1, aim = 6 } },
	rhokdelar = { name = "Rhok'delar", item = 18713, slot = "weapon", type = "bow", classes = BOW, tier = 3, stats = { damage = 2, crit = 8 } },
	emberstone = { name = "Emberstone Staff", item = 5201, slot = "weapon", type = "staff", classes = STAFF, tier = 1, stats = { damage = 1 } },
	headmaster = { name = "Headmaster's Charge", item = 13937, slot = "weapon", type = "staff", classes = STAFF, tier = 2, stats = { damage = 1, heal = 1, aim = 4 } },
	benediction = { name = "Benediction", item = 18608, slot = "weapon", type = "staff", classes = STAFF, tier = 3, stats = { damage = 1, heal = 2, crit = 8 } },

	arugal = { name = "Robes of Arugal", item = 6324, slot = "chest", classes = CLOTH, tier = 1, stats = { hp = 2 } },
	arcanist = { name = "Arcanist Robes", item = 16798, slot = "chest", classes = CLOTH, tier = 3, stats = { hp = 3, armor = 1, aim = 4 } },
	westfall = { name = "Tunic of Westfall", item = 2041, slot = "chest", classes = LEATHER, tier = 1, stats = { hp = 1, dodge = 5 } },
	nightslayer = { name = "Nightslayer Chestpiece", item = 16820, slot = "chest", classes = LEATHER, tier = 3, stats = { hp = 3, dodge = 8, crit = 5 } },
	gladiator = { name = "Savage Gladiator Chain", item = 11726, slot = "chest", classes = HEAVY, tier = 2, stats = { hp = 2, crit = 5 } },
	giantstalker = { name = "Giantstalker's Breastplate", item = 16845, slot = "chest", classes = { hunter = true, shaman = true }, tier = 3, stats = { hp = 2, armor = 1, aim = 4 } },
	might = { name = "Breastplate of Might", item = 16865, slot = "chest", classes = { warrior = true, paladin = true }, tier = 3, stats = { hp = 3, armor = 1 } },

	stopwatch = { name = "Nifty Stopwatch", item = 2820, slot = "trinket", tier = 1, stats = { move = 1 } },
	second_wind = { name = "Second Wind", item = 11819, slot = "trinket", tier = 2, stats = { regen = 1 } },
	blackhand = { name = "Blackhand's Breadth", item = 13965, slot = "trinket", tier = 2, stats = { crit = 10 } },
	force_of_will = { name = "Force of Will", item = 11810, slot = "trinket", tier = 2, stats = { armor = 1 } },
	hand_of_justice = { name = "Hand of Justice", item = 11815, slot = "trinket", tier = 3, stats = { damage = 1, aim = 4 } },
	briarwood = { name = "Briarwood Reed", item = 12930, slot = "trinket", tier = 3, stats = { heal = 2, damage = 1 } },
}
for key, item in pairs(Data.items) do item.key = key end
Champion.SLOTS = { "weapon", "chest", "trinket" }
Champion.SELL = { 15, 30, 60, 120 }
-- Chance in percent of each tier by danger 1 to 5.
Champion.LOOT = { { 85, 15, 0, 0 }, { 60, 38, 2, 0 }, { 35, 50, 15, 0 }, { 15, 50, 33, 2 }, { 5, 40, 47, 8 } }
Champion.LOOT_CHANCE = { 60, 65, 70, 80, 90 }
Champion.RECIPE_CHANCE = 45

---------------------------------------------------------------- weapon upgrades
-- once: lasts one mission. foes: who carries the recipe; recipes without it are known from the start.
Data.recipes = {
	{ id = "sharpening", name = "Solid Sharpening Stone", craft = "Blacksmithing", icon = "INV_Stone_SharpeningStone_03", once = true, cost = 15, fits = { blade = true, hammer = true }, stats = { damage = 1 } },
	{ id = "wizard_oil", name = "Wizard Oil", craft = "Enchanting", icon = "INV_Potion_104", once = true, cost = 15, fits = { staff = true }, stats = { damage = 1 } },
	{ id = "arrows", name = "Thorium Headed Arrows", craft = "Engineering", icon = "INV_Ammo_Arrow_02", once = true, cost = 15, fits = { bow = true }, stats = { damage = 1 } },
	{ id = "fiery", name = "Fiery Weapon", craft = "Enchanting", icon = "Spell_Fire_Immolation", foes = "trolls", cost = 90, stats = { burn = 100 } },
	{ id = "deadly_scope", name = "Deadly Scope", craft = "Engineering", icon = "INV_Misc_Spyglass_02", foes = "trolls", cost = 70, fits = { bow = true }, stats = { aim = 10 } },
	{ id = "agility", name = "Agility", craft = "Enchanting", icon = "Spell_Holy_BlessingOfAgility", foes = "furbolgs", cost = 80, stats = { crit = 8, dodge = 6 } },
	{ id = "elemental_stone", name = "Elemental Sharpening Stone", craft = "Blacksmithing", icon = "INV_Stone_02", foes = "furbolgs", once = true, cost = 30, fits = { blade = true, hammer = true }, stats = { damage = 1, crit = 15 } },
	{ id = "spellpower", name = "Spell Power", craft = "Enchanting", icon = "Spell_Holy_MagicalSentry", foes = "furbolgs", cost = 100, fits = { staff = true }, stats = { damage = 1, heal = 1 } },
	{ id = "crusader", name = "Crusader", craft = "Enchanting", icon = "Spell_Holy_SealOfMight", foes = "undead", cost = 110, stats = { killheal = 4 } },
	{ id = "icy_chill", name = "Icy Chill", craft = "Enchanting", icon = "Spell_Frost_FrostNova", foes = "undead", cost = 80, stats = { icy = 50 } },
	{ id = "sniper_scope", name = "Sniper Scope", craft = "Engineering", icon = "INV_Misc_Spyglass_03", foes = "undead", cost = 100, fits = { bow = true }, stats = { aim = 5, crit = 12 } },
}
Champion.Recipe = {}
for _, recipe in ipairs(Data.recipes) do Champion.Recipe[recipe.id] = recipe end

function Champion.Fits(recipe, item)
	local def = Data.items[item.key]
	return def.slot == "weapon" and (not recipe.fits or recipe.fits[def.type] or false)
end

function Champion.CanWear(class, item)
	local classes = Data.items[item.key].classes
	return not classes or classes[class] or false
end

---------------------------------------------------------------- sums
local WORDS = {
	{ "damage", "+%d damage" }, { "heal", "+%d healing" }, { "aim", "+%d aim" }, { "crit", "+%d crit" }, { "hp", "+%d health" },
	{ "armor", "+%d armor" }, { "dodge", "+%d dodge" }, { "move", "+%d movement" }, { "regen", "recover %d health a turn" },
	{ "burn", "hits burn for 1 damage a turn, twice" }, { "icy", "%d%% of hits chill" }, { "killheal", "a kill heals you for %d" },
}
function Champion.Describe(stats)
	local parts = {}
	for _, entry in ipairs(WORDS) do
		if stats[entry[1]] then parts[#parts + 1] = (entry[2]:find("%%d") and entry[2]:format(stats[entry[1]]) or entry[2]) end
	end
	return (table.concat(parts, ", "):gsub("^%l", string.upper))
end

-- Everything talents and gear add up to. Works on roster fighters and on battle units.
function Champion.Bonus(who)
	local total = {}
	local function add(stats) for key, value in pairs(stats or {}) do total[key] = (total[key] or 0) + value end end
	for id in pairs(who.talents or {}) do if talentById[id] then add(talentById[id].stats) end end
	for _, item in pairs(who.gear or {}) do
		if Data.items[item.key] then add(Data.items[item.key].stats) end
		if item.upgrade and Champion.Recipe[item.upgrade] then add(Champion.Recipe[item.upgrade].stats) end
		if item.coating and Champion.Recipe[item.coating] then add(Champion.Recipe[item.coating].stats) end
	end
	return total
end

-- The ability list, and each ability as this fighter casts it.
function Champion.Kit(class, who)
	local base = Data.fighters[class].abilities
	local list, kit = {}, {}
	local learned = {}
	for _, tree in ipairs(Data.talents[class] or {}) do
		for _, talent in ipairs(tree) do if who.talents and who.talents[talent.id] then learned[#learned + 1] = talent end end
	end
	for _, id in ipairs(base) do
		if id == "overwatch" then
			for _, talent in ipairs(learned) do if talent.grant then list[#list + 1] = talent.grant end end
		end
		list[#list + 1] = id
	end
	local bonus = Champion.Bonus(who)
	for _, id in ipairs(list) do
		local copy = {}
		for key, value in pairs(Data.abilities[id]) do copy[key] = value end
		local low, high = copy.damage and copy.damage[1], copy.damage and copy.damage[2]
		for _, talent in ipairs(learned) do
			for key, value in pairs(talent.mods and talent.mods[id] or {}) do
				if key == "damage" then low, high = low + value, high + value
				elseif type(value) == "table" then copy[key] = value
				else copy[key] = (copy[key] or 0) + value end
			end
		end
		if low then
			local healing = copy.kind == "heal" or copy.nova == "ally"
			local extra = (healing and bonus.heal or (copy.kind == "attack" or copy.kind == "charge") and bonus.damage) or 0
			copy.damage = { low + extra, high + extra }
		end
		if copy.cooldown and copy.cooldown <= 0 then copy.cooldown = nil end
		kit[id] = copy
	end
	return list, kit
end

-- Called when a unit enters battle and again when a saved battle is restored.
function Champion.Equip(unit)
	unit.abilities, unit.kit = Champion.Kit(unit.type, unit)
end

function Champion.Enter(unit, fighter)
	unit.talents, unit.gear = fighter.talents, fighter.gear
	Champion.Equip(unit)
	local bonus = Champion.Bonus(unit)
	for _, key in ipairs({ "armor", "crit", "dodge", "move" }) do unit[key] = unit[key] + (bonus[key] or 0) end
	unit.perks = {}
	for _, key in ipairs({ "regen", "ward", "enrages", "burn", "icy", "killheal" }) do unit.perks[key] = bonus[key] end
end
