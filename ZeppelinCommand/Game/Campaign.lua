-- The campaign: days, threats on the map, the roster, and everyone who did not come back.
-- All state is plain data in self.data, which is exactly what gets saved.
local _, ZC = ...
local Data, Battle, Champion = ZC.Data, ZC.Battle, ZC.Champion
local Campaign = {}
Campaign.__index = Campaign
ZC.Campaign = Campaign

local floor, max, min, ceil = math.floor, math.max, math.min, math.ceil

Campaign.VERSION = 1
Campaign.START_GOLD = 300
Campaign.HIRE_COST = 50
Campaign.ROSTER_MAX = 12
Campaign.SQUAD_MAX = 4
Campaign.DREAD_MAX = 100
Campaign.THREATS_MAX = 4
Campaign.LEVELS = { 0, 5, 12, 21, 32, 46, 62, 80 } -- experience needed for levels 1 to 8

-- player: { name, class, race, sex }, your own character, who joins for free.
function Campaign.New(options)
	local self = setmetatable({ random = options.random or math.random }, Campaign)
	self.data = {
		version = Campaign.VERSION, faction = options.faction == "Horde" and "Horde" or "Alliance",
		day = 1, gold = Campaign.START_GOLD, dread = 0, nextId = 1, nextThreat = 2,
		roster = {}, fallen = {}, threats = {}, news = {},
		stash = {}, recipes = {}, nextItem = 1, hall = {},
		tally = { won = 0, lost = 0, ignored = 0, kills = 0 },
	}
	if options.player then self:Enlist(options.player, true) end
	self:News("The zeppelin is fueled and waiting. Recruit a crew and answer the calls for help.")
	self:SpawnThreat()
	self:SpawnThreat()
	return self
end

function Campaign.Load(data, random)
	if type(data) ~= "table" or data.version ~= Campaign.VERSION then return nil end
	-- Campaigns begun before 0.3 have no gear yet.
	data.stash, data.recipes, data.nextItem = data.stash or {}, data.recipes or {}, data.nextItem or 1
	data.hall = data.hall or {} -- nor a hall before 0.5
	for _, fighter in ipairs(data.roster) do fighter.talents, fighter.gear = fighter.talents or {}, fighter.gear or {} end
	return setmetatable({ data = data, random = random or math.random }, Campaign)
end

function Campaign:News(text, color)
	local news = self.data.news
	table.insert(news, 1, { day = self.data.day, text = text, color = color })
	while #news > 40 do table.remove(news) end
end

---------------------------------------------------------------- roster
function Campaign.LevelFor(xp)
	local level = 1
	for i, needed in ipairs(Campaign.LEVELS) do if xp >= needed then level = i end end
	return level
end

-- Health and aim for a fighter at their level, with talents and gear.
function Campaign.Strength(fighter)
	local def = Data.fighters[fighter.class]
	local level = Campaign.LevelFor(fighter.xp)
	local bonus = Champion.Bonus(fighter)
	return def.hp + (level - 1) + (bonus.hp or 0), def.aim + (level - 1) * 3 + (bonus.aim or 0), level
end

function Campaign:Fighter(id)
	for _, fighter in ipairs(self.data.roster) do if fighter.id == id then return fighter end end
end

-- recruit: { name, class = "warrior", race = "Orc", sex = 2 or 3 }
function Campaign:Enlist(recruit, isPlayer)
	local fighter = {
		id = self.data.nextId, name = recruit.name, class = recruit.class, race = recruit.race, sex = recruit.sex,
		guid = recruit.guid,
		xp = 0, kills = 0, missions = 0, recovering = 0, talents = {}, gear = {}, joined = self.data.day, isPlayer = isPlayer or nil,
	}
	self.data.nextId = fighter.id + 1
	table.insert(self.data.roster, fighter)
	return fighter
end

-- Someone already serving, or dead, cannot sign up again.
function Campaign:IsKnown(name)
	for _, list in ipairs({ self.data.roster, self.data.fallen }) do
		for _, fighter in ipairs(list) do if fighter.name == name then return true end end
	end
	return false
end

function Campaign:CanHire(recruit)
	if self.data.over then return false, "The campaign is over" end
	if self.data.mission then return false, "The squad is away" end
	if self:IsKnown(recruit.name) then return false, "Already known to you" end
	if #self.data.roster >= Campaign.ROSTER_MAX then return false, "The bunks are full" end
	if self.data.gold < Campaign.HIRE_COST then return false, "Not enough gold" end
	return true
end

function Campaign:Hire(recruit)
	if not self:CanHire(recruit) then return nil end
	self.data.gold = self.data.gold - Campaign.HIRE_COST
	local fighter = self:Enlist(recruit)
	fighter.xp = self:Training()
	self:News(fighter.name .. " signs on as a " .. Data.fighters[fighter.class].title:lower() .. ".", "good")
	return fighter
