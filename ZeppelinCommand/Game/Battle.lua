-- Battle state and every action in it. State changes at once; each change also pushes an
-- event, and the UI replays those events at its own pace. Events carry their own numbers.
local _, ZC = ...
local Rules, Data = ZC.Rules, ZC.Data
local Battle = {}
Battle.__index = Battle
Battle.EXECUTION = 8 -- the round in which a captive is killed
ZC.Battle = Battle

local floor, ceil, max, min, abs = math.floor, math.ceil, math.max, math.min, math.abs

---------------------------------------------------------------- setup
-- options:
--   map, biome: keys into Data.maps and Data.biomes
--   layout: a battlefield from Data.Layout, in place of map
--   squad: list of fighters { class = key, name, hp, maxHp, aim, display, id, isPlayer }, up to five
--   foes, tribe: key into Data.foes, and the name in front of each enemy's title
--   support: { totem, blessing, water, haste } from the guild hall
--   enemies, level: how many enemies, and how seasoned (1 is normal). elites: how many have a trait from Data.elites
--   mission: key into Data.missions. captive: who to rescue, like a squad member. boss: key into Data.bosses
--   affixes: list of ids from Data.affixes
--   deploy: wait for the squad to be placed first
--   random: function like math.random. plain: no clutter changes.
function Battle.New(options)
	options = options or {}
	local self = setmetatable({}, Battle)
	self.random = options.random or math.random
	self.events, self.units, self.traps = {}, {}, {}
	self.side, self.round = "player", 1
	self.podAwake = {}
	self.uses = 0
	self.stats = { damage = 0, kills = 0, shots = 0, hits = 0 }
	self.mapKey = options.map or "ruins"
	self.biome = options.biome or "jungle"
	self.foes, self.tribe = options.foes or "trolls", options.tribe or "Gurubashi"
	local source = options.layout or Data.maps[self.mapKey]
	self.layout = options.layout
	self.place = options.place or source.name

	-- Random clutter may not wall anyone off; reroll, then fall back to the plain map.
	for attempt = 1, 20 do
		self:BuildMap(source, options.plain or attempt == 20)
		if self:Connected(source) then break end
	end

	local squad = options.squad
	if not squad then
		squad = {}
		for i, id in ipairs(Data.squad) do
			local look = Data.fighters[id][options.faction == "Horde" and "Horde" or "Alliance"]
			squad[i] = { class = id, name = look.name, display = look.display }
		end
	end
	for i, fighter in ipairs(squad) do
		local unit = self:AddUnit(fighter.class, "player", source.squad[i][1], source.squad[i][2])
		unit.name, unit.display = fighter.name, fighter.display
		unit.fighter, unit.isPlayer = fighter.id, fighter.isPlayer
		unit.maxHp = fighter.maxHp or unit.maxHp
		unit.hp = fighter.hp or unit.maxHp
		unit.aim = fighter.aim or unit.aim
		unit.kills = 0
		ZC.Champion.Enter(unit, fighter)
	end

	self.level, self.mission, self.boss = options.level or 1, options.mission or "clear", options.boss
	self.affixes, self.pools = options.affixes, {}
	local count = options.enemies or 5
	if self:Has("teeming") then count = Battle.Teem(count) end
	if self.mission == "hold" then
		-- Half of them now, the rest in two waves with one more in each.
		local later = floor(count / 2)
		count = count - later
		self.waves = { { round = 3, count = floor(later / 2) + 1 }, { round = 5, count = ceil(later / 2) + 1 } }
	end
	local group = {}
	for i = 1, count do
		local pod = (i - 1) % 2 + 1
		local slot = source.pods[pod][floor((i + 1) / 2)] or source.pods[pod][1]
		local x, y = self:FreeSpot(slot[1], slot[2])
		group[i] = self:AddFoe(self:Order(i), x, y)
		group[i].pod = pod
	end
	self.elites = options.elites or 0
	self:Promote(group, self.waves and ceil(self.elites / 2) or self.elites)
	if self.mission == "rescue" then
		local x, y = self:FreeSpot(source.pods[2][3][1], source.pods[2][3][2])
		local who = options.captive
		local unit = self:AddUnit(who.class, "player", x, y)
		unit.name, unit.display, unit.maxHp, unit.hp, unit.aim = who.name, who.display or 0, who.maxHp or unit.maxHp, who.maxHp or unit.maxHp, who.aim or unit.aim
		unit.guest, unit.kills, unit.ap, unit.status.bound = true, 0, 0, true
		ZC.Champion.Enter(unit, { talents = {}, gear = {}, level = who.level })
	elseif self.mission == "ritual" then
		local x, y = self:FreeSpot(source.pods[2][1][1], source.pods[2][1][2])
		local stone = self:AddFoe("ritual_stone", x, y)
		stone.awake, stone.name = true, stone.def.title
	end
	if self.boss then
		local boss = self:AddFoe(Data.bosses[self.boss].unit, source.boss[1], source.boss[2])
		boss.pod, boss.name = 3, Data.bosses[self.boss].name
		for _, who in ipairs(Data.bosses[self.boss].court or {}) do
			local friend = self:AddFoe(who[1], self:FreeSpot(who[2], who[3]))
			friend.pod, friend.name = 3, friend.def.title
		end
	end
	local support = options.support or {}
	self.totem, self.blessing, self.water = support.totem, support.blessing, support.water
	if support.haste then for _, unit in ipairs(self:Living("player")) do unit.ap = 3 end end
	self.deploying = options.deploy or nil
	self:UpdateSight()
	return self
end

---------------------------------------------------------------- saving
-- Plain data only: no functions, and nothing that belongs to Data.
function Battle:Save()
	local saved = {}
	for _, key in ipairs({ "side", "round", "podAwake", "stats", "mapKey", "biome", "foes", "tribe", "place", "over", "totem", "blessing", "water", "level", "mission", "boss", "waves", "uses", "elites", "entered", "deploying", "marked", "markedDamage", "affixes", "pools", "layout" }) do
		saved[key] = self[key]
	end
	saved.units, saved.traps, saved.tiles = {}, {}, {}
	saved.width, saved.height = self.map.width, self.map.height
	for i, unit in ipairs(self.units) do
		local copy = {}
		for key, value in pairs(unit) do
			if key ~= "def" and key ~= "abilities" and key ~= "kit" then copy[key] = value end
		end
		saved.units[i] = copy
	end
	for key, trap in pairs(self.traps) do
		saved.traps[key] = { x = trap.x, y = trap.y, side = trap.side, ability = trap.ability.id, owner = trap.owner and trap.owner.id }
	end
	for x = 1, self.map.width do
		saved.tiles[x] = {}
		for y = 1, self.map.height do
			local tile = self.map.tiles[x][y]
			if tile then
				saved.tiles[x][y] = { height = tile.height, ground = tile.ground, fire = tile.fire,
					object = tile.object and tile.object.kind, hp = tile.object and tile.object.hp }
			end
		end
	end
	return saved
end

