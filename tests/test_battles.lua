-- Full battles with a simple scripted player: nothing may error, hang or break an invariant.
local ZC = {}
for _, file in ipairs({ "Rules", "Data", "Enemies", "Maps", "Trees", "Champion", "Battle", "Bosses", "AI", "Campaign", "Hall", "Stories", "Looks" }) do
	assert(loadfile(ROOT .. "/ZeppelinCommand/Game/" .. file .. ".lua"))("ZeppelinCommand", ZC)
end
local Rules, Data, Battle = ZC.Rules, ZC.Data, ZC.Battle

local _, _, run = assert(loadfile(ROOT .. "/tests/bot.lua"))(ZC)

-- every map, biome and enemy faction, with every class
local classes = { "warrior", "hunter", "mage", "priest", "paladin", "rogue", "shaman", "warlock", "druid" }
local maps, foes = { "ruins", "hollow", "graves", "canyon", "outpost" }, { "trolls", "furbolgs", "undead", "satyrs", "ogres", "silithid", "dwarves", "dragonkin" }
local score = {}
for seed = 1, 400 do
	math.randomseed(seed)
	local squad = {}
	for i = 1, 4 do squad[i] = { class = classes[(seed * 4 + i * 2) % 9 + 1], name = "F" .. i, display = 1, id = i } end
	local map, foe = maps[seed % 5 + 1], foes[math.floor(seed / 5) % 8 + 1]
	local b = Battle.New({ map = map, foes = foe, tribe = "X", squad = squad, enemies = ZC.Campaign.Force(2, foe), biome = Data.zones[seed % #Data.zones + 1].biome })
	run(b)
	assert(b.over, "battle " .. seed .. " never ended")
	for _, key in ipairs({ map, foe }) do
		score[key] = score[key] or { 0, 0 }
		score[key][1], score[key][2] = score[key][1] + (b.over == "victory" and 1 or 0), score[key][2] + 1
	end
end
for key, s in pairs(score) do print(("      %-9s %d/%d wins"):format(key, s[1], s[2])) end
