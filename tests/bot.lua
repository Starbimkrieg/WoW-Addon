-- A simple scripted player, shared by the tests. Returns check(battle), play(unit, battle) and run(battle).
local ZC = ...
local Rules, Data = ZC.Rules, ZC.Data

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
	for _ = 1, 8 do
		if u.dead or b.over or u.ap <= 0 then return end
		if b:Marked(u.x, u.y) then -- off the red ground first
			local out
			for _, n in pairs(b:Reach(u)) do
				if n.stop and n.from and not b:Marked(n.x, n.y) and (not out or n.cost < out.cost or n.cost == out.cost and Rules.Key(n.x, n.y) < Rules.Key(out.x, out.y)) then out = n end
			end
			if out then b:Move(u, out.x, out.y) end
			if u.dead or b.over or u.ap <= 0 then return end
		end
		-- try every ability in random order on the best target, sometimes; else move
		local acted, prepared = false, false
		local bestId, bestTarget, bestValue, bx, by
		for _, id in ipairs(u.abilities) do
			local a = b:Ability(u, id)
			if not prepared and b:Usable(u, id) then
				-- abilities without a target of their own
				local there = 0
				for _, e in ipairs(b:Living("enemy")) do if e.visible and Rules.Distance(u.x, u.y, e.x, e.y) < 10 then there = there + 1 end end
				if a.nova then
					local n = 0
					for _, t in ipairs(b.units) do if b:InNova(u, a, t) then n = n + 1 end end
					if n * 3 > (bestValue or 1.5) then bestId, bestTarget, bestValue, bx = id, nil, n * 3, nil end
				elseif (a.presence or a.stealth) and there > 0 and not u.status.presence and not u.status.stealth then
					assert(b:Use(u, id)) prepared = true
				elseif a.kind == "summon" and there > 0 then
					for _, spot in ipairs(b:Area(u.x, u.y, 2)) do
						if b:CanTargetTile(u, a, spot.x, spot.y) and not b:UnitAt(spot.x, spot.y) then assert(b:Use(u, id, nil, spot.x, spot.y)) prepared = true break end
					end
				end
				for _, t in ipairs(b:Targets(u, a)) do
					local value
					if t.status.aflame then value = 0 -- the shield takes it all
					elseif a.kind == "heal" then value = (t.maxHp - t.hp) >= 4 and 5 or 0
					elseif a.infuse then value = t.ap == 0 and 4 or 0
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
		if prepared then
			acted = true
		elseif bestId then
			acted = b:Use(u, bestId, bestTarget, not bestTarget and bx or nil, by)
			assert(acted, bestId .. " refused a legal target")
		else
			local choice, score
			for _, n in pairs(b:Reach(u, 1)) do
				if n.stop and n.from then
					local near = 99
					for _, e in ipairs(b:Living("enemy")) do near = math.min(near, Rules.Distance(n.x, n.y, e.x, e.y)) end
					local s = -math.abs(near - (b:Ability(u, u.basic).melee and 1 or 5)) + (Rules.HasAnyCover(b.map, n.x, n.y) and 3 or 0) + math.random() * math.max(1, b.round - 20) -- wanders once it is stuck
					local captive = b:Captive()
					if captive then s = s - Rules.Distance(n.x, n.y, captive.x, captive.y) end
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

-- Plays a battle to its end, stopping after 60 rounds.
local function run(b)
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
end
return check, play, run
