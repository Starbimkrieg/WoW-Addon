-- What makes one fighter different from the next: talents, gear and weapon upgrades.
-- Everything here is content plus the sums that turn it into battle numbers.
local _, ZC = ...
local Data = ZC.Data
local Champion = {}
ZC.Champion = Champion

-- Points needed in a tree before its rows open. The trees themselves are in Trees.lua.
Champion.NEEDS = { 0, 1, 3 }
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
Champion.RECIPE_CHANCE = 60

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
	{ id = "crusader", name = "Crusader", craft = "Enchanting", icon = "Spell_Holy_SealOfMight", foes = "undead", cost = 110, stats = { killheal = 2, zeal = 2 } },
	{ id = "icy_chill", name = "Icy Chill", craft = "Enchanting", icon = "Spell_Frost_FrostNova", foes = "undead", cost = 80, stats = { icy = 50 } },
	{ id = "sniper_scope", name = "Sniper Scope", craft = "Engineering", icon = "INV_Misc_Spyglass_03", foes = "undead", cost = 100, fits = { bow = true }, stats = { aim = 5, crit = 12 } },
	{ id = "demonslaying", name = "Demonslaying", craft = "Enchanting", icon = "Spell_Holy_TurnUndead", foes = "satyrs", cost = 90, stats = { aim = 6, crit = 8 } },
	{ id = "impact", name = "Superior Impact", craft = "Enchanting", icon = "Ability_ThunderBolt", foes = "ogres", cost = 130, fits = { blade = true, hammer = true }, stats = { damage = 1 } },
	{ id = "hive_poison", name = "Hive Venom", craft = "Alchemy", icon = "Ability_Poisons", foes = "silithid", once = true, cost = 30, fits = { blade = true, bow = true }, stats = { damage = 1, icy = 40 } },
	{ id = "accurascope", name = "Biznicks Accurascope", craft = "Engineering", icon = "INV_Misc_Spyglass_02", foes = "dwarves", cost = 140, fits = { bow = true }, stats = { aim = 8, damage = 1 } },
	{ id = "healing_power", name = "Healing Power", craft = "Enchanting", icon = "Spell_Holy_GreaterHeal", foes = "dragonkin", cost = 90, fits = { staff = true }, stats = { heal = 2, hp = 1 } },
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
	{ "burn", "hits burn for 1 damage a turn, twice" }, { "icy", "%d%% of hits chill" }, { "killheal", "a kill heals you for %d" }, { "zeal", "after a kill your next attack deals +%d damage" },
}
function Champion.Describe(stats)
	local parts = {}
	for _, entry in ipairs(WORDS) do
		if stats[entry[1]] then parts[#parts + 1] = (entry[2]:find("%%d") and entry[2]:format(stats[entry[1]]) or entry[2]) end
	end
	return (table.concat(parts, ", "):gsub("^%l", string.upper))
end

-- Everything talents and gear add up to. Works on roster fighters and on battle units.
-- against: the kind of enemy they face, for traits that only count against some. A battle unit knows its own.
function Champion.Bonus(who, against)
	against = against or who.against
	local total = {}
	local function add(stats) for key, value in pairs(stats or {}) do total[key] = (total[key] or 0) + value end end
	for id in pairs(who.talents or {}) do if talentById[id] then add(talentById[id].stats) end end
	for _, item in pairs(who.gear or {}) do
		if Data.items[item.key] then add(Data.items[item.key].stats) end
		if item.upgrade and Champion.Recipe[item.upgrade] then add(Champion.Recipe[item.upgrade].stats) end
		if item.coating and Champion.Recipe[item.coating] then add(Champion.Recipe[item.coating].stats) end
	end
	for _, trait in ipairs(who.traits or {}) do
		if Data.traits[trait.id] and (not trait.foes or trait.foes == against) then add(Data.traits[trait.id].stats) end
	end
	add(who.party) -- the totem and blessing of this mission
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
			if not healing then extra = extra + (bonus.fire or 0) end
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
	unit.talents, unit.gear, unit.level = fighter.talents, fighter.gear, fighter.level or 1
	unit.party, unit.soulstone = fighter.party, fighter.soulstone
	unit.traits, unit.against = fighter.traits, fighter.against
	Champion.Equip(unit)
	local bonus = Champion.Bonus(unit)
	for _, key in ipairs({ "armor", "crit", "dodge", "move" }) do unit[key] = unit[key] + (bonus[key] or 0) end
	unit.perks = {}
	for _, key in ipairs({ "regen", "ward", "enrages", "burn", "icy", "killheal", "zeal", "siphon", "shatter", "pet", "thorns",
		"cornered", "singed", "fireproof", "lone", "watchful", "heights", "giantkiller" }) do unit.perks[key] = bonus[key] end
end
