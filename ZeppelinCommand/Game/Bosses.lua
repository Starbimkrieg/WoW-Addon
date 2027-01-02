-- What each final boss does besides its ordinary attacks. Called by the battle:
--   Player(battle, boss)  as the player's turn begins, to give warning
--   Enemy(battle, boss)   as the enemy's turn begins
-- Anything to remember goes on the boss unit itself, as plain data, so that it is saved.
local _, ZC = ...
local Rules = ZC.Rules
local Bosses = {}
ZC.Bosses = Bosses

---------------------------------------------------------------- Hakkar
Bosses.hakkar = {}

-- Every third round he gathers blood, and a turn later drinks from everyone he can see.
function Bosses.hakkar.Player(battle, boss)
	if not boss.awake then return end
	boss.hunger = (boss.hunger or 0) + 1
	if boss.hunger % 3 == 0 then
		boss.status.siphon = true
		battle:Emit({ type = "status", unit = boss, text = "Gathers blood!", visible = boss.visible })
		battle:Log("Hakkar gathers blood. Get out of his sight before his turn.", "bad")
	end
end

function Bosses.hakkar.Enemy(battle, boss)
	if boss.status.siphon then
		boss.status.siphon = nil
		battle:Emit({ type = "flash", x = boss.x, y = boss.y, ability = { bolt = "fire" } })
		local drunk, poison = 0, 0
		for _, unit in ipairs(battle:Living("player")) do
			if not unit.status.bound and Rules.HasLine(battle.map, boss.x, boss.y, unit.x, unit.y) then
				battle:Emit({ type = "flash", x = unit.x, y = unit.y, ability = { bolt = "shadow" } })
				if unit.status.plague then
					poison = poison + 1
				else
					battle.credit = boss
					battle:Hurt(unit, 3, { pure = true })
					drunk = drunk + 1
				end
			end
		end
		if drunk > 0 then battle:Log(("Hakkar drinks the blood of %d."):format(drunk), "bad") battle:Mend(boss, drunk * 2) end
		if poison > 0 then
			battle:Log("Corrupted blood burns Hakkar from within!", "good")
			battle.credit = nil
			battle:Hurt(boss, poison * 4, { pure = true })
		end
		if boss.dead then return end
	end
	-- His priests answer twice.
	local phase = boss.hp <= boss.maxHp / 3 and 2 or boss.hp <= boss.maxHp * 2 / 3 and 1 or 0
	if phase > (boss.phase or 0) then
		boss.phase = phase
		battle:Log("Hakkar calls his faithful.", "warn")
		battle:Reinforce({ "blood_priest", "berserker" }, { 7, 9 })
	end
end

---------------------------------------------------------------- Onyxia
-- On the ground she fights like any beast. At two thirds of her health she takes to the air, where melee can't reach
-- her, whelps hatch, and she breathes fire across a lane that is marked a turn ahead. After four rounds, or once badly
-- hurt, she lands: now the ground itself erupts, also marked ahead, and her roar costs everyone near an action.
Bosses.onyxia = {}
local PERCH = { 7, 8 }

