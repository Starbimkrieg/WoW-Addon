-- Battle state and every action in it. State changes at once; each change also pushes an
-- event, and the UI replays those events at its own pace. Events carry their own numbers.
local _, ZC = ...
local Rules, Data = ZC.Rules, ZC.Data
local Battle = {}
Battle.__index = Battle
ZC.Battle = Battle

local floor, max, min, abs = math.floor, math.max, math.min, math.abs

---------------------------------------------------------------- setup
-- options: map, faction ("Alliance"/"Horde"), random (function like math.random), plain (no clutter changes)
function Battle.New(options)
	options = options or {}
	local self = setmetatable({}, Battle)
	self.random = options.random or math.random
	self.events, self.units, self.traps = {}, {}, {}
	self.side, self.round = "player", 1
	self.podAwake = {}
	self.stats = { damage = 0, kills = 0, shots = 0, hits = 0 }

	local source = Data.maps[options.map or "ruins"]
	self.source = source
	-- Random clutter may not wall anyone off; reroll, then fall back to the plain map.
	for attempt = 1, 20 do
		self:BuildMap(source, options.plain or attempt == 20)
		if self:Connected(source) then break end
	end

	local faction = options.faction == "Horde" and "Horde" or "Alliance"
	for i, id in ipairs(Data.squad) do
		local look = Data.fighters[id][faction]
		local unit = self:AddUnit(id, "player", source.squad[i][1], source.squad[i][2])
		unit.name, unit.display = look.name, look.display
	end
	local seen = {}
	for _, entry in ipairs(source.enemies) do
		local unit = self:AddUnit(entry[1], "enemy", entry[2], entry[3])
		unit.pod = entry.pod
		unit.name = Data.fighters[entry[1]].title
		seen[unit.name] = (seen[unit.name] or 0) + 1
		if seen[unit.name] > 1 then unit.name = unit.name .. " " .. seen[unit.name] end
	end
	self:UpdateSight()
	return self
end

