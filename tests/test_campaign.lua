-- Campaign rules, saving, and whole campaigns played by the scripted player.
local ZC = {}
for _, file in ipairs({ "Rules", "Data", "Enemies", "Maps", "Trees", "Champion", "Battle", "Bosses", "AI", "Campaign", "Hall", "Stories", "Looks" }) do
	assert(loadfile(ROOT .. "/ZeppelinCommand/Game/" .. file .. ".lua"))("ZeppelinCommand", ZC)
end
local Data, Battle, Campaign = ZC.Data, ZC.Battle, ZC.Campaign
local _, play, run = assert(loadfile(ROOT .. "/tests/bot.lua"))(ZC)
local function eq(a, b, what) assert(a == b, (what or "") .. ": expected " .. tostring(b) .. ", got " .. tostring(a)) end

-- what WoW's saved variables do to a table: plain data only, no shared references
local function disk(value)
	local kind = type(value)
	if kind ~= "table" then
		assert(kind == "number" or kind == "string" or kind == "boolean", "cannot save a " .. kind)
		return value
	end
	assert(not getmetatable(value), "cannot save an object")
	local copy = {}
	for k, v in pairs(value) do copy[disk(k)] = disk(v) end
	return copy
end

math.randomseed(5)
local c = Campaign.New({ faction = "Horde", player = { name = "Me", class = "mage", race = "Troll", sex = 2 } })
eq(#c.data.roster, 1) eq(#c.data.threats, 2)
assert(c:Hire({ name = "Bob", class = "rogue", race = "Orc", sex = 2 }))
eq(c.data.gold, Campaign.START_GOLD - Campaign.HIRE_COST)
assert(not c:Hire({ name = "Bob", class = "rogue" }), "no one is hired twice")
c.data.gold = 10
assert(not c:Hire({ name = "Ann", class = "druid" }), "hiring costs gold")

-- a mission: travel takes days, the dead are gone for good, the living learn and heal
local threat = c.data.threats[1]
local day = c.data.day
assert(not c:CanLaunch(threat.id, {}) and not c:CanLaunch(threat.id, { c.data.roster[1].id, c.data.roster[1].id }))
local b = assert(c:Launch(threat.id, { c.data.roster[1].id, c.data.roster[2].id }))
eq(c.data.day, day + threat.travel)
assert(not c:CanLaunch(threat.id, { 1 }), "one mission at a time")
eq(#b.units, 2 + Campaign.Force(threat.danger, Data.zones[threat.zone].foes))
b.units[1].dead, b.units[1].hp, b.units[1].killer = true, 0, "Gurubashi Berserker"
b.units[2].hp, b.units[2].kills = 3, 4
b.over = "victory"
local gold = c.data.gold
local report = c:Finish(b)
eq(c.data.gold, gold + threat.gold) eq(#c.data.fallen, 1) eq(#c.data.roster, 1)
eq(c.data.fallen[1].name, "Me") eq(c.data.fallen[1].killer, "Gurubashi Berserker")
assert(c:IsKnown("Me") and not c:CanHire({ name = "Me" }), "the dead stay dead")
eq(report.raised[1].level, 2) assert(c.data.roster[1].recovering > 0)
eq(#c:Ready(), 0)
c:Advance(7)
eq(c.data.roster[1].recovering, 0, "healed")
eq(Campaign.Strength(c.data.roster[1]), 10, "level 2 rogue")

-- losing: ignored threats fill the dread meter; an empty crew with no gold ends it too
math.randomseed(9)
local idle = Campaign.New({ player = { name = "Me", class = "mage" } })
idle:Advance(400)
eq(idle.data.over, "dread") assert(idle.data.day < 80, "doom comes in reasonable time: day " .. idle.data.day)
idle = Campaign.New({})
idle.data.gold = 20
assert(idle:CheckLost() and idle.data.over == "crew")

-- saving mid-battle, at every kind of moment, changes nothing that follows
for seed = 1, 12 do
	math.randomseed(seed)
	local one = Battle.New({ biome = "fel", foes = "undead", tribe = "Scourge", map = ({ "ruins", "hollow", "graves" })[seed % 3 + 1],
		squad = { { class = "hunter", name = "A", id = 1 }, { class = "warlock", name = "B", id = 2 }, { class = "druid", name = "C", id = 3 }, { class = "paladin", name = "D", id = 4 } } })
	for _ = 1, seed % 4 do
		for _, u in ipairs(one:Living("player")) do play(u, one) end
		one:EndSide()
		if one.side == "enemy" then one:StepEnemy() end
		if seed % 2 == 0 then while one.side == "enemy" and not one.over do one:StepEnemy() end end
	end
	local two = Battle.Restore(disk(one:Save()))
	local function finish(battle)
		math.randomseed(seed)
		while battle.side == "enemy" and not battle.over do battle:StepEnemy() end
		run(battle)
		local line = { tostring(battle.over), battle.round }
		for _, u in ipairs(battle.units) do line[#line + 1] = u.name .. u.x .. "," .. u.y .. ":" .. u.hp .. ":" .. (u.kills or 0) end
		return table.concat(line, " ")
	end
	eq(finish(two), finish(one), "restored battle " .. seed)
end
c.data.mission = nil
local again = assert(Campaign.Load(disk(c.data)))
eq(again.data.day, c.data.day)
eq(Campaign.Load({ version = 99 }), nil)
c.data.hall.soulwell = 1
eq(Campaign.Load(disk(c.data)).data.gold, c.data.gold + 260, "the soulwell is refunded")
c.data.hall.soulwell = nil

-- whole campaigns
local classes = { "warrior", "hunter", "mage", "priest", "paladin", "rogue", "shaman", "warlock", "druid" }
local days, won, lost, dead, lasted = 0, 0, 0, 0, 0
local games, learned, capstones, crafted, built = 16, 0, 0, 0, 0
local assaults, lairs, lairDay, beaten = 0, 0, 0, 0
for seed = 1, games do
	math.randomseed(seed)
	local g = Campaign.New({ faction = "Alliance", player = { name = "Me", class = classes[seed % 9 + 1] } })
	local n, found = 0, nil
	while not g.data.over and g.data.day < 60 do
		while #g.data.roster < 7 do
			n = n + 1
			if not g:Hire({ name = "Recruit" .. n, class = classes[math.random(9)] }) then break end
		end
		for _, f in ipairs(g.data.roster) do
			while g:Points(f) > 0 do
				local open = {}
				for _, tree in ipairs(Data.talents[f.class] or {}) do for _, t in ipairs(tree) do if g:CanLearn(f, t.id) then open[#open + 1] = t end end end
				table.sort(open, function(a, b) if a.row ~= b.row then return a.row > b.row end return a.id < b.id end)
				assert(g:Learn(f, open[1].id))
				learned = learned + 1
				if open[1].row == 3 then capstones = capstones + 1 end
			end
			for i = #g.data.stash, 1, -1 do
				local item = g.data.stash[i]
				local slot = Data.items[item.key].slot
				if ZC.Champion.CanWear(f.class, item) and (not f.gear[slot] or Data.items[f.gear[slot].key].tier < Data.items[item.key].tier) then
					assert(g:Equip(f, item))
					break
				end
			end
		end
		if g.data.gold > 200 then
			local recipe = Data.recipes[math.random(#Data.recipes)]
			for _, entry in ipairs(g:Weapons(recipe)) do if g:Craft(recipe, entry.item) then crafted = crafted + 1 break end end
		end
		local plan = Data.hall[math.random(#Data.hall)]
		if (g:NextLevel(plan.id) or 9999) + 100 <= g.data.gold then assert(g:Build(plan.id)) built = built + 1 end
		local ready = g:Ready()
		table.sort(ready, function(a, b) if a.xp ~= b.xp then return a.xp > b.xp end return a.id < b.id end)
		local best
		for _, t in ipairs(g.data.threats) do if t.days and (not best or t.danger < best.danger) then best = t end end
		if g.data.lair then
			local xp = 0
			for i = 1, g:Seats() do xp = xp + (ready[i] and ready[i].xp or -50) end
			if xp / g:Seats() >= 40 or g.data.dread > 75 then best = g.data.threats[1] assaults = assaults + 1 end
			found = found or g.data.day
		end
		if best and (#ready >= 4 or (#ready >= 3 and (best.days or 9) <= 1)) then
			local squad = {}
			for i = 1, math.min(g:Seats(), #ready) do squad[i] = ready[i].id end
			local totems = g:Totems()
			g.data.totem = #totems > 0 and totems[math.random(#totems)].id or nil
			g.data.soulstone, g.data.blessing = squad[1], g:Fighter(squad[math.random(#squad)]).class
			local battle = g:Launch(best.id, squad)
			if battle then
				run(battle)
				if not battle.over then battle.over = "victory" end
				assert(g:Finish(battle))
			end
		else
			g:Advance(1)
		end
		disk(g.data)
		assert(#g.data.threats <= Campaign.THREATS_MAX + 1 and g.data.gold >= 0 and #g.data.roster <= Campaign.ROSTER_MAX)
	end
	days, won, lost, dead = days + g.data.day, won + g.data.tally.won, lost + g.data.tally.lost, dead + #g.data.fallen
	if found then lairs, lairDay = lairs + 1, lairDay + found end
	if g.data.over == "won" then beaten = beaten + 1 end
	if not g.data.over then lasted = lasted + 1 end
end
print(("      campaigns: %.0f days, %.1f won, %.1f lost, %.1f fallen each; %d/%d alive at day 60"):format(
	days / games, won / games, lost / games, dead / games, lasted, games))

print(("      lair found in %d, on day %.0f; %d assaults; campaigns won: %d"):format(lairs, lairDay / math.max(1, lairs), assaults, beaten))
print(("      per campaign: %.1f talents, %.1f capstones, %.1f crafts, %.1f hall upgrades"):format(learned / games, capstones / games, crafted / games, built / games))

-- gear through a mission: coatings are spent, the dead's gear comes home only after a win
for _, result in ipairs({ "victory", "defeat" }) do
	math.randomseed(2)
	local g = Campaign.New({ player = { name = "Me", class = "warrior" } })
	g.data.gold = 1000
	local mate = g:Hire({ name = "Sham", class = "shaman" })
	local sword, staff = g:Find("dalrend"), g:Find("headmaster")
	assert(not g:Equip(mate, sword) and g:Equip(g.data.roster[1], sword) and g:Equip(mate, staff))
	eq(#g.data.stash, 0)
	assert(g:Craft(ZC.Champion.Recipe.sharpening, sword) and not g:Craft(ZC.Champion.Recipe.sharpening, staff))
	assert(not g:Craft(ZC.Champion.Recipe.crusader, sword), "unknown recipe")
	g.data.recipes.crusader = true
	assert(g:Craft(ZC.Champion.Recipe.crusader, sword) and sword.upgrade == "crusader")
	eq(g.data.gold, 1000 - 50 - 15 - 110)
	local fight = g:Launch(g.data.threats[1].id, { 1, mate.id })
	eq(sword.coating, nil, "used up")
	eq(fight:Ability(fight.units[1], "heroic_strike").damage[1], 4 + 1 + 1, "sword and stone")
	eq(fight.units[1].crit, 10 + 8)
	local copy = Battle.Restore(disk(fight:Save()))
	eq(copy:Ability(copy.units[1], "heroic_strike").damage[1], 6, "after a logout")
	eq(copy.units[1].crit, 18)
	fight.units[1].dead, fight.units[1].hp, fight.over = true, 0, result
	if result == "defeat" then fight.units[2].dead = true end
	g:Finish(fight)
	local kept = false
	for _, item in ipairs(g.data.stash) do kept = kept or item == sword end
	eq(kept, result == "victory", result)
end

-- an old save without gear still loads
local old = disk(Campaign.New({ player = { name = "Me", class = "druid" } }).data)
old.stash, old.recipes, old.nextItem, old.roster[1].talents, old.roster[1].gear = nil, nil, nil, nil, nil
old = Campaign.Load(old)
old.data.roster[1].xp = 12
eq(old:Points(old.data.roster[1]), 2)
assert(not old:Learn(old.data.roster[1], "starfall") and not old:Learn(old.data.roster[1], "vengeance") and old:Learn(old.data.roster[1], "imp_wrath") and old:Learn(old.data.roster[1], "vengeance"))
eq(old:Points(old.data.roster[1]), 0)
