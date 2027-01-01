-- Full battles with a simple scripted player: nothing may error, hang or break an invariant.
local ZC = {}
for _, file in ipairs({ "Rules", "Data", "Battle", "AI" }) do
	assert(loadfile(ROOT .. "/ZeppelinCommand/Game/" .. file .. ".lua"))("ZeppelinCommand", ZC)
end
local Rules, Data, Battle = ZC.Rules, ZC.Data, ZC.Battle

local function check(b)
	local used = {}
	for _, u in ipairs(b.units) do
		if not u.dead then
			local key = Rules.Key(u.x, u.y)
			assert(not used[key], "two units on one tile")
			used[key] = true
			assert(Rules.Walkable(b.map, u.x, u.y), "unit inside a prop")
			assert(u.hp > 0 and u.hp <= u.maxHp and u.ap >= 0)
		end
	end
end

local function play(u, b)
	for _ = 1, 6 do
		if u.dead or b.over or u.ap <= 0 then return end
		-- try every ability in random order on the best target, sometimes; else move
		local acted = false
		local bestId, bestTarget, bestValue, bx, by
		for _, id in ipairs(u.abilities) do
			local a = Data.abilities[id]
			if b:Usable(u, id) then
				for _, t in ipairs(b:Targets(u, a)) do
					local value
					if a.kind == "heal" then value = (t.maxHp - t.hp) >= 4 and 5 or 0
					elseif a.kind == "shield" then value = t.hp < t.maxHp and 3 or 0
					else value = Rules.HitChance(b.map, u, t, a).chance / 100 * (a.damage[1] + a.damage[2]) / 2 end
					if value > (bestValue or 1.5) then bestId, bestTarget, bestValue = id, t, value end
				end
				if a.kind == "aoe" then
					for _, t in ipairs(b:Living("enemy")) do
						if t.visible and b:CanTargetTile(u, a, t.x, t.y) and (bestValue or 0) < 3 then
							bestId, bestTarget, bestValue, bx, by = id, nil, 3, t.x, t.y
						end
					end
				end
			end
		end
		if bestId then
			acted = b:Use(u, bestId, bestTarget, not bestTarget and bx or nil, by)
			assert(acted, bestId .. " refused a legal target")
		else
			local choice, score
			for _, n in pairs(b:Reach(u, 1)) do
				if n.stop and n.from then
					local s = n.x + n.y + 2 * (Rules.HasAnyCover(b.map, n.x, n.y) and 2 or 0) + math.random()
					if not score or s > score then choice, score = n, s end
				end
			end
			if u.ap == 2 and choice then acted = b:Move(u, choice.x, choice.y) end
			if not acted and b:Usable(u, "overwatch") then b:Use(u, "overwatch") return end
		end
		check(b)
		if not acted then return end
	end
end

local wins, rounds, lost, games = 0, 0, 0, 200
for seed = 1, games do
	math.randomseed(seed)
	local b = Battle.New({ faction = seed % 2 == 0 and "Horde" or "Alliance" })
	while not b.over and b.round < 60 do
		for _, u in ipairs(b:Living("player")) do play(u, b) end
		b:EndSide()
		local guard = 0
		while b.side == "enemy" and not b.over do
			b:StepEnemy(); check(b)
			guard = guard + 1
			assert(guard < 20, "enemy turn never ends")
		end
		b.events = {}
	end
	assert(b.over, "battle " .. seed .. " never ended")
	if b.over == "victory" then wins = wins + 1 end
	rounds = rounds + b.round
	lost = lost + 4 - #b:Living("player")
end
print(("      scripted player: %d/%d wins, %.1f rounds, %.1f fallen per battle"):format(wins, games, rounds / games, lost / games))