function Battle:BuildMap(source, plain)
	local map = { width = #source.heights[1], height = #source.heights, tiles = {} }
	self.map = map
	local letters = { C = "crate", K = "keg", R = "rubble", S = "ruin", T = "palm" }
	local reserved = {}
	for _, list in ipairs({ source.squad, source.enemies }) do
		for _, entry in ipairs(list) do
			local offset = type(entry[1]) == "string" and 1 or 0
			reserved[Rules.Key(entry[1 + offset], entry[2 + offset])] = true
		end
	end
	for x = 1, map.width do
		map.tiles[x] = {}
		for y = 1, map.height do
			local row = map.height - y + 1
			local height = tonumber(source.heights[row]:sub(x, x))
			local letter = source.props[row]:sub(x, x)
			local tile = { height = height, ground = height > 1 and "stone" or "grass" }
			if height == 1 and x >= 8 then tile.ground = "stone" end
			if letter == "," then tile.ground = "dirt" elseif letter == "w" then tile.ground = "water" end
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
			map.tiles[x][y] = tile
		end
	end
end

function Battle:Connected(source)
	local start = source.squad[1]
	local nodes = Rules.Flood(self.map, start[1], start[2], 99, function() return nil end)
	for _, entry in ipairs(source.squad) do
		if not nodes[Rules.Key(entry[1], entry[2])] then return false end
	end
	for _, entry in ipairs(source.enemies) do
		if not nodes[Rules.Key(entry[2], entry[3])] then return false end
	end
	return true
end

function Battle:MakeObject(kind)
	local def = Data.objects[kind]
	return { kind = kind, name = def.name, cover = def.cover, hp = def.hp, wood = def.wood, explodes = def.explodes }
end

function Battle:AddUnit(id, side, x, y)
	local def = Data.fighters[id]
	local unit = {
		id = #self.units + 1, type = id, def = def, side = side, name = def.title, x = x, y = y,
		hp = def.hp, maxHp = def.hp, armor = def.armor, aim = def.aim, crit = def.crit, dodge = def.dodge,
		move = def.move, display = def.display, class = def.class, abilities = def.abilities, basic = def.basic,
		ap = 2, absorb = 0, cooldowns = {}, status = {}, visible = side == "player", awake = side == "player",
	}
	self.units[unit.id] = unit
	return unit
end

---------------------------------------------------------------- queries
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
	local move = unit.move
	if unit.status.chill then move = move - 3 end
	return max(2, move)
end

-- Tiles the unit can reach now. node.cost <= allowance is one action, beyond that is a dash.
-- Enemies the player cannot see do not block the preview, so hidden units stay secret.
function Battle:Reach(unit, actions)
	actions = actions or unit.ap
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
	local ability = Data.abilities[id]
	if unit.dead or self.over or unit.side ~= self.side then return false, "Not your turn" end
	if unit.ap < ability.cost then
		return false, ability.cost == 2 and unit.ap == 1 and "Needs both actions" or "No actions left"
	end
	if (unit.cooldowns[id] or 0) > 0 then return false, "Ready in " .. unit.cooldowns[id] .. " turns" end
	return true
end

-- Can this ability be aimed at that unit from (x, y), default where the caster stands?
function Battle:CanTarget(unit, ability, target, x, y)
	x, y = x or unit.x, y or unit.y
	if target.dead then return false end
	if ability.kind == "attack" or ability.kind == "charge" then
		if target.side == unit.side or not target.visible then return false end
	elseif ability.kind == "heal" or ability.kind == "shield" then
		if target.side ~= unit.side then return false end
		if ability.kind == "heal" and target.hp >= target.maxHp then return false end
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

-- Kegs can be shot directly; they never dodge.
function Battle:CanShootObject(unit, ability, x, y)
	local tile = Rules.Tile(self.map, x, y)
	if not tile or not tile.object or not tile.object.explodes then return false end
	if ability.kind ~= "attack" or ability.melee then return false end
	return Rules.Range(unit.x, unit.y, x, y) <= ability.range and Rules.HasLine(self.map, unit.x, unit.y, x, y)
end

function Battle:CanTargetTile(unit, ability, x, y)
	local tile = Rules.Tile(self.map, x, y)
	if not tile or Rules.Range(unit.x, unit.y, x, y) > ability.range then return false end
	if not Rules.HasLine(self.map, unit.x, unit.y, x, y) then return false end
	if ability.kind == "aoe" then return true end
	if ability.kind == "blink" or ability.kind == "trap" then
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
	local squad = self:Living("player")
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
end

-- A spotted group gets one free move to cover, like an XCOM pod.
function Battle:WakePod(pod, spotter)
	if self.podAwake[pod] then return end
	self.podAwake[pod] = true
	self:Emit({ type = "alert", unit = spotter, x = spotter.x, y = spotter.y })
	self:Log("Gurubashi trolls spotted!", "warn")
	local group = {}
	for _, unit in ipairs(self:Living("enemy")) do
		if unit.pod == pod then
			unit.awake = true
			group[#group + 1] = unit
		end
	end
	for _, unit in ipairs(group) do
		local spot = not unit.dead and ZC.AI.Scramble(self, unit)
		if spot then self:Walk(unit, spot.path, true) end
	end
end

---------------------------------------------------------------- damage
function Battle:Roll(range) return self.random(range[1], range[2]) end

function Battle:Hurt(target, amount, info)
	info = info or {}
	if target.dead then return end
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
	if target.hp <= 0 then
		target.dead = true
		if target.side == "enemy" then self.stats.kills = self.stats.kills + 1 end
		self:Emit({ type = "death", unit = target, x = target.x, y = target.y, visible = target.visible })
		if target.side == "player" then
			self:Log(target.name .. " has fallen.", "bad")
		else
			self:Log(target.name .. " is slain.", "good")
		end
	else
		if target.side == "enemy" and not target.awake then self:WakePod(target.pod, target) end
		if target.def.enrages and not target.enraged and target.hp <= target.maxHp / 2 then
			target.enraged = true
			target.move = target.move + 2
			self:Emit({ type = "status", unit = target, text = "Enraged!", visible = target.visible })
			self:Log(target.name .. " flies into a rage: more damage, more speed.", "warn")
		end
	end
end

function Battle:Ignite(x, y, turns)
	local tile = Rules.Tile(self.map, x, y)
	if not tile or tile.ground == "water" or (tile.object and not tile.object.wood) then return end
	tile.fire = max(tile.fire or 0, turns)
	self:Emit({ type = "fire", x = x, y = y, on = true })
end

function Battle:DamageObject(x, y, amount)
	local tile = Rules.Tile(self.map, x, y)
	local object = tile and tile.object
	if not object then return end
	object.hp = object.hp - amount
	if object.hp > 0 then
		self:Emit({ type = "object", x = x, y = y, hit = true })
		return
	end
	tile.object = nil
	self:Emit({ type = "object", x = x, y = y, destroyed = object.kind })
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
		local amount = self:Roll(ability.damage) + (attacker.enraged and 2 or 0)
		if crit then amount = floor(amount * 1.5 + 0.5) end
		self:Log(("%s%s hits %s%s (%d%%)."):format(
			attacker.name, verb, target.name, crit and " critically" or "", odds.chance))
		self:Hurt(target, amount, { crit = crit })
		if not target.dead then
			if ability.chill then
				target.status.chill = ability.chill
				self:Emit({ type = "status", unit = target, text = "Chilled", visible = target.visible })
			end
			if ability.daze then
				target.status.daze = ability.daze
				self:Emit({ type = "status", unit = target, text = "Dazed", visible = target.visible })
			end
		end
	else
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

function Battle:Spend(unit, ability)
	unit.ap = unit.ap - ability.cost
	if ability.ends then unit.ap = 0 end
	if ability.cooldown then unit.cooldowns[ability.id] = ability.cooldown end
end

-- One entry point for every ability. target: unit. x, y: tile. Returns true if it happened.
function Battle:Use(unit, id, target, x, y)
	local ability = Data.abilities[id]
	if not self:Usable(unit, id) then return false end
	local kind = ability.kind

	if kind == "attack" and not target and x then
		if not self:CanShootObject(unit, ability, x, y) then return false end
		self:Spend(unit, ability)
		self:Emit({ type = "attack", unit = unit, ability = ability, hit = true, x = unit.x, y = unit.y,
			tx = x, ty = y, visible = true })
		self:DamageObject(x, y, 99)
	elseif kind == "attack" then
		if not target or not self:CanTarget(unit, ability, target) then return false end
		self:Spend(unit, ability)
		self:Resolve(unit, target, ability)
	elseif kind == "charge" then
		if not target or not self:CanTarget(unit, ability, target) then return false end
		local tile, nodes = self:ChargeTile(unit, ability, target)
		self:Spend(unit, ability)
		self:Walk(unit, Rules.Path(nodes, tile.x, tile.y))
		if not unit.dead and not target.dead
			and max(abs(unit.x - target.x), abs(unit.y - target.y)) == 1 then
			self:Resolve(unit, target, ability)
		end
	elseif kind == "aoe" then
		if not x or not self:CanTargetTile(unit, ability, x, y) then return false end
		self:Spend(unit, ability)
		self:Emit({ type = "cast", unit = unit, ability = ability, x = unit.x, y = unit.y, tx = x, ty = y, visible = true })
		self:Log(unit.name .. " casts " .. ability.name .. ".")
		self:Explode(x, y, ability.radius, ability.damage, ability.objectDamage, ability.ignite)
	elseif kind == "trap" then
		if not x or not self:CanTargetTile(unit, ability, x, y) then return false end
		self:Spend(unit, ability)
		self.traps[Rules.Key(x, y)] = { x = x, y = y, side = unit.side, ability = ability }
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
			local amount = min(target.maxHp - target.hp, self:Roll(ability.damage))
			target.hp = target.hp + amount
			self:Emit({ type = "heal", unit = target, amount = amount, hp = target.hp, visible = target.visible })
			self:Log(("%s heals %s for %d."):format(unit.name, target.name, amount))
		else
			target.absorb = ability.amount
			self:Emit({ type = "shield", unit = target, absorb = target.absorb, visible = target.visible })
			self:Log(("%s shields %s."):format(unit.name, target.name))
		end
	elseif kind == "self" then
		self:Spend(unit, ability)
		if id == "overwatch" then
			unit.status.overwatch = true
		elseif id == "hunker" then
			unit.status.hunker = true
		elseif id == "taunt" then
			unit.status.bulwark = true
			for _, enemy in ipairs(self:Living(other(unit.side))) do
				if enemy.visible and Rules.Range(unit.x, unit.y, enemy.x, enemy.y) <= 6 then
					enemy.status.taunt = unit.id
					self:Emit({ type = "status", unit = enemy, text = "Taunted", visible = true })
				end
			end
		end
		self:Emit({ type = "self", unit = unit, ability = ability, text = ability.name, visible = unit.visible })
	else
		return false
	end
	self:CheckEnd()
	return true
end

---------------------------------------------------------------- movement
function Battle:Scorch(unit)
	local tile = Rules.Tile(self.map, unit.x, unit.y)
	if tile.fire and not unit.dead then
		self:Log(unit.name .. " is burned by the flames.", unit.side == "player" and "bad" or nil)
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
	self:Explode(trap.x, trap.y, trap.ability.radius, trap.ability.damage, trap.ability.objectDamage,
		trap.ability.ignite, trap.side)
end

function Battle:React(mover)
	for _, watcher in ipairs(self:Living(other(mover.side))) do
		if watcher.status.overwatch and not mover.dead then
			local ability = Data.abilities[watcher.basic]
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
	if self.over or unit.dead or unit.side ~= self.side or unit.ap <= 0 then return false end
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
	if #self:Living("player") == 0 then
		self.over = "defeat"
	elseif #self:Living("enemy") == 0 then
		self.over = "victory"
	end
	if self.over then self:Emit({ type = "over", result = self.over }) end
	return self.over ~= nil
end

function Battle:BurnDown()
	for x = 1, self.map.width do
		for y = 1, self.map.height do
			local tile = self.map.tiles[x][y]
			if tile.fire then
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

function Battle:BeginSide(side)
	self.side = side
	if side == "player" then
		self.round = self.round + 1
		self:BurnDown()
	end
	self:Emit({ type = "turn", side = side, round = self.round })
	for _, unit in ipairs(self.units) do unit.assailed = nil end
	for _, unit in ipairs(self:Living(side)) do
		unit.ap = 2
		unit.acted = nil
		unit.status.overwatch, unit.status.hunker, unit.status.bulwark = nil, nil, nil
		for id, turns in pairs(unit.cooldowns) do unit.cooldowns[id] = turns > 1 and turns - 1 or nil end
		self:Scorch(unit)
	end
	self:UpdateSight()
	self:CheckEnd()
end

function Battle:EndSide()
	if self.over then return end
	for _, unit in ipairs(self:Living(self.side)) do
		unit.ap = 0
		for _, name in ipairs({ "chill", "daze" }) do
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
