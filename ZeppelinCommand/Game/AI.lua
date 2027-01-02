-- Troll tactics: score every tile in reach by the best attack from it and how safe it is.
local _, ZC = ...
local Rules, Data, Battle = ZC.Rules, ZC.Data, ZC.Battle
local AI = {}
ZC.AI = AI
AI.SPREAD = 0.5

local max, min = math.max, math.min

local function sortedNodes(nodes)
	local list = {}
	for key, node in pairs(nodes) do
		if node.stop then
			node.key = key
			list[#list + 1] = node
		end
	end
	table.sort(list, function(a, b) return a.key < b.key end)
	return list
end

-- How exposed a tile is: 0 is safe, higher is worse.
local function danger(battle, unit, x, y, foes)
	local total = 0
	for _, foe in ipairs(foes) do
		if Rules.HasLine(battle.map, foe.x, foe.y, x, y) then
			local cover = Rules.CoverAgainst(battle.map, x, y, foe.x, foe.y)
			total = total + (cover == 2 and 0.5 or cover == 1 and 1.4 or 3)
		end
	end
	local tile = Rules.Tile(battle.map, x, y)
	if (tile.fire or tile.ground == "lava") and not unit.def.fireproof then total = total + 6 end
	return total
end

local function foesOf(battle, unit)
	local foes = {}
	for _, foe in ipairs(battle:Living("player")) do if not foe.status.stealth and not foe.status.bound then foes[#foes + 1] = foe end end
	if unit.status.taunt then
		for _, foe in ipairs(foes) do
			if foe.id == unit.status.taunt then return foes, { foe } end
		end
	end
	return foes, foes
end

-- Best target for the basic attack from (x, y): expected damage, with a bonus for a likely kill.
local function bestShot(battle, unit, ability, x, y, targets)
	local best, bestScore
	for _, foe in ipairs(targets) do
		if battle:CanTarget(unit, ability, foe, x, y) then
			local odds = Rules.HitChance(battle.map, unit, foe, ability, x, y)
			local average = (ability.damage[1] + ability.damage[2]) / 2
			local score = odds.chance / 100 * average * (1 + odds.crit / 200)
			if foe.hp + foe.absorb <= average then score = score + 2 * odds.chance / 100 end
			-- Trolls spread out: each attack a fighter has already taken this turn makes them less tempting.
			score = score * AI.SPREAD ^ (foe.assailed or 0)
			if not bestScore or score > bestScore then best, bestScore = foe, score end
		end
	end
	return best, bestScore or 0
end

local function nearest(targets, x, y)
	local distance = 99
	for _, foe in ipairs(targets) do distance = min(distance, Rules.Distance(x, y, foe.x, foe.y)) end
	return distance
end

-- A woken pod member's free move: the safest close tile (melee trolls also close in).
function AI.Scramble(battle, unit)
	local foes = battle:Living("player")
	local nodes = battle:Reach(unit, 1)
	local best, bestScore
	for _, node in ipairs(sortedNodes(nodes)) do
		local score = -danger(battle, unit, node.x, node.y, foes) - node.cost * 0.05
		if unit.def.style == "melee" then score = score - nearest(foes, node.x, node.y) * 0.25 end
		if not bestScore or score > bestScore then best, bestScore = node, score end
	end
	if best and best.from then return { path = Rules.Path(nodes, best.x, best.y) } end
end

-- Walking distance to the nearest foe, so nobody gets stuck behind a wall.
local function approach(battle, unit, targets)
	local field = {}
	for _, foe in ipairs(targets) do
		local nodes = Rules.Flood(battle.map, foe.x, foe.y, 40, function() return nil end)
		for key, node in pairs(nodes) do field[key] = min(field[key] or 99, node.cost) end
	end
	return field
end

-- Anything beyond the basic attack that is ready and worth it from here. Returns true if something was used.
function AI.Special(battle, unit, targets)
	for _, id in ipairs(unit.def.abilities) do
		local ability = Data.abilities[id]
		if id ~= unit.basic and ability.kind ~= "heal" and battle:Usable(unit, id) then
			if ability.kind == "attack" then
				local foe = bestShot(battle, unit, ability, unit.x, unit.y, targets)
				if foe then return battle:Use(unit, id, foe) end
			elseif ability.nova then
				local struck = 0
				for _, foe in ipairs(targets) do if battle:InNova(unit, ability, foe) then struck = struck + 1 end end
				if struck > 1 or struck == 1 and battle.random(100) <= 35 then return battle:Use(unit, id) end
			elseif ability.kind == "aoe" then
				-- Two or more at once, or now and then a single one dug in behind cover.
				local best, x, y = 0, nil, nil
				for _, foe in ipairs(targets) do
					for _, center in ipairs(battle:Area(foe.x, foe.y, 1)) do
						if battle:CanTargetTile(unit, ability, center.x, center.y) then
							local caught = 0
							for _, spot in ipairs(battle:Area(center.x, center.y, ability.radius)) do
								local other = battle:UnitAt(spot.x, spot.y)
								if other then caught = caught + (other.side == unit.side and -2 or 1) end
							end
							if caught > best then best, x, y = caught, center.x, center.y end
						end
					end
				end
				if best > 1 or best == 1 and battle.random(100) <= 30 then return battle:Use(unit, id, nil, x, y) end
			end
		end
	end
	return false
end

function AI.Act(battle, unit)
	if unit.def.still or unit.status.flying then return end -- what flies is moved by its script
	local foes, targets = foesOf(battle, unit)
	if #foes == 0 or unit.ap <= 0 then return end
	local ability = Data.abilities[unit.basic]
	local melee = unit.def.style == "melee"

	-- Healers patch up a badly hurt friend first.
	local mending
	for _, id in ipairs(unit.def.abilities) do if Data.abilities[id].kind == "heal" then mending = id end end
	if unit.def.healer and battle:Usable(unit, mending) then
		local mend, patient = Data.abilities[mending], nil
		for _, friend in ipairs(battle:Living("enemy")) do
			if friend.hp <= friend.maxHp - 4 and not friend.def.still and battle:CanTarget(unit, mend, friend)
				and (not patient or friend.hp < patient.hp) then patient = friend end
		end
		if patient then battle:Use(unit, mending, patient) return end
	end

	-- Trolls that have gone a while without an attack stop hiding and come looking.
	local caution = 1 / (1 + (unit.idle or 0))
	unit.idle = (unit.idle or 0) + 1

	local nodes = battle:Reach(unit, 1)
	local field = approach(battle, unit, targets)
	local best, bestScore, bestFoe
	for _, node in ipairs(sortedNodes(nodes)) do
		local foe, shot = bestShot(battle, unit, ability, node.x, node.y, targets)
		local score = shot * (melee and 3 or 2) - danger(battle, unit, node.x, node.y, foes) * (melee and 0.3 or 1) * caution
		score = score - (field[node.key] or 50) * (foe and 0.02 or 0.45) - node.cost * 0.03
		if unit.hp < unit.maxHp and battle:Pool(node.x, node.y) then score = score + 1.5 end -- sanguine blood heals
		if not bestScore or score > bestScore then best, bestScore, bestFoe = node, score, foe end
	end
	if best and best.from then battle:Move(unit, best.x, best.y) end
	if unit.dead or battle.over then return end

	if AI.Special(battle, unit, targets) then unit.idle = 0 end
	if unit.dead or battle.over or unit.ap <= 0 then return end

	local foe = bestShot(battle, unit, ability, unit.x, unit.y, targets)
	if foe then
		unit.idle = 0
		battle:Use(unit, unit.basic, foe)
		return
	end

	-- Nothing to hit. Close in if melee or far away, otherwise wait on overwatch.
	if unit.ap > 0 then
		if melee or nearest(targets, unit.x, unit.y) > ability.range or unit.idle > 2 or battle.random(100) <= 50 then
			local again, goal, goalScore = battle:Reach(unit, 1), nil, nil
			for _, node in ipairs(sortedNodes(again)) do
				local score = -(field[node.key] or 50) - danger(battle, unit, node.x, node.y, foes) * 0.5 * caution
				if not goalScore or score > goalScore then goal, goalScore = node, score end
			end
			if goal and goal.from then battle:Move(unit, goal.x, goal.y) return end
		end
		if not melee then battle:Use(unit, "overwatch") end
	end
end