-- The four rows or columns that would catch the most fighters.
local function lane(battle)
	local map, best, caught = battle.map, nil, -1
	for _, across in ipairs({ true, false }) do
		for first = 1, (across and map.height or map.width) - 3 do
			local count = 0
			for _, unit in ipairs(battle:Living("player")) do
				local at = across and unit.y or unit.x
				if at >= first and at <= first + 3 then count = count + 1 end
			end
			if count > caught then best, caught = { across = across, first = first }, count end
		end
	end
	local tiles = {}
	for a = best.first, best.first + 3 do
		for b = 1, best.across and map.width or map.height do
			local x, y = best.across and b or a, best.across and a or b
			if Rules.Tile(map, x, y) then tiles[#tiles + 1] = { x = x, y = y } end
		end
	end
	return tiles
end

local function whelps(battle, count)
	battle:Log("Whelps hatch at the edges of the cavern!", "warn")
	for _, gate in ipairs(battle:Entrances(2)) do
		local brood = {}
		for i = 1, count do brood[i] = "onyxian_whelp" end
		battle:Emit({ type = "wave", x = gate[1], y = gate[2] })
		battle:Reinforce(brood, gate)
	end
end

local function fly(battle, boss, up)
	boss.status.flying = up or nil
	if up then boss.x, boss.y = 0, 0 boss.x, boss.y = battle:FreeSpot(PERCH[1], PERCH[2]) end
	battle:Emit({ type = "fly", unit = boss, x = boss.x, y = boss.y, up = up })
	battle:UpdateSight()
end

function Bosses.onyxia.Player(battle, boss)
	if not boss.awake then return end
	if boss.phase == 1 then
		boss.air = (boss.air or 0) + 1
		if boss.air % 2 == 1 then
			battle.marked, battle.markedDamage = lane(battle), 6
			battle:Log("Onyxia takes a deep breath. Get off the red ground before her turn!", "bad")
			battle:Emit({ type = "status", unit = boss, text = "Deep Breath!", visible = boss.visible })
		end
	elseif boss.phase == 2 then
		boss.ground = (boss.ground or 0) + 1
		if boss.ground % 2 == 0 then
			battle.marked, battle.markedDamage = {}, 4
			local seen = {}
			for _, unit in ipairs(battle:Living("player")) do
				for _, spot in ipairs(battle:Area(unit.x, unit.y, 1)) do
					local key = Rules.Key(spot.x, spot.y)
					if not seen[key] then seen[key] = true table.insert(battle.marked, spot) end
				end
			end
			battle:Log("The ground cracks beneath your feet. Get off the red tiles!", "bad")
		end
	end
end

function Bosses.onyxia.Enemy(battle, boss)
	local breath = battle.marked
	if breath then
		battle:Erupt(boss)
		if battle:CheckEnd() then return end
	end
	if not boss.awake then return end
	local phase = boss.phase or 0
	if phase == 0 and boss.hp <= boss.maxHp * 2 / 3 then
		boss.phase, boss.air, boss.ap = 1, 0, 0
		battle:Log("Onyxia beats her wings and rises. Only ranged attacks can reach her now.", "warn")
		fly(battle, boss, true)
		whelps(battle, 3)
	elseif phase == 1 and (boss.hp <= boss.maxHp / 3 or boss.air >= 4) then
		boss.phase, boss.ground = 2, 0
		battle:Log("Onyxia crashes down. The cavern shakes!", "warn")
		fly(battle, boss, false)
	elseif phase == 1 then
		if boss.air == 2 then whelps(battle, 2) end
		-- Fireballs at whoever is easiest to hit: one on a turn she also breathes, otherwise two.
		for _ = 1, breath and 1 or 2 do
			local best, chance
			for _, unit in ipairs(battle:Targets(boss, battle:Ability(boss, "onyxia_fireball"))) do
				if not unit.status.bound then
					local odds = Rules.HitChance(battle.map, boss, unit, battle:Ability(boss, "onyxia_fireball")).chance * 0.5 ^ (unit.assailed or 0)
					if not chance or odds > chance then best, chance = unit, odds end
				end
			end
			if best then battle:Use(boss, "onyxia_fireball", best) end
			if battle:CheckEnd() then return end
		end
	elseif phase == 2 and boss.ground % 3 == 0 and boss.ground > 0 then
		battle:Log("Onyxia roars. Everyone near her loses heart.", "bad")
		battle:Emit({ type = "status", unit = boss, text = "Bellowing Roar!", visible = boss.visible })
		for _, unit in ipairs(battle:Living("player")) do
			if not unit.status.bound and Rules.Distance(boss.x, boss.y, unit.x, unit.y) <= 5.5 then
				unit.status.fear = true
				battle:Emit({ type = "status", unit = unit, text = "Afraid", visible = true })
			end
		end
	end
end

---------------------------------------------------------------- shared
local function fighters(battle)
	local list = {}
	for _, unit in ipairs(battle:Living("player")) do if not unit.status.bound then list[#list + 1] = unit end end
	return list
end

-- Collects tiles to mark, each once.
local function collector(battle, damage)
	local seen = {}
	battle.marked, battle.markedDamage = {}, damage
	return function(x, y)
		local key = Rules.Key(x, y)
		if seen[key] or not Rules.Tile(battle.map, x, y) then return end
		seen[key] = true
		table.insert(battle.marked, { x = x, y = y })
	end
end

local function phaseOf(boss) return boss.hp <= boss.maxHp / 3 and 2 or boss.hp <= boss.maxHp * 2 / 3 and 1 or 0 end

---------------------------------------------------------------- Emperor Thaurissan
-- Every other turn lines of fire are marked that cross beneath two fighters. At two thirds and one third of his health
-- a shield of flame protects him until his fireguards are dead. Moira heals him; if she dies, he rages.
Bosses.thaurissan = {}

function Bosses.thaurissan.Player(battle, boss)
	if not boss.awake then return end
	boss.beat = (boss.beat or 0) + 1
	if boss.beat % 2 == 1 then return end
	local mark, list = collector(battle, 5), fighters(battle)
	for _ = 1, math.min(2, #list) do
		local unit = table.remove(list, battle.random(#list))
		for step = -4, 4 do mark(unit.x + step, unit.y) mark(unit.x, unit.y + step) end
	end
	battle:Emit({ type = "status", unit = boss, text = "Burn!", visible = boss.visible })
	battle:Log("The Emperor raises his hand. Lines of fire will cross the hall: get off the red ground!", "bad")
end

function Bosses.thaurissan.Enemy(battle, boss)
	if battle.marked then
		battle:Erupt(boss)
		if battle:CheckEnd() then return end
	end
	if phaseOf(boss) > (boss.phase or 0) then
		boss.phase = phaseOf(boss)
		battle:Log("Flames close around the Emperor. Nothing hurts him while his fireguards stand!", "warn")
		battle:Reinforce({ "fireguard" }, { 4, 8 })
		battle:Reinforce({ "fireguard" }, { 11, 8 })
		boss.status.aflame = true
		battle:Emit({ type = "status", unit = boss, text = "Shielded by flame", visible = boss.visible })
	end
end

function Bosses.thaurissan.Death(battle, boss, dead)
	if not boss or boss == dead then return end
	if dead.type == "moira" then
		boss.enraged = true
		battle:Emit({ type = "status", unit = boss, text = "Enraged!", visible = boss.visible })
		battle:Log("The Emperor sees Moira fall. His blows land harder now.", "bad")
	elseif dead.type == "fireguard" and boss.status.aflame and not battle:Find(function(unit) return unit.type == "fireguard" end) then
		boss.status.aflame = nil
		battle:Emit({ type = "status", unit = boss, text = "The flames die", visible = boss.visible })
		battle:Log("The Emperor's shield of flame goes out!", "good")
	end
end

---------------------------------------------------------------- King Gordok
-- By turns he charges down a marked path and has boulders hurled at the squad, which stay behind as cover.
-- A charge that hits no one leaves him reeling for a turn: he does nothing and takes 2 more damage from every hit.
Bosses.gordok = {}

-- From the boss through a fighter and on, until something solid is in the way.
local function path(battle, boss, unit, mark)
	local dx, dy = unit.x - boss.x, unit.y - boss.y
	local length = math.max(0.1, (dx * dx + dy * dy) ^ 0.5)
	dx, dy = dx / length, dy / length
	local x, y, ground = boss.x, boss.y, Rules.Tile(battle.map, boss.x, boss.y).height
	for step = 1, 32 do
		local px, py = boss.x + dx * step / 2, boss.y + dy * step / 2
		local cx, cy = math.floor(px + 0.5), math.floor(py + 0.5)
		local tile = Rules.Tile(battle.map, cx, cy)
		if not tile or math.abs(tile.height - ground) > 1 or tile.object and tile.object.cover == 2 then break end
		x, y, ground = cx, cy, tile.height
		for ax = cx - 1, cx + 1 do
			for ay = cy - 1, cy + 1 do
				if (ax - px) ^ 2 + (ay - py) ^ 2 <= 0.95 then mark(ax, ay) end
			end
		end
	end
	return x, y
end

function Bosses.gordok.Player(battle, boss)
	if not boss.awake or boss.status.reeling then return end
	boss.beat = (boss.beat or 0) + 1
	local list = fighters(battle)
	if #list == 0 then return end
	local wild = boss.hp <= boss.maxHp / 2
	if boss.beat % 3 == 1 or wild and boss.beat % 3 == 0 then
		local far, distance
		for _, unit in ipairs(list) do
			local d = Rules.Distance(boss.x, boss.y, unit.x, unit.y)
			if not distance or d > distance then far, distance = unit, d end
		end
		boss.rushX, boss.rushY = path(battle, boss, far, collector(battle, 6))
		if #battle.marked == 0 then battle.marked, boss.rushX = nil, nil return end
		battle:Emit({ type = "status", unit = boss, text = "Lowers his head!", visible = boss.visible })
		battle:Log("King Gordok is about to charge. Clear the red path, and he will run himself senseless.", "bad")
	elseif boss.beat % 3 == 2 then
		local mark = collector(battle, 4)
		boss.rocks = {}
		for _ = 1, math.min(wild and 3 or 2, #list) do
			local unit = table.remove(list, battle.random(#list))
			boss.rocks[#boss.rocks + 1] = { x = unit.x, y = unit.y }
			for _, spot in ipairs(battle:Area(unit.x, unit.y, 1)) do mark(spot.x, spot.y) end
		end
		battle:Log("The ogres in the stands heave up boulders. Get off the red ground!", "bad")
	end
end

-- A boulder stays where it fell if nobody is there and the way around it is clear.
local function drop(battle, spot)
	local tile = Rules.Tile(battle.map, spot.x, spot.y)
	if tile.object or tile.fire or tile.ground == "lava" or battle:UnitAt(spot.x, spot.y) then return end
	for ax = spot.x - 1, spot.x + 1 do
		for ay = spot.y - 1, spot.y + 1 do
			if Rules.Tile(battle.map, ax, ay) and Rules.Tile(battle.map, ax, ay).object then return end
		end
	end
	tile.object = battle:MakeObject("rubble")
	battle:Emit({ type = "object", x = spot.x, y = spot.y, built = "rubble" })
end

function Bosses.gordok.Enemy(battle, boss)
	boss.status.reeling = nil
	if battle.marked and boss.rushX then
		local x, y = boss.rushX, boss.rushY
		boss.rushX, boss.rushY = nil, nil
		local caught = battle:Erupt(boss, "stone", 99)
		local fromX, fromY = boss.x, boss.y
		boss.x, boss.y = 0, 0
		boss.x, boss.y = battle:FreeSpot(x, y)
		battle:Emit({ type = "rush", unit = boss, fromX = fromX, fromY = fromY, x = boss.x, y = boss.y })
		for _, unit in ipairs(caught) do
			if not unit.dead then
				unit.status.fear = true
				battle:Emit({ type = "status", unit = unit, text = "Knocked down", visible = true })
			end
		end
		if #caught == 0 then
			boss.status.reeling, boss.ap, boss.acted = true, 0, true
			battle:Emit({ type = "status", unit = boss, text = "Reeling!", visible = boss.visible })
			battle:Log("King Gordok hits nothing but stone. Now is the time to strike!", "good")
		else
			boss.ap = 1
		end
		battle:UpdateSight()
	elseif battle.marked then
		battle:Erupt(boss, "stone", 3)
		for _, spot in ipairs(boss.rocks or {}) do drop(battle, spot) end
		boss.rocks = nil
	end
	if battle:CheckEnd() then return end
	if phaseOf(boss) > (boss.phase or 0) then
		boss.phase = phaseOf(boss)
		battle:Log("King Gordok bellows for his guards.", "warn")
		for _, gate in ipairs(battle:Entrances(2)) do
			battle:Emit({ type = "wave", x = gate[1], y = gate[2] })
			battle:Reinforce({ "ogre_brute" }, gate)
		end
	end
end