end

function Campaign:Ready()
	local list = {}
	for _, fighter in ipairs(self.data.roster) do
		if fighter.recovering <= 0 then list[#list + 1] = fighter end
	end
	return list
end

---------------------------------------------------------------- talents
-- One point for every level after the first.
function Campaign:Points(fighter)
	if not Data.talents[fighter.class] then return 0 end
	local spent = 0
	for _ in pairs(fighter.talents) do spent = spent + 1 end
	return Campaign.LevelFor(fighter.xp) - 1 - spent
end

function Campaign:CanLearn(fighter, id)
	local talent = Champion.Talent[id]
	if not talent or talent.class ~= fighter.class then return false, "Not for this class" end
	if fighter.talents[id] then return false, "Learned" end
	local inTree = 0
	for known in pairs(fighter.talents) do if Champion.Talent[known].tree == talent.tree then inTree = inTree + 1 end end
	local needed = Champion.NEEDS[talent.row]
	if inTree < needed then return false, ("Needs %d %s in %s"):format(needed, needed == 1 and "point" or "points", Data.talents[fighter.class][talent.tree].name) end
	if self:Points(fighter) <= 0 then return false, "No talent points: a fighter earns one per level" end
	return true
end

function Campaign:Learn(fighter, id)
	if not self:CanLearn(fighter, id) then return false end
	fighter.talents[id] = true
	return true
end

---------------------------------------------------------------- gear
function Campaign:Find(key)
	local item = { id = self.data.nextItem, key = key }
	self.data.nextItem = item.id + 1
	table.insert(self.data.stash, item)
	return item
end

local function take(list, item)
	for i, other in ipairs(list) do if other == item then return table.remove(list, i) end end
end

function Campaign:Equip(fighter, item)
	if not Champion.CanWear(fighter.class, item) or not take(self.data.stash, item) then return false end
	local slot = Data.items[item.key].slot
	self:Unequip(fighter, slot)
	fighter.gear[slot] = item
	return true
end

function Campaign:Unequip(fighter, slot)
	local item = fighter.gear[slot]
	if not item then return false end
	fighter.gear[slot] = nil
	table.insert(self.data.stash, item)
	return true
end

function Campaign:Sell(item)
	if not take(self.data.stash, item) then return false end
	self.data.gold = self.data.gold + Champion.SELL[Data.items[item.key].tier]
	return true
end

---------------------------------------------------------------- the workshop
function Campaign:Knows(recipe) return not recipe.foes or self.data.recipes[recipe.id] or false end

-- Every weapon the crew owns, with who carries it.
function Campaign:Weapons(recipe)
	local list = {}
	local function add(item, fighter)
		if item and Data.items[item.key].slot == "weapon" and (not recipe or Champion.Fits(recipe, item)) then
			list[#list + 1] = { item = item, fighter = fighter }
		end
	end
	for _, fighter in ipairs(self.data.roster) do add(fighter.gear.weapon, fighter) end
	for _, item in ipairs(self.data.stash) do add(item) end
	return list
end

function Campaign:CanCraft(recipe, item)
	if not self:Knows(recipe) then return false, "Recipe not found yet" end
	if not Champion.Fits(recipe, item) then return false, "Doesn't fit this weapon" end
	if (recipe.once and item.coating or not recipe.once and item.upgrade) == recipe.id then return false, "Already on it" end
	if self.data.gold < self:Price(recipe) then return false, "Not enough gold" end
	return true
end

-- A new upgrade replaces the old one; a one-mission coating sits beside it.
function Campaign:Craft(recipe, item)
	if not self:CanCraft(recipe, item) then return false end
	self.data.gold = self.data.gold - self:Price(recipe)
	item[recipe.once and "coating" or "upgrade"] = recipe.id
	return true
end

-- What a won mission turns up: gear someone in the crew can use, and perhaps a recipe.
function Campaign:Loot(threat, report)
	if self.random(100) <= Champion.LOOT_CHANCE[threat.danger] + self:Fortune() then
		local roll, tier = min(100, self.random(100) + self:Fortune()), 1
		for i, chance in ipairs(Champion.LOOT[threat.danger]) do
			if roll <= chance then tier = i break end
			roll = roll - chance
		end
		local list = {}
		while #list == 0 and tier >= 1 do
			for key, def in pairs(Data.items) do
				if def.tier == tier then
					local usable = not def.classes
					for _, fighter in ipairs(self.data.roster) do usable = usable or def.classes[fighter.class] end
					if usable then list[#list + 1] = key end
				end
			end
			tier = tier - 1
		end
		if #list > 0 then
			table.sort(list)
			local item = self:Find(list[self.random(#list)])
			report.item = item.key
			self:News("Found: " .. Data.items[item.key].name .. ".", "good")
		end
	end
	local foes, unknown = Data.zones[threat.zone].foes, {}
	for _, recipe in ipairs(Data.recipes) do
		if recipe.foes == foes and not self:Knows(recipe) then unknown[#unknown + 1] = recipe end
	end
	if #unknown > 0 and self.random(100) <= Champion.RECIPE_CHANCE then
		local recipe = unknown[self.random(#unknown)]
		self.data.recipes[recipe.id] = true
		report.recipe = recipe.id
		self:News("Recipe learned: " .. recipe.name .. " (" .. recipe.craft .. ").", "good")
	end
end

---------------------------------------------------------------- threats
function Campaign:Threat(id)
	for i, threat in ipairs(self.data.threats) do if threat.id == id then return threat, i end end
end

function Campaign:SpawnThreat()
	local data = self.data
	if #data.threats >= Campaign.THREATS_MAX then return end
	local open = {}
	for i, zone in ipairs(Data.zones) do
		local busy = false
		for _, threat in ipairs(data.threats) do if threat.zone == i then busy = true end end
		if not busy then open[#open + 1] = i end
	end
	if #open == 0 then return end
	local index = open[self.random(#open)]
	local zone = Data.zones[index]
	local danger = max(1, min(5, 1 + floor((data.day - 1) / 12) + self.random(0, 1) - (data.day <= 4 and 1 or 0)))
	local home = Data.home[data.faction]
	local distance = ((zone.x - home.x) ^ 2 + (zone.y - home.y) ^ 2) ^ 0.5
	local maps = { "ruins", "hollow", "graves" }
	local threat = {
		id = data.nextId, zone = index, title = zone.titles[self.random(#zone.titles)],
		danger = danger, map = maps[self.random(#maps)], travel = distance < 0.25 and 1 or distance < 0.5 and 2 or 3,
		days = self.random(6, 9) + 2 * self:Level("scrying"), gold = 40 + danger * 25 + self.random(0, 4) * 5,
	}
	data.nextId = data.nextId + 1
	table.insert(data.threats, threat)
	self:News(zone.zone .. ": " .. threat.title .. ".", "warn")
	return threat
end

-- danger 1..5 to enemy count and level.
function Campaign.Force(danger)
	return ({ 4, 5, 5, 6, 6 })[danger], ({ 1, 2, 4, 5, 7 })[danger]
end

function Campaign.DreadFor(danger) return 8 + danger * 3 end

---------------------------------------------------------------- time
function Campaign:Advance(days, locked)
	local data = self.data
	for _ = 1, days do
		if data.over then return end
		data.day = data.day + 1
		data.gold = data.gold + self:Income()
		if (data.soulWait or 0) > 0 then data.soulWait = data.soulWait - 1 end
		for _, fighter in ipairs(data.roster) do
			if fighter.recovering > 0 then
				fighter.recovering = fighter.recovering - 1
				if fighter.recovering == 0 then self:News(fighter.name .. " is back on their feet.", "good") end
			end
		end
		for i = #data.threats, 1, -1 do
			local threat = data.threats[i]
			if threat.id ~= locked then
				threat.days = threat.days - 1
				if threat.days <= 0 then
					table.remove(data.threats, i)
					data.tally.ignored = data.tally.ignored + 1
					local rise = Campaign.DreadFor(threat.danger)
					data.dread = min(Campaign.DREAD_MAX, data.dread + rise)
					self:News(("No one came to %s. Dread rises by %d."):format(Data.zones[threat.zone].zone, rise), "bad")
				end
			end
		end
		data.nextThreat = data.nextThreat - 1
		if data.nextThreat <= 0 or #data.threats == 0 then
			self:SpawnThreat()
			data.nextThreat = self.random(2, 4)
		end
		self:CheckLost()
	end
end

function Campaign:CheckLost()
	local data = self.data
	if data.over then return true end
	if data.dread >= Campaign.DREAD_MAX then
		data.over = "dread"
		self:News("Azeroth has lost hope. The campaign is over.", "bad")
	elseif #data.roster == 0 and data.gold < Campaign.HIRE_COST then
		data.over = "crew"
		self:News("No crew and no gold to hire one. The campaign is over.", "bad")
	end
	return data.over ~= nil
end

---------------------------------------------------------------- missions
function Campaign:CanLaunch(threatId, squad)
	local data = self.data
	if data.over or data.mission then return false, "Not now" end
	if not self:Threat(threatId) then return false, "That threat has passed" end
	if #squad == 0 then return false, "Choose a squad" end
	if #squad > self:Seats() then return false, "No seats left" end
	local seen = {}
	for _, id in ipairs(squad) do
		local fighter = self:Fighter(id)
		if not fighter or fighter.recovering > 0 or seen[id] then return false, "Someone can't go" end
		seen[id] = true
	end
	return true
end

-- Flies out and returns the battle. look(fighter) gives the display ID for a fighter.
function Campaign:Launch(threatId, squad, look)
	if not self:CanLaunch(threatId, squad) then return nil end
	local data = self.data
	local threat = self:Threat(threatId)
	self:Advance(self:Travel(threat), threatId)
	if data.over then return nil end
	data.mission = { threat = threatId, squad = squad }
	local fighters, support = {}, self:Support(squad)
	local party = support.stats
	for i, id in ipairs(squad) do
		local fighter = self:Fighter(id)
		local hp, aim, level = Campaign.Strength(fighter)
		fighters[i] = { id = id, class = fighter.class, name = fighter.name, isPlayer = fighter.isPlayer,
			maxHp = hp + (party.hp or 0), aim = aim + (party.aim or 0), party = party, soulstone = support.soulstone == id or nil, level = level, display = look and look(fighter) or 0, talents = {}, gear = {} }
		for id in pairs(fighter.talents) do fighters[i].talents[id] = true end
		for slot, item in pairs(fighter.gear) do
			fighters[i].gear[slot] = { key = item.key, upgrade = item.upgrade, coating = item.coating }
			item.coating = nil -- used up by this mission
		end
	end
	local zone = Data.zones[threat.zone]
	local enemies, level = Campaign.Force(threat.danger)
	return Battle.New({
		squad = fighters, support = support, map = threat.map, biome = zone.biome, foes = zone.foes, tribe = zone.tribe,
		enemies = enemies, level = level, random = self.random, place = Data.maps[threat.map].name .. ", " .. zone.zone,
	})
end

-- Books the finished battle. Returns a summary for the results screen.
function Campaign:Finish(battle)
	local data = self.data
	local mission = data.mission
	if not mission or not battle.over then return nil end
	data.mission = nil
	local threat, index = self:Threat(mission.threat)
	local zone = Data.zones[threat.zone].zone
	local won = battle.over == "victory"
	local report = { won = won, zone = zone, gold = 0, dread = 0, fallen = {}, raised = {}, wounded = {} }
	table.remove(data.threats, index)

	for _, unit in ipairs(battle.units) do
		local fighter = unit.fighter and self:Fighter(unit.fighter)
		if fighter then
			fighter.kills = fighter.kills + (unit.kills or 0)
			data.tally.kills = data.tally.kills + (unit.kills or 0)
			fighter.missions = fighter.missions + 1
			if unit.soulUsed then data.soulWait, data.soulstone = Campaign.SOUL_DAYS, nil end
			if unit.dead then
				for i, other in ipairs(data.roster) do if other == fighter then table.remove(data.roster, i) break end end
				fighter.died, fighter.where, fighter.killer = data.day, zone, unit.killer or "the flames"
				-- Their gear comes home only if somebody is left to carry it.
				if won then for _, slot in ipairs(Champion.SLOTS) do self:Unequip(fighter, slot) end end
				fighter.gear = {}
				table.insert(data.fallen, 1, fighter)
				report.fallen[#report.fallen + 1] = fighter.name
				self:News(("%s fell in %s, slain by %s."):format(fighter.name, zone, fighter.killer), "bad")
			else
				local before = Campaign.LevelFor(fighter.xp)
				fighter.xp = fighter.xp + (won and 3 or 1) + (unit.kills or 0) * 2
				local after = Campaign.LevelFor(fighter.xp)
				if after > before then report.raised[#report.raised + 1] = { name = fighter.name, level = after } end
				if unit.hp < unit.maxHp then
					fighter.recovering = ceil((unit.maxHp - unit.hp) / unit.maxHp * self:Healing())
					report.wounded[#report.wounded + 1] = { name = fighter.name, days = fighter.recovering }
				end
			end
		end
	end
	if won then
		report.gold, report.dread = threat.gold, -min(data.dread, 4 + threat.danger * 2)
		data.gold = data.gold + report.gold
		data.tally.won = data.tally.won + 1
		self:Loot(threat, report)
		self:News(("%s is safe again. %d gold earned."):format(zone, report.gold), "good")
	else
		report.dread = Campaign.DreadFor(threat.danger)
		data.tally.lost = data.tally.lost + 1
		self:News(("The squad sent to %s never returned. Dread rises by %d."):format(zone, report.dread), "bad")
	end
	data.dread = max(0, min(Campaign.DREAD_MAX, data.dread + report.dread))
	self:CheckLost()
	report.over = data.over
	return report
end