function Battle.Restore(saved, random)
	local self = setmetatable({}, Battle)
	for key, value in pairs(saved) do self[key] = value end
	self.uses, self.elites = self.uses or 0, self.elites or 0
	self.pools = self.pools or {}
	self.tiles, self.width, self.height = nil, nil, nil
	self.random, self.events = random or math.random, {}
	self.source = self.layout or Data.maps[self.mapKey]
	self.map = { width = saved.width or #saved.tiles, height = saved.height or #saved.tiles[1], tiles = {} }
	for x = 1, self.map.width do
		self.map.tiles[x] = {}
		for y = 1, self.map.height do
			local tile = saved.tiles[x][y]
			local copy = tile and { height = tile.height, ground = tile.ground, fire = tile.fire }
			if tile and tile.object then
				copy.object = self:MakeObject(tile.object)
				copy.object.hp = tile.hp
			end
			self.map.tiles[x][y] = copy
		end
	end
	self.units = {}
	for i, copy in ipairs(saved.units) do
		local unit = {}
		for key, value in pairs(copy) do unit[key] = value end
		unit.def = Data.fighters[unit.type]
		unit.abilities = unit.def.abilities
		if unit.side == "player" then ZC.Champion.Equip(unit) end
		self.units[i] = unit
	end
	self.traps = {}
	for key, trap in pairs(saved.traps) do
		local owner = self.units[trap.owner]
		self.traps[key] = { x = trap.x, y = trap.y, side = trap.side, ability = self:Ability(owner, trap.ability), owner = owner }
	end
	return self
end

function Battle:BuildMap(source, plain)
	self.source = source
	local map = { width = #source.heights[1], height = #source.heights, tiles = {} }
	self.map = map
	local letters = Data.letters
	plain = plain or source.wild -- those are shuffled already
	local reserved = {}
	for _, list in ipairs({ source.squad, source.pods[1], source.pods[2], { source.boss } }) do
		for _, spot in ipairs(list) do reserved[Rules.Key(spot[1], spot[2])] = true end
	end
	for x = 1, map.width do
		map.tiles[x] = {}
		for y = 1, map.height do
			local row = map.height - y + 1
			local height = tonumber(source.heights[row]:sub(x, x))
			local letter = source.props[row]:sub(x, x)
			local tile = { height = height, ground = height and height > 1 and not source.wild and "stone" or "grass" }
			if self.mapKey == "ruins" and height == 1 and x >= 8 then tile.ground = "stone" end
			if letter == "," then tile.ground = "dirt" elseif letter == "_" then tile.ground = "stone" elseif letter == "w" then tile.ground = Data.biomes[self.biome].lava and "lava" or "water" end
			local kind = letters[letter]
			if not plain then
				-- Shuffle the small cover a little so no two fights are the same.
				if (kind == "crate" or kind == "rubble") then
					local roll = self.random(100)
					if roll <= 12 then kind = nil
					elseif roll <= 30 then kind = kind == "crate" and "rubble" or "crate" end
				elseif not kind and letter == "." and not reserved[Rules.Key(x, y)] and self.random(100) <= 4 then
					kind = self.random(4) == 1 and "keg" or "crate"
				end
			end
			if kind then tile.object = self:MakeObject(kind) end
			map.tiles[x][y] = height and tile or nil -- a hole in the world
		end
	end
end

function Battle:Connected(source)
	local start = source.squad[1]
	local nodes = Rules.Flood(self.map, start[1], start[2], 99, function() return nil end)
	for _, list in ipairs({ source.squad, source.pods[1], source.pods[2], { source.boss } }) do
		for _, spot in ipairs(list) do
			if not nodes[Rules.Key(spot[1], spot[2])] then return false end
		end
	end
	return true
end

function Battle:MakeObject(kind)
	local def = Data.objects[kind]
	return { kind = kind, name = def.name, cover = def.cover, hp = def.hp, wood = def.wood, explodes = def.explodes, breaks = def.breaks }
end

function Battle:AddUnit(id, side, x, y)
	local def = Data.fighters[id]
	local unit = {
		id = #self.units + 1, type = id, def = def, side = side, name = def.title, x = x, y = y,
		hp = def.hp, maxHp = def.hp, armor = def.armor, aim = def.aim, crit = def.crit, dodge = def.dodge,
		move = def.move, display = def.display, class = def.class, abilities = def.abilities, basic = def.basic,
		ap = def.ap or 2, absorb = 0, cooldowns = {}, status = {}, visible = side == "player", awake = side == "player",
	}
	self.units[unit.id] = unit
	return unit
end

function Battle:Order(i)
	local order = self.boss and Data.bosses[self.boss].order or Data.foes[self.foes].order
	return order[(i - 1) % #order + 1]
end

-- An enemy of this battle's level, named after its tribe.
function Battle:AddFoe(id, x, y)
	local unit, level = self:AddUnit(id, "enemy", x, y), self.level
	unit.maxHp = unit.maxHp + (level - 1) * (unit.def.boss and 2 or 1)
	unit.aim = unit.aim + (level - 1) * 2
	unit.bonus = floor((level - 1) / 3)
	if unit.def.boss then
		if self:Has("tyrannical") then unit.maxHp, unit.bonus = floor(unit.maxHp * 1.2), unit.bonus + 1 end
	elseif not unit.def.still then
		if self:Has("fortified") then unit.maxHp = unit.maxHp + max(2, floor(unit.maxHp / 4)) end
		if self:Has("raging") then unit.perks = { enrages = true } end
	end
	unit.hp = unit.maxHp
	unit.name = self.tribe .. " " .. unit.def.title
	local same = 0
	for _, other in ipairs(self.units) do if other.type == id then same = same + 1 end end
	if same > 1 then unit.name = unit.name .. " " .. same end
	return unit
end

-- Makes elites of some of a group, each with a trait of its own.
function Battle:Promote(group, count)
	group = { unpack(group) }
	local traits = {}
	for _ = 1, min(count, #group) do
		local unit = table.remove(group, self.random(#group))
		if #traits == 0 then traits = { unpack(Data.elites) } end -- no trait twice until all are used
		local trait = table.remove(traits, self.random(#traits))
		if trait.armor and unit.armor > 1 then trait = Data.Elite.frenzied end
		unit.elite, unit.perks = trait.id, unit.perks or {}
		for key, value in pairs(trait.perks or {}) do unit.perks[key] = value end
		for _, key in ipairs({ "armor", "move", "dodge", "absorb" }) do unit[key] = unit[key] + (trait[key] or 0) end
		unit.maxHp = unit.maxHp + 2 + floor(self.level / 2)
		unit.hp, unit.aim = unit.maxHp, unit.aim + 5
		unit.name = trait.name .. " " .. unit.name
	end
end

-- Where a wave comes in: walkable tiles at the edge of the map, well away from the squad, from each other,
-- and from wherever the last wave came from.
function Battle:Entrances(count)
	local first, edges, found = self:Living("player")[1], {}, {}
	local nodes = Rules.Flood(self.map, first.x, first.y, 99, function() return "pass" end)
	for _, node in pairs(nodes) do
		local tile = Rules.Tile(self.map, node.x, node.y)
		if Rules.AtEdge(self.map, node.x, node.y, 2)
			and not tile.object and not tile.fire and tile.ground ~= "lava" and not self:UnitAt(node.x, node.y) then
			local near = 99
			for _, unit in ipairs(self:Living("player")) do near = min(near, Rules.Distance(node.x, node.y, unit.x, unit.y)) end
			edges[#edges + 1] = { node.x, node.y, near = near, key = Rules.Key(node.x, node.y) }
		end
	end
	table.sort(edges, function(a, b) return a.key < b.key end)
	local taken = {}
	for _, spot in ipairs(self.entered or {}) do taken[#taken + 1] = spot end
	for _ = 1, count do
		-- Settle for less distance only when nothing better is left.
		for room = 7, 0, -1 do
			local list = {}
			for _, edge in ipairs(edges) do
				local clear = edge.near >= room
				for _, spot in ipairs(taken) do clear = clear and Rules.Distance(edge[1], edge[2], spot[1], spot[2]) >= min(room, 5) end
				if clear then list[#list + 1] = edge end
			end
			if #list > 0 then
				local spot = list[self.random(#list)]
				found[#found + 1], taken[#taken + 1] = { spot[1], spot[2] }, spot
				break
			end
		end
	end
	self.entered = found
	return found
end

-- The walkable, empty tile closest to this one, or itself.
function Battle:FreeSpot(x, y)
	local best
	for _, node in pairs(Rules.Flood(self.map, x, y, 12, function() return "pass" end)) do
		local tile = Rules.Tile(self.map, node.x, node.y)
		if not self:UnitAt(node.x, node.y) and not tile.object and not tile.fire and tile.ground ~= "lava" and (not best or node.cost < best.cost
			or node.cost == best.cost and Rules.Key(node.x, node.y) < Rules.Key(best.x, best.y)) then best = node end
	end
	return best and best.x or x, best and best.y or y
end

-- Newcomers, already on the hunt. They act from the next turn on. Returns them.
function Battle:Reinforce(ids, spot)
	local group = {}
	for i, id in ipairs(ids) do
		local x, y = self:FreeSpot(spot[1], spot[2])
		local unit = self:AddFoe(id, x, y)
		unit.awake, unit.ap, unit.acted, group[i] = true, 0, true, unit
		self:Emit({ type = "summon", unit = unit, x = x, y = y })
	end
	self:UpdateSight()
	return group
end

---------------------------------------------------------------- placing the squad
-- With options.deploy the squad may first be spread over the ground around its landing place. Nobody sees anybody until Begin.
-- The tiles to choose from, by key: near the landing place, and not too close to any enemy.
function Battle:Zone()
	local start, zone = self.source.squad[1], {}
	local foes = self:Living("enemy")
	for key, node in pairs(Rules.Flood(self.map, start[1], start[2], 6, function() return "pass" end)) do
		local tile = Rules.Tile(self.map, node.x, node.y)
		local safe = not tile.fire and tile.ground ~= "lava"
		for _, foe in ipairs(foes) do safe = safe and Rules.Distance(node.x, node.y, foe.x, foe.y) >= 4.5 end
		local captive = self:Captive()
		if captive and Rules.Distance(node.x, node.y, captive.x, captive.y) < 5 then safe = false end
		if safe then zone[key] = node end
	end
	for _, unit in ipairs(self:Living("player")) do
		if not unit.status.bound then zone[Rules.Key(unit.x, unit.y)] = { x = unit.x, y = unit.y } end
	end
	return zone
end

-- Puts a fighter on a tile of the zone; whoever stands there trades places.
function Battle:Place(unit, x, y)
	if not self.deploying or unit.side ~= "player" or unit.status.bound or not self:Zone()[Rules.Key(x, y)] then return false end
	local other = self:UnitAt(x, y)
	if other == unit then return false end
	if other then
		other.x, other.y = unit.x, unit.y
		self:Emit({ type = "place", unit = other, x = other.x, y = other.y })
	end
	unit.x, unit.y = x, y
	self:Emit({ type = "place", unit = unit, x = x, y = y })
	return true
end

function Battle:Begin()
	if not self.deploying then return end
	self.deploying = nil
	self:UpdateSight()
end

---------------------------------------------------------------- mission goals
function Battle:Find(test)
	for _, unit in ipairs(self.units) do if not unit.dead and test(unit) then return unit end end
end
function Battle:Boss() return self:Find(function(unit) return unit.def.boss end) end
function Battle:Captive() return self:Find(function(unit) return unit.status.bound end) end

-- One line about what is left to do.
function Battle:Objective()
	if self.boss then return Data.bosses[self.boss].text end
	if self.mission == "rescue" then
		local captive = self:Captive()
		if captive then return ("Reach %s before round %d."):format(captive.name, Battle.EXECUTION) end
	elseif self.mission == "ritual" and self:Find(function(unit) return unit.type == "ritual_stone" end) then
		return "Destroy the ritual totem. It keeps calling enemies."
	elseif self.mission == "hold" and #self.waves > 0 then
		return ("Hold the line: %d more %s."):format(#self.waves, #self.waves == 1 and "wave" or "waves")
	end
	return "Defeat every enemy."
end

-- Somebody to blame for what the land itself does.
local function nature(name) return { name = name, side = "enemy", bonus = 0 } end

function Battle.Teem(count) return count + max(1, floor(count / 4)) end

function Battle:Has(affix)
	for _, id in ipairs(self.affixes or {}) do if id == affix then return true end end
	return false
end

function Battle:Pool(x, y) return self.pools[Rules.Key(x, y)] end

-- What an enemy's death sets off.
function Battle:Aftermath(dead)
	if dead.def.boss or dead.def.still then return end
	if self:Has("sanguine") then self.pools[Rules.Key(dead.x, dead.y)] = { x = dead.x, y = dead.y, turns = 3 } end
	if self:Has("bolstering") then
		for _, friend in ipairs(self:Living("enemy")) do
			if not friend.def.boss and not friend.def.still and Rules.Distance(dead.x, dead.y, friend.x, friend.y) <= 3.5 then
				friend.maxHp, friend.hp = friend.maxHp + 2, friend.hp + 2
				if (friend.bolstered or 0) < 2 then friend.bolstered, friend.bonus = (friend.bolstered or 0) + 1, (friend.bonus or 0) + 1 end
				self:Emit({ type = "heal", unit = friend, amount = 2, hp = friend.hp, visible = friend.visible })
				self:Emit({ type = "status", unit = friend, text = "Bolstered", visible = friend.visible })
			end
		end
	end
	if self:Has("bursting") then
		local credit = self.credit
		for _, unit in ipairs(self:Living("player")) do
			if not unit.status.bound and max(abs(unit.x - dead.x), abs(unit.y - dead.y)) <= 1 then
				self:Emit({ type = "status", unit = unit, text = "Burst!", visible = true })
				self.credit = nature("a bursting corpse")
				self:Hurt(unit, 2)
			end
		end
		self.credit = credit
	end
end

-- Affixes as the squad's turn begins: warnings, and wounds that bleed.
function Battle:Forewarn()
	if self:Has("volcanic") and not self.boss and self.round % 2 == 0 then
		local list, seen = {}, {}
		for _, unit in ipairs(self:Living("player")) do if not unit.status.bound then list[#list + 1] = unit end end
		self.marked, self.markedDamage = {}, 3
		for _ = 1, min(2, #list) do
			local unit = table.remove(list, self.random(#list))
			for _, step in ipairs({ { 0, 0 }, { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }) do
				local x, y = unit.x + step[1], unit.y + step[2]
				if Rules.Tile(self.map, x, y) and not seen[Rules.Key(x, y)] then
					seen[Rules.Key(x, y)] = true
					table.insert(self.marked, { x = x, y = y })
				end
			end
		end
		self:Log("Volcanic: the ground glows red. Step off it before you end your turn.", "bad")
	end
	if self:Has("quaking") and self.round % 3 == 0 then
		self:Log("Quaking: the ground trembles. Don't end this turn standing side by side.", "bad")
	end
	if self:Has("grievous") then
		for _, unit in ipairs(self:Living("player")) do
			if unit.hp < unit.maxHp / 2 and not unit.status.bound then
				self.credit = nature("grievous wounds")
				self:Hurt(unit, 1, { pure = true })
			end
		end
	end
end

-- And as it ends.
function Battle:Strike()
	if self.marked and not self.boss then self:Erupt(nature("the volcanic ground"), "fire", 1) end
	if self:Has("quaking") and self.round % 3 == 0 then
		local shaken, squad = {}, self:Living("player")
		for _, a in ipairs(squad) do
			for _, b in ipairs(squad) do
				if a ~= b and not a.status.bound and not b.status.bound and max(abs(a.x - b.x), abs(a.y - b.y)) <= 1 then shaken[a] = true end
			end
		end
		for _, unit in ipairs(squad) do
			if shaken[unit] then
				self:Emit({ type = "status", unit = unit, text = "Quake!", visible = true })
				self.credit = nature("the quaking ground")
				self:Hurt(unit, 2)
			end
		end
	end
end

-- What the enemy side does as its turn begins.
function Battle:Events()
	self:Strike()
	if self:CheckEnd() then return end
	local stone = self:Find(function(unit) return unit.type == "ritual_stone" end)
	if stone and self.round % 3 == 0 and self.round <= 9 then
		self:Log("The ritual calls another enemy.", "warn")
		self:Reinforce({ self:Order(self.round) }, { stone.x, stone.y })
	end
	local wave = self.waves and self.waves[1]
	if wave and (self.round >= wave.round or #self:Living("enemy") == 0) then
		table.remove(self.waves, 1)
		local gates, parts = self:Entrances(wave.count > 2 and 2 or 1), {}
		for i = 1, wave.count do
			local part = (i - 1) % #gates + 1
			parts[part] = parts[part] or {}
			table.insert(parts[part], self:Order(#self.units + i))
		end
		self:Log(#gates > 1 and "Another wave arrives, from two sides!" or "Another wave arrives!", "warn")
		for i, ids in ipairs(parts) do
			self:Emit({ type = "wave", x = gates[i][1], y = gates[i][2] })
			self:Promote(self:Reinforce(ids, gates[i]), ceil(floor(self.elites / 2) / #parts / 2))
		end
	end
	local boss = self.boss and self:Boss()
	if boss then ZC.Bosses[self.boss].Enemy(self, boss) end
end

---------------------------------------------------------------- queries
-- An ability as this unit uses it: talents and gear change the numbers.
function Battle:Ability(unit, id)
	return unit.kit and unit.kit[id] or Data.abilities[id]
end

function Battle:Emit(event)
	self.events[#self.events + 1] = event
	return event
end

function Battle:Log(text, color) self:Emit({ type = "log", text = text, color = color }) end

function Battle:UnitAt(x, y)
	for _, unit in ipairs(self.units) do
		if not unit.dead and unit.x == x and unit.y == y then return unit end
	end
end

function Battle:Living(side)
	local list = {}
	for _, unit in ipairs(self.units) do
		if not unit.dead and unit.side == side then list[#list + 1] = unit end
	end
	return list
end

local function other(side) return side == "player" and "enemy" or "player" end

function Battle:Sees(a, b)
	return Rules.Distance(a.x, a.y, b.x, b.y) <= Rules.SIGHT and Rules.HasLine(self.map, a.x, a.y, b.x, b.y)
end

function Battle:MoveAllowance(unit)
	if unit.status.root then return 0 end
	local move = unit.move
	if unit.status.chill then move = move - 3 end
	return max(2, move)
end

-- Tiles the unit can reach now. node.cost <= allowance is one action, beyond that is a dash.
-- Enemies the player cannot see do not block the preview, so hidden units stay secret.
function Battle:Reach(unit, actions)
	actions = min(actions or unit.ap, 2) -- one walk is never more than a dash
	if actions <= 0 then return {} end
	return Rules.Flood(self.map, unit.x, unit.y, self:MoveAllowance(unit) * actions, function(x, y)
		local blocker = self:UnitAt(x, y)
		if not blocker or blocker == unit then return nil end
		if blocker.side == unit.side then return "pass" end
		if unit.side == "player" and not blocker.visible then return nil end
		return "block"
	end)
end

function Battle:Usable(unit, id)
	local ability = self:Ability(unit, id)
	if unit.dead or self.over or self.deploying or unit.side ~= self.side then return false, "Not your turn" end
	if unit.ap < math.max(1, ability.cost) then
		return false, ability.cost == 2 and unit.ap == 1 and "Needs both actions" or "No actions left"
	end
	if (unit.cooldowns[id] or 0) > 0 then return false, unit.cooldowns[id] > 30 and "Already used in this battle" or "Ready in " .. unit.cooldowns[id] .. " turns" end
	return true
end

-- Can this ability be aimed at that unit from (x, y), default where the caster stands?
function Battle:CanTarget(unit, ability, target, x, y)
	x, y = x or unit.x, y or unit.y
	if target.dead then return false end
	if ability.kind == "attack" or ability.kind == "charge" then
		if target.side == unit.side or not target.visible or target.status.stealth then return false end
		if target.status.flying and (ability.melee or ability.kind == "charge") then return false end
	elseif ability.kind == "heal" or ability.kind == "shield" then
		if target.side ~= unit.side then return false end
		if ability.infuse and target == unit then return false end
		if ability.kind == "heal" and (target.hp >= target.maxHp or target.status.mortal) then return false end
	else
		return false
	end
	if ability.kind == "charge" then return self:ChargeTile(unit, ability, target) ~= nil end
	if ability.melee then
		return max(abs(x - target.x), abs(y - target.y)) == 1
			and abs(Rules.Tile(self.map, x, y).height - Rules.Tile(self.map, target.x, target.y).height) <= 1
	end
	if Rules.Range(x, y, target.x, target.y) > ability.range then return false end
	return Rules.HasLine(self.map, x, y, target.x, target.y)
end

function Battle:Targets(unit, ability)
	local list = {}
	for _, target in ipairs(self.units) do
		if self:CanTarget(unit, ability, target) then list[#list + 1] = target end
	end
	return list
end

-- Closest free tile next to the target that a charge can reach.
function Battle:ChargeTile(unit, ability, target)
	if not self:Sees(unit, target) then return nil end
	if ability.leaping then return self:LeapTile(unit, ability, target) end
	local nodes = Rules.Flood(self.map, unit.x, unit.y, ability.range, function(x, y)
		local blocker = self:UnitAt(x, y)
		if not blocker or blocker == unit then return nil end
		if blocker.side == unit.side then return "pass" end
		return blocker.visible and "block" or nil
	end)
	local best
	local ground = Rules.Tile(self.map, target.x, target.y).height
	for _, node in pairs(nodes) do
		if node.stop and max(abs(node.x - target.x), abs(node.y - target.y)) == 1
			and abs(Rules.Tile(self.map, node.x, node.y).height - ground) <= 1
			and (not best or node.cost < best.cost
				or (node.cost == best.cost and Rules.Key(node.x, node.y) < Rules.Key(best.x, best.y))) then
			best = node
		end
	end
	if best then return best, nodes end
end

-- Where a leap comes down: the free tile next to the target that is closest to the leaper.
function Battle:LeapTile(unit, ability, target)
	if Rules.Range(unit.x, unit.y, target.x, target.y) > ability.range then return nil end
	local best, bestDistance
	local ground = Rules.Tile(self.map, target.x, target.y).height
	for x = target.x - 1, target.x + 1 do
		for y = target.y - 1, target.y + 1 do
			local tile = Rules.Tile(self.map, x, y)
			local blocker = tile and self:UnitAt(x, y)
			if tile and not tile.object and abs(tile.height - ground) <= 1 and (not blocker or blocker == unit or not blocker.visible) then
				local distance = Rules.Distance(unit.x, unit.y, x, y) + (tile.fire and 3 or 0)
				if not best or distance < bestDistance then best, bestDistance = { x = x, y = y }, distance end
			end
		end
	end
	return best
end

function Battle:Leap(unit, tile, ability)
	self:Emit({ type = "blink", unit = unit, ability = ability, x = unit.x, y = unit.y, tx = tile.x, ty = tile.y })
	unit.x, unit.y = tile.x, tile.y
	self:Separate(unit) -- someone unseen may already be crouching there
	self:UpdateSight()
	self:Scorch(unit)
end

-- Kegs and cover can be attacked directly; they never dodge.
function Battle:CanShootObject(unit, ability, x, y)
	local tile = Rules.Tile(self.map, x, y)
	if not tile or not tile.object or ability.kind ~= "attack" or unit.dead then return false end
	if ability.melee then
		return max(abs(unit.x - x), abs(unit.y - y)) == 1 and abs(Rules.Tile(self.map, unit.x, unit.y).height - tile.height) <= 1
	end
	return Rules.Range(unit.x, unit.y, x, y) <= ability.range and Rules.HasLine(self.map, unit.x, unit.y, x, y)
end

function Battle:CanTargetTile(unit, ability, x, y)
	local tile = Rules.Tile(self.map, x, y)
	if not tile or Rules.Range(unit.x, unit.y, x, y) > ability.range then return false end
	if not Rules.HasLine(self.map, unit.x, unit.y, x, y) then return false end
	if ability.kind == "aoe" then return true end
	if ability.kind == "blink" or ability.kind == "trap" or ability.kind == "summon" then
		local blocker = self:UnitAt(x, y)
		if blocker and blocker.visible then return false end
		if ability.kind == "trap" and self.traps[Rules.Key(x, y)] then return false end
		return tile.object == nil
	end
	return false
end

-- Every tile inside a blast. Height does not matter.
function Battle:Area(x, y, radius)
	local list = {}
	for ax = x - radius, x + radius do
		for ay = y - radius, y + radius do
			if Rules.Tile(self.map, ax, ay) and Rules.Distance(x, y, ax, ay) <= radius + 0.5 then
				list[#list + 1] = { x = ax, y = ay }
			end
		end
	end
	return list
end

---------------------------------------------------------------- sight and pods
function Battle:UpdateSight()
	if self.deploying then return end
	local squad = {}
	for _, unit in ipairs(self:Living("player")) do
		if unit.status.bound then
			for _, friend in ipairs(self:Living("player")) do
				if not friend.status.bound and max(abs(friend.x - unit.x), abs(friend.y - unit.y)) == 1 then
					unit.status.bound, unit.ap = nil, 1
					self:Emit({ type = "status", unit = unit, text = "Free!", visible = true })
					self:Log(unit.name .. " is free and joins the fight.", "good")
					break
				end
			end
		end
		if not unit.status.bound then squad[#squad + 1] = unit end
	end
	local woken = {}
	for _, enemy in ipairs(self:Living("enemy")) do
		local seen = false
		for _, unit in ipairs(squad) do
			if self:Sees(unit, enemy) then seen = true break end
		end
		if seen ~= enemy.visible then
			enemy.visible = seen
			self:Emit({ type = "sight", unit = enemy, visible = seen, x = enemy.x, y = enemy.y })
		end
		if seen and not enemy.awake then woken[enemy.pod] = enemy end
	end
	for pod, spotter in pairs(woken) do self:WakePod(pod, spotter) end
	self:Moods()
end

-- A spotted group gets one free move to cover, like an XCOM pod.
function Battle:WakePod(pod, spotter)
	if self.podAwake[pod] then return end
	self.podAwake[pod] = true
	self:Emit({ type = "alert", unit = spotter, x = spotter.x, y = spotter.y })
	self:Log((spotter.def.boss and spotter.name or self.tribe .. " " .. Data.foes[self.foes].plural) .. " spotted!", "warn")
	local group = {}
	for _, unit in ipairs(self:Living("enemy")) do
		if unit.pod == pod then
			unit.awake = true
			if not unit.def.boss then group[#group + 1] = unit end
		end
	end
	for _, unit in ipairs(group) do
		local spot = not unit.dead and ZC.AI.Scramble(self, unit)
		if spot then self:Walk(unit, spot.path, true) end
	end
end

---------------------------------------------------------------- stories
-- Counts what a fighter of the campaign does, for the tales told afterwards (Stories.lua).
function Battle:Deed(unit, name, amount)
	if not unit or not unit.fighter then return end
	unit.deeds = unit.deeds or {}
	unit.deeds[name] = (unit.deeds[name] or 0) + (amount or 1)
end

-- Who stands near whom, and how they feel about it: unit.mood = { { label, aim, crit }, ... }
function Battle:Moods()
	local squad = {}
	for _, unit in ipairs(self:Living("player")) do if not unit.owner and not unit.status.bound then squad[#squad + 1] = unit end end
	for _, unit in ipairs(squad) do
		local mood, near = {}, 99
		if unit.traits and #unit.traits > 0 then
			for _, mate in ipairs(squad) do if mate ~= unit then near = min(near, Rules.Distance(unit.x, unit.y, mate.x, mate.y)) end end
			if unit.perks and unit.perks.lone then
				if near > 3 then mood[#mood + 1] = { "Lone wolf", 10 } elseif near < 1.5 then mood[#mood + 1] = { "Lone wolf, crowded", -5 } end
			end
			for _, trait in ipairs(unit.traits) do
				for _, mate in ipairs(trait.who and squad or {}) do
					if mate.fighter == trait.who then
						if trait.id == "friend" and Rules.Distance(unit.x, unit.y, mate.x, mate.y) <= 4 then mood[#mood + 1] = { "Near " .. mate.name, 8 }
						elseif trait.id == "rival" and (mate.kills or 0) > (unit.kills or 0) then mood[#mood + 1] = { "Outdoing " .. mate.name, 0, 12 } end
					end
				end
			end
		end
		unit.mood = #mood > 0 and mood or nil
	end
end

---------------------------------------------------------------- damage
function Battle:Roll(range) return self.random(range[1], range[2]) end

function Battle:Hurt(target, amount, info)
	info = info or {}
	if target.dead then return end
	if target.status.immune then
		self:Emit({ type = "status", unit = target, text = "Immune", visible = target.visible })
		return
	end
	if target.status.aflame then
		self:Emit({ type = "status", unit = target, text = "Shielded by flame", visible = target.visible })
		return
	end
	if target.status.sleep and amount > 0 then target.status.sleep = nil end
	if target.status.reeling and not info.pure then amount = amount + 2 end
	if not info.pure then
		local armor = target.armor + (target.status.bulwark and 2 or 0)
		if armor > 0 then amount = max(1, amount - armor) end
	end
	local absorbed = min(target.absorb, amount)
	target.absorb = target.absorb - absorbed
	amount = amount - absorbed
	target.hp = max(0, target.hp - amount)
	if target.side == "enemy" then self.stats.damage = self.stats.damage + amount end
	self:Emit({
		type = "damage", unit = target, amount = amount, absorbed = absorbed, crit = info.crit,
		hp = target.hp, absorb = target.absorb, x = target.x, y = target.y, visible = target.visible,
	})
	if target.hp <= 0 and target.soulstone then
		target.soulstone = nil
		target.hp = floor(target.maxHp / 2)
		for _, name in ipairs({ "dot", "stun", "sleep", "mortal" }) do target.status[name] = nil end
		self:Emit({ type = "heal", unit = target, amount = target.hp, hp = target.hp, visible = true })
		self:Emit({ type = "status", unit = target, text = "Soulstone!", visible = true })
		self:Log(target.name .. " falls, and the Soulstone calls them back.", "good")
	elseif target.hp <= 0 then
		target.dead = true
		local killer = self.credit
		if killer and killer.side ~= target.side then
			killer.kills = (killer.kills or 0) + 1
			target.killer = killer.name
			if killer.perks and killer.perks.killheal and not killer.dead then self:Mend(killer, killer.perks.killheal) end
			if killer.perks and killer.perks.zeal and not killer.dead then
				killer.status.zeal, killer.zealUse = killer.perks.zeal, self.uses
				self:Emit({ type = "status", unit = killer, text = "Crusader!", visible = killer.visible })
			end
		end
		if target.side == "enemy" then self.stats.kills = self.stats.kills + 1 end
		self:Emit({ type = "death", unit = target, x = target.x, y = target.y, visible = target.visible })
		if target.side == "enemy" then self:Aftermath(target) end
		if target.side == "player" and not target.owner then
			for _, mate in ipairs(self:Living("player")) do
				self:Deed(mate, "seen")
				for _, trait in ipairs(mate.traits or {}) do
					if trait.id == "friend" and trait.who == target.fighter then
						mate.status.zeal, mate.zealUse = 2, self.uses
						self:Emit({ type = "status", unit = mate, text = "No!", visible = true })
						self:Log(("%s sees %s fall: +2 damage on the next hit."):format(mate.name, target.name), "warn")
					end
				end
			end
		end
		self:Moods()
		if self.boss and ZC.Bosses[self.boss].Death then ZC.Bosses[self.boss].Death(self, self:Boss(), target) end
		if target.side == "player" then
			self:Log(target.name .. " has fallen.", "bad")
		else
			self:Log(target.name .. " is slain.", "good")
		end
	else
		if target.side == "player" and amount > 0 and target.hp <= target.maxHp / 4 then self:Deed(target, "brink") end
		if target.side == "enemy" and not target.awake then self:WakePod(target.pod, target) end
		if (target.def.enrages or target.perks and target.perks.enrages) and not target.enraged and target.hp <= target.maxHp / 2 then
			target.enraged = true
			target.move = target.move + 2
			self:Emit({ type = "status", unit = target, text = "Enraged!", visible = target.visible })
			self:Log(target.name .. " flies into a rage: more damage, more speed.", "warn")
		end
	end
end

function Battle:Mend(target, amount)
	amount = min(target.maxHp - target.hp, amount)
	if target.dead or target.status.mortal or amount <= 0 then return 0 end
	target.hp = target.hp + amount
	self:Emit({ type = "heal", unit = target, amount = amount, hp = target.hp, visible = target.visible })
	return amount
end

-- A healing spell landing on someone, with whatever the healer's talents add.
function Battle:Heal(healer, target, ability, less)
	local amount = self:Mend(target, max(1, self:Roll(ability.damage) - (less or 0)))
	self:Deed(healer, "healed", amount)
	self:Log(("%s heals %s for %d."):format(healer.name, target.name, amount))
	if healer.perks and healer.perks.ward then target.status.bulwark = true end
	if ability.hot then target.status.hot, target.hotAmount = ability.hot[1], ability.hot[2] end
end

-- The next one a chain leaps to: closest first, each only once.
function Battle:NextLink(last, ability, used, fits)
	local best, bestDistance
	for _, unit in ipairs(self.units) do
		local distance = Rules.Distance(last.x, last.y, unit.x, unit.y)
		if not unit.dead and not used[unit] and distance <= ability.leap + 0.5 and fits(unit) and (not best or distance < bestDistance) then
			best, bestDistance = unit, distance
		end
	end
	return best
end

function Battle:Chain(unit, first, ability, fits, land)
	local used, last = { [first] = true }, first
	for jump = 1, ability.jumps do
		local link = self:NextLink(last, ability, used, fits)
		if not link then return end
		used[link] = true
		self:Emit({ type = "arc", ability = ability, hit = true, x = last.x, y = last.y, tx = link.x, ty = link.y, visible = true })
		land(link, jump)
		last = link
	end
end

function Battle:Ignite(x, y, turns)
	local tile = Rules.Tile(self.map, x, y)
	if not tile or tile.ground == "water" or tile.ground == "lava" or (tile.object and not tile.object.wood) then return end
	tile.fire = max(tile.fire or 0, turns)
	self:Emit({ type = "fire", x = x, y = y, on = true })
end

-- The marked ground is struck. Only the squad is hurt by it. Returns everyone it caught.
-- bolt: what it looks like; only fire leaves flames. smash: damage to props, 3 if left out.
function Battle:Erupt(source, bolt, smash)
	bolt = bolt or "fire"
	local tiles, hit = self.marked, {}
	self.marked = nil
	local caught = {}
	self:Emit({ type = "erupt", tiles = tiles, bolt = bolt })
	for i, spot in ipairs(tiles) do
		hit[Rules.Key(spot.x, spot.y)] = true
		self:DamageObject(spot.x, spot.y, smash or 3)
		if bolt == "fire" and i % 4 == 0 then self:Ignite(spot.x, spot.y, 1) end
	end
	for _, unit in ipairs(self:Living("player")) do
		if hit[Rules.Key(unit.x, unit.y)] then
			self.credit = source
			self:Hurt(unit, self.markedDamage + (source.bonus or 0))
			caught[#caught + 1] = unit
		end
	end
	return caught
end

-- Will this tile erupt before the squad's next turn?
function Battle:Marked(x, y)
	for _, spot in ipairs(self.marked or {}) do if spot.x == x and spot.y == y then return true end end
	return false
end

function Battle:DamageObject(x, y, amount)
	local tile = Rules.Tile(self.map, x, y)
	local object = tile and tile.object
	if not object then return end
	object.hp = object.hp - amount
	if object.hp > 0 then
		self:Emit({ type = "object", x = x, y = y, hit = true, wear = object.hp / Data.objects[object.kind].hp })
		return
	end
	tile.object = object.breaks and self:MakeObject(object.breaks) or nil
	self:Emit({ type = "object", x = x, y = y, destroyed = object.kind, built = object.breaks })
	if object.breaks and object.hp < 0 then self:DamageObject(x, y, -object.hp) return end -- what is left over goes on
	if object.explodes then
		self:Log("A powder keg explodes!", "warn")
		self:Explode(x, y, object.explodes.radius, object.explodes.damage, 8, 2)
	end
end

function Battle:Explode(x, y, radius, damage, objectDamage, ignite, sparesSide)
	self:Emit({ type = "explosion", x = x, y = y, radius = radius })
	local area = self:Area(x, y, radius)
	for _, spot in ipairs(area) do
		if ignite then self:Ignite(spot.x, spot.y, ignite) end
	end
	for _, spot in ipairs(area) do
		local unit = self:UnitAt(spot.x, spot.y)
		if unit and unit.side ~= sparesSide then self:Hurt(unit, self:Roll(damage)) end
	end
	for _, spot in ipairs(area) do self:DamageObject(spot.x, spot.y, objectDamage) end
end

---------------------------------------------------------------- attacks
function Battle:Resolve(attacker, target, ability, reaction)
	local odds = Rules.HitChance(self.map, attacker, target, ability, nil, nil, reaction)
	self.credit = attacker
	if not reaction then target.assailed = (target.assailed or 0) + 1 end
	local hit = self.random(100) <= odds.chance
	local crit = hit and self.random(100) <= odds.crit
	if attacker.side == "player" then
		self.stats.shots = self.stats.shots + 1
		if hit then self.stats.hits = self.stats.hits + 1 end
	end
	self:Emit({
		type = "attack", unit = attacker, target = target, ability = ability, hit = hit, crit = crit,
		reaction = reaction, x = attacker.x, y = attacker.y, tx = target.x, ty = target.y,
		visible = attacker.visible or target.side == "player",
	})
	local verb = reaction and " (reaction)" or ""
	if hit then
		local amount = self:Roll(ability.damage) + (attacker.enraged and 2 or 0) + (attacker.bonus or 0) + self:Zeal(attacker) + (target.status.storm and 2 or 0)
			+ (attacker.perks and attacker.perks.shatter and (target.status.chill or target.status.root) and 2 or 0)
		if ability.execute and target.hp <= target.maxHp / 2 then amount = amount * 2 end
		if crit then amount = floor(amount * 1.5 + 0.5) end
		self:Log(("%s%s hits %s%s (%d%%)."):format(
			attacker.name, verb, target.name, crit and " critically" or "", odds.chance))
		local before = target.hp
		self:Hurt(target, amount, { crit = crit, pure = ability.sure })
		self:Deed(attacker, "hit")
		if reaction then self:Deed(attacker, "watch") end
		if target.dead and target.elite then self:Deed(attacker, "elites") end
		if target.dead and not ability.melee and Rules.Tile(self.map, attacker.x, attacker.y).height > Rules.Tile(self.map, target.x, target.y).height then self:Deed(attacker, "heights") end
		local drain = attacker.side == "enemy" and attacker.perks and attacker.perks.leech
		if drain and not attacker.dead and before > target.hp then self:Mend(attacker, ceil((before - target.hp) * drain)) end
		if ability.leech and not attacker.dead then self:Mend(attacker, max(1, floor((before - target.hp) * ability.leech + 0.5))) end
		if ability.rush and target.dead then
			attacker.ap = 1
			self:Emit({ type = "status", unit = attacker, text = ability.name .. "!", visible = attacker.visible })
		end
		local perks = attacker.perks or {}
		if not target.dead then
			if ability.storm then
				target.status.storm = ability.storm
				self:Emit({ type = "status", unit = target, text = "Charged", visible = target.visible })
			end
			if ability.sleep and not target.status.immune then
				target.status.sleep, target.status.overwatch = ability.sleep, nil
				self:Emit({ type = "status", unit = target, text = "Asleep", visible = target.visible })
			end
			if ability.plague then
				target.status.plague = ability.plague
				self:Emit({ type = "status", unit = target, text = "Corrupted Blood", visible = target.visible })
			end
			local necrotic = attacker.side == "enemy" and ability.melee and self:Has("necrotic")
			if ability.mortal or necrotic then
				target.status.mortal = ability.mortal or 1
				self:Emit({ type = "status", unit = target, text = "Mortal wound", visible = target.visible })
			end
			if perks.burn and not target.status.dot and not ability.dot then
				target.status.dot, target.dotDamage, target.dotOwner = 2, 1, attacker.id
				self:Emit({ type = "status", unit = target, text = "Burning", visible = target.visible })
			end
			if perks.icy and not ability.chill and self.random(100) <= perks.icy then
				target.status.chill = 1
				self:Emit({ type = "status", unit = target, text = "Chilled", visible = target.visible })
			end
			if ability.chill then
				target.status.chill = ability.chill
				self:Emit({ type = "status", unit = target, text = "Chilled", visible = target.visible })
			end
			if ability.daze then
				target.status.daze = ability.daze
				self:Emit({ type = "status", unit = target, text = "Dazed", visible = target.visible })
			end
			if ability.stun then
				target.status.stun = ability.stun
				target.status.overwatch = nil
				self:Emit({ type = "status", unit = target, text = "Stunned", visible = target.visible })
			end
			if ability.root then
				target.status.root = ability.root
				self:Emit({ type = "status", unit = target, text = "Rooted", visible = target.visible })
			end
			if ability.dot then
				target.status.dot = ability.dot[1]
				target.dotDamage, target.dotOwner = ability.dot[2], attacker.id
				self:Emit({ type = "status", unit = target, text = ability.name, visible = target.visible })
			end
		end
		if ability.melee and target.perks and target.perks.thorns and not attacker.dead then
			self.credit = target
			self:Hurt(attacker, target.perks.thorns, { pure = true })
		end
	else
		self:Deed(attacker, "missed")
		self:Log(("%s%s misses %s (%d%%)."):format(attacker.name, verb, target.name, odds.chance))
		self:Emit({ type = "miss", unit = target, x = target.x, y = target.y })
		-- A shot that misses someone in cover often chews up the cover instead.
		if odds.cover > 0 and self.random(100) <= 50 then self:ChipCover(target, attacker.x, attacker.y) end
	end
	return hit
end

function Battle:ChipCover(target, sx, sy)
	local bestX, bestY, best = nil, nil, 0
	local sides = {}
	if sx ~= target.x then sides[#sides + 1] = { sx > target.x and 1 or -1, 0 } end
	if sy ~= target.y then sides[#sides + 1] = { 0, sy > target.y and 1 or -1 } end
	for _, d in ipairs(sides) do
		local tile = Rules.Tile(self.map, target.x + d[1], target.y + d[2])
		if tile and tile.object and tile.object.cover > best then
			best, bestX, bestY = tile.object.cover, target.x + d[1], target.y + d[2]
		end
	end
	if bestX then self:DamageObject(bestX, bestY, 2) end
end

-- Crusader: extra damage for the first attack that lands after a kill. Not for the one that made the kill.
function Battle:Zeal(unit)
	local zeal = unit.status.zeal
	if not zeal or unit.zealUse == self.uses then return 0 end
	unit.status.zeal = nil
	return zeal
end

function Battle:Spend(unit, ability)
	unit.ap = unit.ap - ability.cost
	if ability.ends then
		if unit.status.presence then unit.status.presence = nil else unit.ap = 0 end
	end
	if ability.cooldown then unit.cooldowns[ability.id] = ability.cooldown end
end

-- One entry point for every ability. target: unit. x, y: tile. Returns true if it happened.
function Battle:Use(unit, id, target, x, y)
	local ability = self:Ability(unit, id)
	if not self:Usable(unit, id) then return false end
	local kind = ability.kind
	self.credit = unit
	self.uses = self.uses + 1 -- tells one attack from the next
	local hidden = unit.status.stealth and (kind == "attack" or kind == "charge" or kind == "aoe" or ability.nova == "enemy" or ability.nova == "both")

	if kind == "attack" and not target and x then
		if not self:CanShootObject(unit, ability, x, y) then return false end
		self:Spend(unit, ability)
		self:Emit({ type = "attack", unit = unit, ability = ability, hit = true, x = unit.x, y = unit.y,
			tx = x, ty = y, visible = true })
		local object = Rules.Tile(self.map, x, y).object
		local name, force = object.name:lower(), object.explodes and 99 or self:Roll(ability.damage) + (unit.bonus or 0) + 2
		self:Log(("%s %s the %s."):format(unit.name, force >= object.hp and "breaks" or "damages", name))
		self:DamageObject(x, y, force)
	elseif kind == "attack" then
		if not target or not self:CanTarget(unit, ability, target) then return false end
		self:Spend(unit, ability)
		local hit = self:Resolve(unit, target, ability)
		if hit and ability.puppet and not target.dead then self:Puppet(target) end
		if hit and ability.jumps then
			self:Chain(unit, target, ability, function(link) return link.side ~= unit.side and link.visible end, function(link, jump)
				self:Hurt(link, max(1, self:Roll(ability.damage) - jump))
			end)
		end
	elseif kind == "charge" then
		if not target or not self:CanTarget(unit, ability, target) then return false end
		local tile, nodes = self:ChargeTile(unit, ability, target)
		self:Spend(unit, ability)
		if ability.leaping then
			self:Leap(unit, tile, ability)
		else
			self:Walk(unit, Rules.Path(nodes, tile.x, tile.y))
		end
		if not unit.dead and not target.dead
			and max(abs(unit.x - target.x), abs(unit.y - target.y)) == 1 then
			self:Resolve(unit, target, ability)
			if ability.spree then self:Spree(unit, target, ability) end
		end
	elseif kind == "aoe" then
		if not x or not self:CanTargetTile(unit, ability, x, y) then return false end
		self:Spend(unit, ability)
		self:Emit({ type = "cast", unit = unit, ability = ability, x = unit.x, y = unit.y, tx = x, ty = y, visible = true })
		self:Log(unit.name .. " casts " .. ability.name .. ".")
		if ability.seed then self:Seed(unit, ability, x, y)
		else
			local zeal = self:Zeal(unit)
			self:Explode(x, y, ability.radius, { ability.damage[1] + zeal, ability.damage[2] + zeal }, ability.objectDamage, ability.ignite)
		end
	elseif kind == "summon" then
		if not x or not self:CanTargetTile(unit, ability, x, y) or self:UnitAt(x, y) then return false end
		self:Spend(unit, ability)
		self:Emit({ type = "cast", unit = unit, ability = ability, x = unit.x, y = unit.y, tx = x, ty = y, visible = true })
		self:Summon(unit, ability.summons, x, y)
	elseif kind == "trap" then
		if not x or not self:CanTargetTile(unit, ability, x, y) then return false end
		self:Spend(unit, ability)
		self.traps[Rules.Key(x, y)] = { x = x, y = y, side = unit.side, ability = ability, owner = unit }
		self:Emit({ type = "cast", unit = unit, ability = ability, x = unit.x, y = unit.y, tx = x, ty = y, visible = true })
		self:Emit({ type = "trap", x = x, y = y, on = true })
		self:Log(unit.name .. " hides an explosive trap.")
	elseif kind == "blink" then
		if not x or not self:CanTargetTile(unit, ability, x, y) or self:UnitAt(x, y) then return false end
		self:Spend(unit, ability)
		self:Emit({ type = "blink", unit = unit, ability = ability, x = unit.x, y = unit.y, tx = x, ty = y })
		unit.x, unit.y = x, y
		self:Scorch(unit)
		self:UpdateSight()
	elseif kind == "heal" or kind == "shield" then
		if not target or not self:CanTarget(unit, ability, target) then return false end
		self:Spend(unit, ability)
		self:Emit({ type = "cast", unit = unit, target = target, ability = ability, x = unit.x, y = unit.y,
			tx = target.x, ty = target.y, visible = unit.visible })
		if kind == "heal" then
			self:Heal(unit, target, ability)
			if ability.jumps then
				self:Chain(unit, target, ability, function(link) return link.side == unit.side and link.hp < link.maxHp and not link.status.mortal end,
					function(link, jump) self:Heal(unit, link, ability, jump) end)
			end
		elseif ability.infuse then
			target.ap = target.ap + 1
			self:Emit({ type = "status", unit = target, text = "+1 action", visible = true })
			self:Log(("%s infuses %s with power."):format(unit.name, target.name), "good")
		elseif ability.immune then
			target.status.immune = true
			self:Emit({ type = "status", unit = target, text = "Protected", visible = true })
			self:Log(("Nothing can touch %s."):format(target.name), "good")
		else
			target.absorb = ability.amount
			self:Emit({ type = "shield", unit = target, absorb = target.absorb, visible = target.visible })
			self:Log(("%s shields %s."):format(unit.name, target.name))
		end
	elseif kind == "self" then
		self:Spend(unit, ability)
		if ability.nova then
			self:Nova(unit, ability)
		elseif ability.presence then
			unit.status.presence = true
		elseif ability.stealth then
			unit.status.stealth = ability.stealth
			for _, enemy in ipairs(self:Living(other(unit.side))) do
				if enemy.status.taunt == unit.id then enemy.status.taunt = nil end
			end
		elseif id == "overwatch" then
			unit.status.overwatch = true
		elseif id == "hunker" then
			unit.status.hunker = true
		elseif id == "evasion" then
			unit.status.evade = true
		elseif id == "taunt" then
			unit.status.bulwark = true
			for _, enemy in ipairs(self:Living(other(unit.side))) do
				if enemy.visible and Rules.Range(unit.x, unit.y, enemy.x, enemy.y) <= ability.reach then
					enemy.status.taunt = unit.id
					self:Emit({ type = "status", unit = enemy, text = "Taunted", visible = true })
				end
			end
		end
		self:Emit({ type = "self", unit = unit, ability = ability, text = ability.name, visible = unit.visible })
	else
		return false
	end
	if hidden then unit.status.stealth = nil end
	self:CheckEnd()
	return true
end

-- A companion joins for the rest of the battle. It grows with whoever called it.
function Battle:Summon(owner, id, x, y)
	local pet = self:AddUnit(id, owner.side, x, y)
	local power, level = owner.perks and owner.perks.pet or 0, owner.level or 1
	pet.name = owner.name .. "'s " .. pet.def.title:lower()
	pet.owner, pet.ap, pet.kills = owner.id, 1, 0
	pet.maxHp = pet.maxHp + level - 1 + power * 2
	pet.hp, pet.aim, pet.bonus = pet.maxHp, pet.aim + (level - 1) * 2, power + floor((level - 1) / 3)
	self:Emit({ type = "summon", unit = pet, x = x, y = y })
	self:Log(pet.name .. " joins the fight.", "good")
	self:UpdateSight()
	return pet
end

-- Every enemy in the area starts to rot.
function Battle:Seed(unit, ability, x, y)
	for _, spot in ipairs(self:Area(x, y, ability.radius)) do
		local target = self:UnitAt(spot.x, spot.y)
		if target and target.side ~= unit.side then
			target.status.dot, target.dotDamage, target.dotOwner = ability.dot[1], ability.dot[2], unit.id
			self:Emit({ type = "flash", x = target.x, y = target.y, ability = ability })
			self:Emit({ type = "status", unit = target, text = "Corrupted", visible = target.visible })
			if target.side == "enemy" and not target.awake then self:WakePod(target.pod, target) end
		end
	end
end

-- On to the next victim, landing beside each.
function Battle:Spree(unit, first, ability)
	local used, last = { [first] = true }, first
	for _ = 1, ability.spree do
		if unit.dead then return end
		local target = self:NextLink(last, ability, used, function(link)
			return link.side ~= unit.side and link.visible and not link.status.flying and self:LeapTile(unit, { range = 99 }, link) ~= nil
		end)
		if not target then return end
		used[target] = true
		self:Leap(unit, self:LeapTile(unit, { range = 99 }, target), ability)
		if not unit.dead and max(abs(unit.x - target.x), abs(unit.y - target.y)) == 1 then self:Resolve(unit, target, ability) end
		last = target
	end
end

-- A controlled mind turns on the nearest friend it can get at.
function Battle:Puppet(puppet)
	if puppet.def.still or puppet.def.boss then
		self:Emit({ type = "status", unit = puppet, text = "Resists", visible = puppet.visible })
		return
	end
	local ability = self:Ability(puppet, puppet.basic)
	local friends = {}
	for _, friend in ipairs(self:Living(puppet.side)) do if friend ~= puppet then friends[#friends + 1] = friend end end
	table.sort(friends, function(a, b)
		local da, db = Rules.Distance(puppet.x, puppet.y, a.x, a.y), Rules.Distance(puppet.x, puppet.y, b.x, b.y)
		if da ~= db then return da < db end
		return a.id < b.id
	end)
	for _, friend in ipairs(friends) do
		if ability.melee then
			local function beside(x, y)
				return max(abs(x - friend.x), abs(y - friend.y)) == 1
					and abs(Rules.Tile(self.map, x, y).height - Rules.Tile(self.map, friend.x, friend.y).height) <= 1
			end
			if not beside(puppet.x, puppet.y) then
				local nodes, best = self:Reach(puppet, 1), nil
				for _, node in pairs(nodes) do
					if node.stop and node.from and beside(node.x, node.y) and (not best or node.cost < best.cost
						or node.cost == best.cost and Rules.Key(node.x, node.y) < Rules.Key(best.x, best.y)) then best = node end
				end
				if best then self:Walk(puppet, Rules.Path(nodes, best.x, best.y), true) end
			end
			if puppet.dead then return end
			if beside(puppet.x, puppet.y) then self:Resolve(puppet, friend, ability) return end
		elseif Rules.Range(puppet.x, puppet.y, friend.x, friend.y) <= ability.range
			and Rules.HasLine(self.map, puppet.x, puppet.y, friend.x, friend.y) then
			self:Resolve(puppet, friend, ability)
			return
		end
	end
end

-- Strikes every visible enemy, heals every ally, or both, within reach.
function Battle:InNova(unit, ability, target)
	if target.status.flying and ability.range <= 2 then return false end
	if ability.range == 1 then
		if max(abs(unit.x - target.x), abs(unit.y - target.y)) > 1 then return false end
	elseif Rules.Range(unit.x, unit.y, target.x, target.y) > ability.range then return false end
	if target.dead then return false end
	if target.side == unit.side then
		return (ability.nova == "ally" or ability.nova == "both") and target.hp < target.maxHp and not target.status.mortal
	end
	return ability.nova ~= "ally" and target.visible and self:Sees(unit, target)
end

function Battle:Nova(unit, ability)
	self:Log(unit.name .. ": " .. ability.name .. ".")
	local struck = {}
	for _, target in ipairs(self.units) do if self:InNova(unit, ability, target) then struck[#struck + 1] = target end end
	local zeal
	for _, target in ipairs(struck) do
		if target.side == unit.side then
			self:Heal(unit, target, ability)
		elseif not target.dead then
			self:Emit({ type = "flash", x = target.x, y = target.y, ability = ability })
			self.credit = unit
			zeal = zeal or self:Zeal(unit)
			self:Hurt(target, self:Roll(ability.damage) + zeal)
			if not target.dead and ability.daze then
				target.status.daze = ability.daze
				self:Emit({ type = "status", unit = target, text = "Dazed", visible = target.visible })
			end
			if not target.dead and ability.root then
				target.status.root, target.status.chill = ability.root, ability.chill
				self:Emit({ type = "status", unit = target, text = "Frozen", visible = target.visible })
			end
			if ability.mends then
				local patient
				for _, friend in ipairs(self:Living(unit.side)) do
					if friend.hp < friend.maxHp and not friend.status.mortal and (not patient or friend.hp / friend.maxHp < patient.hp / patient.maxHp) then patient = friend end
				end
				if patient then self:Mend(patient, ability.mends) end
			end
		end
	end
end

---------------------------------------------------------------- movement
function Battle:Scorch(unit)
	local tile = Rules.Tile(self.map, unit.x, unit.y)
	if (tile.fire or tile.ground == "lava") and not unit.dead and not unit.def.fireproof and not (unit.perks and unit.perks.fireproof) then
		self.credit = nil
		self:Deed(unit, "burned", 2)
		self:Log(unit.name .. " is burned by the " .. (tile.fire and "flames" or "lava") .. ".", unit.side == "player" and "bad" or nil)
		self:Hurt(unit, 2, { pure = true })
	end
end

function Battle:SpringTrap(unit)
	local key = Rules.Key(unit.x, unit.y)
	local trap = self.traps[key]
	if not trap or trap.side == unit.side then return end
	self.traps[key] = nil
	self:Emit({ type = "trap", x = trap.x, y = trap.y, on = false })
	self:Log(unit.name .. " springs the trap!", "good")
	self.credit = trap.owner
	self:Explode(trap.x, trap.y, trap.ability.radius, trap.ability.damage, trap.ability.objectDamage,
		trap.ability.ignite, trap.side)
end

function Battle:React(mover)
	for _, watcher in ipairs(self:Living(other(mover.side))) do
		if watcher.status.overwatch and not mover.dead then
			local ability = self:Ability(watcher, watcher.basic)
			if (watcher.side == "enemy" or mover.visible) and self:CanTarget(watcher, ability, mover) then
				watcher.status.overwatch = nil
				self:Resolve(watcher, mover, ability, true)
			end
		end
	end
end

-- Walks a path tile by tile. scramble: a pod's free move, which draws no reaction shots.
function Battle:Walk(unit, path, scramble)
	for index, step in ipairs(path) do
		local blocker = self:UnitAt(step.x, step.y)
		if blocker and blocker.side ~= unit.side then break end -- bumped into someone unseen
		if blocker and index == #path then break end
		local fromX, fromY = unit.x, unit.y
		unit.x, unit.y = step.x, step.y
		local seenBefore = unit.visible
		if unit.side == "enemy" then
			unit.visible = false
			for _, watcher in ipairs(self:Living("player")) do
				if self:Sees(watcher, unit) then unit.visible = true break end
			end
		end
		self:Emit({ type = "step", unit = unit, fromX = fromX, fromY = fromY, x = step.x, y = step.y,
			visible = unit.visible or seenBefore, after = unit.visible, last = index == #path })
		if unit.side == "player" then self:UpdateSight() end
		self:Scorch(unit)
		if not unit.dead then self:SpringTrap(unit) end
		if not unit.dead and not scramble then self:React(unit) end
		if unit.dead then break end
	end
	-- Passing through an ally is fine, but nobody may end on a shared tile.
	self:Separate(unit)
	self:Emit({ type = "stop", unit = unit })
end

function Battle:Separate(unit)
	if unit.dead then return end
	for _, mate in ipairs(self.units) do
		if mate ~= unit and not mate.dead and mate.x == unit.x and mate.y == unit.y then
			local nodes = Rules.Flood(self.map, unit.x, unit.y, 6, function(x, y)
				local blocker = self:UnitAt(x, y)
				return blocker and blocker ~= unit and "pass" or nil
			end)
			local best
			for _, node in pairs(nodes) do
				if node.from and node.stop and (not best or node.cost < best.cost) then best = node end
			end
			if best then
				self:Emit({ type = "step", unit = unit, fromX = unit.x, fromY = unit.y, x = best.x, y = best.y,
					visible = unit.visible, after = unit.visible, last = true })
				unit.x, unit.y = best.x, best.y
			end
			return
		end
	end
end

function Battle:Move(unit, x, y)
	if self.over or self.deploying or unit.dead or unit.side ~= self.side or unit.ap <= 0 then return false end
	local nodes = self:Reach(unit)
	local node = nodes[Rules.Key(x, y)]
	if not node or not node.stop or not node.from then return false end
	unit.ap = unit.ap - (node.cost <= self:MoveAllowance(unit) and 1 or 2)
	self:Walk(unit, Rules.Path(nodes, x, y))
	self:UpdateSight()
	self:CheckEnd()
	return true
end

---------------------------------------------------------------- turns
function Battle:CheckEnd()
	if self.over then return true end
	local standing = 0 -- companions can't carry anyone home
	for _, unit in ipairs(self:Living("player")) do if not unit.owner and not unit.guest then standing = standing + 1 end end
	if standing == 0 then
		self.over = "defeat"
	elseif self.boss and not self:Boss() or #self:Living("enemy") == 0 and not (self.waves and #self.waves > 0) then
		self.over = "victory"
	end
	if self.over then self:Emit({ type = "over", result = self.over }) end
	return self.over ~= nil
end

function Battle:BurnDown()
	for x = 1, self.map.width do
		for y = 1, self.map.height do
			local tile = self.map.tiles[x][y]
			if tile and tile.fire then
				if tile.object and tile.object.wood then self:DamageObject(x, y, 2) end
				tile.fire = tile.fire - 1
				if tile.fire <= 0 then
					tile.fire = nil
					self:Emit({ type = "fire", x = x, y = y, on = false })
				end
			end
		end
	end
end

-- Corrupted Blood: hurts its bearers, then jumps to whoever stands beside them.
function Battle:Infect(side)
	local bearers = {}
	for _, unit in ipairs(self:Living(side)) do if unit.status.plague then bearers[#bearers + 1] = unit end end
	local caught = {}
	for _, unit in ipairs(bearers) do
		local left = unit.status.plague - 1
		if left > 0 then
			for _, mate in ipairs(self:Living(side)) do
				if not mate.status.plague and max(abs(mate.x - unit.x), abs(mate.y - unit.y)) == 1 then caught[mate] = max(caught[mate] or 0, left) end
			end
		end
	end
	for _, unit in ipairs(bearers) do
		unit.status.plague = unit.status.plague > 1 and unit.status.plague - 1 or nil
		self.credit = self:Boss()
		self:Hurt(unit, 1, { pure = true })
	end
	for _, mate in ipairs(self:Living(side)) do
		if caught[mate] then
			mate.status.plague = caught[mate]
			self:Emit({ type = "status", unit = mate, text = "Corrupted Blood", visible = mate.visible })
			self:Log("The corrupted blood spreads to " .. mate.name .. ".", "bad")
		end
	end
end

function Battle:BeginSide(side)
	self.side = side
	if side == "player" then
		self.round = self.round + 1
		self:BurnDown()
		for key, pool in pairs(self.pools) do
			pool.turns = pool.turns - 1
			if pool.turns <= 0 then self.pools[key] = nil end
		end
	end
	self:Emit({ type = "turn", side = side, round = self.round })
	for _, unit in ipairs(self.units) do unit.assailed = nil end
	if side == "player" then
		local captive, boss = self:Captive(), self.boss and self:Boss()
		if captive and self.round >= Battle.EXECUTION then
			self.credit = nil
			self:Log("Too late for " .. captive.name .. ".", "bad")
			self:Hurt(captive, 999, { pure = true })
		end
		if boss then ZC.Bosses[self.boss].Player(self, boss) end
		self:Forewarn()
	end
	self:Infect(side)
	for _, unit in ipairs(self:Living(side)) do
		unit.ap = unit.status.bound and 0 or unit.def.ap or 2
		unit.acted = nil
		if unit.status.fear then unit.status.fear, unit.ap = nil, max(0, unit.ap - 1) end
		if unit.def.boss then unit.status.sleep, unit.status.stun = nil, nil end
		unit.status.overwatch, unit.status.hunker, unit.status.bulwark, unit.status.evade = nil, nil, nil, nil
		unit.status.immune, unit.status.presence = nil, nil
		if unit.status.sleep then
			unit.status.sleep = unit.status.sleep > 1 and unit.status.sleep - 1 or nil
			unit.ap = 0
			self:Emit({ type = "status", unit = unit, text = "Asleep", visible = unit.visible })
		end
		if unit.status.stun then
			unit.status.stun, unit.ap = nil, 0
			self:Emit({ type = "status", unit = unit, text = "Stunned", visible = unit.visible })
		end
		for id, turns in pairs(unit.cooldowns) do unit.cooldowns[id] = turns > 1 and turns - 1 or nil end
		if unit.status.dot then
			unit.status.dot = unit.status.dot > 1 and unit.status.dot - 1 or nil
			self.credit = self.units[unit.dotOwner]
			self:Hurt(unit, unit.dotDamage, { pure = true })
			if self.credit and self.credit.perks and self.credit.perks.siphon then self:Mend(self.credit, 1) end
		end
		if unit.status.hot then
			unit.status.hot = unit.status.hot > 1 and unit.status.hot - 1 or nil
			self:Mend(unit, unit.hotAmount)
		end
		if unit.perks and unit.perks.regen then self:Mend(unit, unit.perks.regen) end
		if self:Pool(unit.x, unit.y) and not unit.status.bound then
			if side == "enemy" then self:Mend(unit, 3)
			else
				self.credit = nature("a pool of blood")
				self:Hurt(unit, 1, { pure = true })
			end
		end
		self:Scorch(unit)
	end
	if side == "player" and self.water then
		local hurt = {}
		for _, unit in ipairs(self:Living("player")) do if unit.hp < unit.maxHp and not unit.status.mortal then hurt[#hurt + 1] = unit end end
		if #hurt > 0 then self:Mend(hurt[self.random(#hurt)], self.random(1, 2)) end
	end
	self:UpdateSight()
	if side == "enemy" and not self:CheckEnd() then self:Events() end
	self:CheckEnd()
end

function Battle:EndSide()
	if self.over or self.deploying then return end
	for _, unit in ipairs(self:Living(self.side)) do
		unit.ap = 0
		for _, name in ipairs({ "chill", "daze", "root", "storm", "mortal", "stealth" }) do
			local left = unit.status[name]
			if left then unit.status[name] = left > 1 and left - 1 or nil end
		end
		unit.status.taunt = nil
	end
	self:BeginSide(other(self.side))
end

-- Runs one enemy's turn. The UI calls this again once the events have played.
-- Returns false when no enemy is left to act and the turn went back to the player.
function Battle:StepEnemy()
	if self.over or self.side ~= "enemy" then return false end
	for _, unit in ipairs(self:Living("enemy")) do
		if unit.awake and not unit.acted then
			unit.acted = true
			ZC.AI.Act(self, unit)
			self:UpdateSight()
			self:CheckEnd()
			return not self.over
		end
	end
	self:EndSide()
	return false
end
