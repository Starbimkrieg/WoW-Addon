-- Every place of every zone, grown many times: it must be open, fair and playable. Then battles on them, and breaking cover.
local ZC = {}
for _, file in ipairs({ "Rules", "Data", "Enemies", "Maps", "Trees", "Champion", "Battle", "Bosses", "AI", "Campaign", "Hall", "Stories", "Looks" }) do
	assert(loadfile(ROOT .. "/ZeppelinCommand/Game/" .. file .. ".lua"))("ZeppelinCommand", ZC)
end
local Rules, Data, Battle = ZC.Rules, ZC.Data, ZC.Battle
local function count(map, test) local n = 0 for x = 1, map.width do for y = 1, map.height do local t = Rules.Tile(map, x, y) if t and test(t) then n = n + 1 end end end return n end

local zones = 0
for _, zone in ipairs(Data.zones) do
	if not zone.lair then
		zones = zones + 1
		local lands = {}
		assert(#Data.sites[zone.zone] == 5, zone.zone)
		for site, place in ipairs(Data.sites[zone.zone]) do
			assert(not lands[place[2]], zone.zone .. " has two alike") lands[place[2]] = true
			for seed = 1, 3 do
				local where = place[1] .. " " .. seed
				local layout = Data.Layout(zone, site, seed * 991)
				local again = Data.Layout(zone, site, seed * 991)
				assert(table.concat(layout.heights) == table.concat(again.heights) and table.concat(layout.props) == table.concat(again.props), "a seed grows the same place")
				local b = Battle.New({ layout = layout, biome = zone.biome, foes = zone.foes, tribe = zone.tribe })
				local map = b.map
				local size, things = count(map, function() return true end), count(map, function(t) return t.object end)
				assert(size >= 125 and size <= 0.8 * map.width * map.height, where .. ": not a square, and not tiny")
				assert(things > size * 0.12 and things < size * 0.34, where .. ": cover " .. things .. " of " .. size)
				local nodes = Rules.Flood(map, layout.squad[1][1], layout.squad[1][2], 99, function() end)
				local out = 0
				for x = 1, map.width do for y = 1, map.height do local t = Rules.Tile(map, x, y) if t and not t.object and t.ground ~= "water" and not nodes[Rules.Key(x, y)] then out = out + 1 end end end
				assert(out <= 4, where .. ": " .. out .. " tiles out of reach")
				for _, unit in ipairs(b.units) do
					assert(nodes[Rules.Key(unit.x, unit.y)], where .. ": " .. unit.name .. " is cut off")
					if unit.side == "enemy" then for _, mate in ipairs(b.units) do
						assert(mate.side == "enemy" or not Rules.HasLine(map, unit.x, unit.y, mate.x, mate.y) or Rules.Distance(unit.x, unit.y, mate.x, mate.y) > Rules.SIGHT, where .. ": seen at the start")
					end end
				end
			end
		end
	end
end
assert(zones == 19)

-- battles on them, half of them saved and restored on the way
local _, _, run = assert(loadfile(ROOT .. "/tests/bot.lua"))(ZC)
local classes = { "warrior", "hunter", "mage", "priest", "paladin", "rogue", "shaman", "warlock", "druid" }
local score, won, all = {}, 0, 0
for index, zone in ipairs(Data.zones) do
	if not zone.lair then for site, place in ipairs(Data.sites[zone.zone]) do for round = 1, 2 do
		local seed = index * 100 + site * 10 + round
		math.randomseed(seed)
		local squad = {}
		for i = 1, 4 do squad[i] = { class = classes[(seed * 4 + i * 2) % 9 + 1], name = "F" .. i, display = 1, id = i } end
		local b = Battle.New({ layout = Data.Layout(zone, site, seed), foes = zone.foes, tribe = "X", squad = squad, enemies = ZC.Campaign.Force(2, zone.foes), biome = zone.biome })
		if round % 2 == 0 then
			local tiles = count(b.map, function() return true end)
			b = Battle.Restore(b:Save())
			assert(count(b.map, function() return true end) == tiles, "holes survive saving")
		end
		run(b)
		assert(b.over, place[1] .. " never ended")
		local s = score[place[2]] or { 0, 0, 0 }
		score[place[2]], all = s, all + 1
		s[2], s[3] = s[2] + 1, s[3] + b.round
		if b.over == "victory" then s[1], won = s[1] + 1, won + 1 end
	end end end
end
for land, s in pairs(score) do print(("      %-10s %d/%d wins, %.1f rounds"):format(land, s[1], s[2], s[3] / s[2])) end
print(("      all places: %d/%d wins"):format(won, all))
assert(won / all > 0.55 and won / all < 0.92)

-- everything breaks, and stone breaks in stages
local b = Battle.New({ plain = true })
for x = 1, b.map.width do for y = 1, b.map.height do b.map.tiles[x][y] = { height = 0, ground = "grass" } end end
for kind, def in pairs(Data.objects) do
	assert(not def.breaks or Data.objects[def.breaks])
	local tile = b.map.tiles[5][5]
	tile.object = b:MakeObject(kind)
	b:DamageObject(5, 5, def.hp - 1)
	assert(def.hp == 1 or tile.object.kind == kind and tile.object.hp == 1, kind)
	tile.object = b:MakeObject(kind)
	b:DamageObject(5, 5, def.hp)
	assert((tile.object and tile.object.kind) == def.breaks, kind)
	tile.object = b:MakeObject(kind)
	b:DamageObject(5, 5, 99)
	assert(not tile.object, kind .. " is blown away")
end
-- attacking cover: from afar, and next to it with a blade
local tested = 0
for _, unit in ipairs(b.units) do
	if unit.side ~= "enemy" then
		for key, ability in pairs(Data.abilities) do
			if ability.kind == "attack" and tested < 99 and ability.damage and not ability.cooldown then
				unit.x, unit.y = 4, 5
				b.map.tiles[5][5].object = b:MakeObject("rock")
				b.map.tiles[9][5].object = b:MakeObject("rock")
				assert(b:CanShootObject(unit, ability, 5, 5), key .. " at arm's length")
				assert(not ability.melee or not b:CanShootObject(unit, ability, 9, 5), key .. " out of reach")
				tested = tested + 1
			end
		end
	end
end
assert(tested > 0)

-- a campaign visits all five places of a zone before one comes back, and threats of old saves still have a name
local visits = setmetatable({ data = {}, random = function(n) return math.random(n) end }, { __index = ZC.Campaign })
for _ = 1, 3 do
	local seen = {}
	for _ = 1, 5 do local site = visits:Site("Feralas") assert(not seen[site]) seen[site] = true end
end
assert(ZC.Campaign.Place({ zone = 1, map = "ruins" }) == Data.maps.ruins.name)
