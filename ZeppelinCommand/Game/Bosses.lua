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
		for b = 1, best.across and map.width or map.height do tiles[#tiles + 1] = best.across and { x = b, y = a } or { x = a, y = b } end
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
