-- Pure tactical rules: grid, sightlines, cover, pathfinding and hit chance.
-- Nothing in Game/ touches the WoW API, so it all runs under plain Lua 5.1 in tests/.
local _, ZC = ...
local Rules = {}
ZC.Rules = Rules

local floor, sqrt, max, min, abs, ceil = math.floor, math.sqrt, math.max, math.min, math.abs, math.ceil

Rules.NONE, Rules.HALF, Rules.FULL = 0, 1, 2
Rules.COVER_DEFENSE = { [0] = 0, [1] = 20, [2] = 40 }
Rules.SIGHT = 8.5
Rules.HIGH_GROUND_AIM = 10   -- per level above the target, up to two levels
Rules.LOW_GROUND_AIM = -10   -- flat, when below the target
Rules.EXPOSED_CRIT = 35      -- flanked or standing in the open
Rules.OVERWATCH_AIM = -15
Rules.DIRS = { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }

-- Heights in "levels". An eye sits below the top of full cover and above half cover.
local EYE = 0.9
local OBJECT_TOP = { [1] = 0.55, [2] = 1.5 }

---------------------------------------------------------------- grid
function Rules.Tile(map, x, y)
	local column = map.tiles[x]
	return column and column[y]
end

function Rules.Distance(ax, ay, bx, by)
	return sqrt((ax - bx) ^ 2 + (ay - by) ^ 2)
end

-- Range in whole tiles, as used by abilities and aim curves.
function Rules.Range(ax, ay, bx, by)
	return floor(Rules.Distance(ax, ay, bx, by) + 0.5)
end

-- Is a tile at most this far from the edge of the world?
function Rules.AtEdge(map, x, y, reach)
	for _, d in ipairs(Rules.DIRS) do
		for step = 1, reach do if not Rules.Tile(map, x + d[1] * step, y + d[2] * step) then return true end end
	end
	return false
end

function Rules.Walkable(map, x, y)
	local tile = Rules.Tile(map, x, y)
	return tile ~= nil and tile.object == nil
end

---------------------------------------------------------------- sightlines
local function rayClear(map, ax, ay, bx, by)
	if ax > bx or (ax == bx and ay > by) then ax, ay, bx, by = bx, by, ax, ay end
	local a, b = Rules.Tile(map, ax, ay), Rules.Tile(map, bx, by)
	local za, zb = a.height + EYE, b.height + EYE
	local steps = ceil(max(abs(bx - ax), abs(by - ay)) * 8)
	for i = 1, steps - 1 do
		local t = i / steps
		local px, py = ax + (bx - ax) * t, ay + (by - ay) * t
		local x, y = floor(px + 0.5), floor(py + 0.5)
		-- A ray that only grazes the corner where four tiles meet is not blocked there.
		local corner = abs(abs(px - x) - 0.5) < 0.07 and abs(abs(py - y) - 0.5) < 0.07
		if not corner and not (x == ax and y == ay) and not (x == bx and y == by) then
			local tile = Rules.Tile(map, x, y)
			local top = tile and tile.height or -9 -- nothing in the way over a hole in the world
			if tile and tile.object then top = top + OBJECT_TOP[tile.object.cover] end
			if top > za + (zb - za) * t then return false end
		end
	end
	return true
end

-- A unit hugging full cover can lean out to either side of it, as in XCOM.
local function vantages(map, x, y)
	local list = { { x, y } }
	local here = Rules.Tile(map, x, y)
	for _, d in ipairs(Rules.DIRS) do
		local wall = Rules.Tile(map, x + d[1], y + d[2])
		if wall and wall.object and wall.object.cover == Rules.FULL then
			for side = -1, 1, 2 do
				local lx, ly = x + d[2] * side, y + d[1] * side
				local lean = Rules.Tile(map, lx, ly)
				if lean and not lean.object and lean.height == here.height then
					list[#list + 1] = { lx, ly }
				end
			end
		end
	end
	return list
end

function Rules.HasLine(map, ax, ay, bx, by)
	if ax == bx and ay == by then return true end
	if rayClear(map, ax, ay, bx, by) then return true end
	local from, to = vantages(map, ax, ay), vantages(map, bx, by)
	for i, a in ipairs(from) do
		for j, b in ipairs(to) do
			if i + j > 2 and ((a[1] == b[1] and a[2] == b[2]) or rayClear(map, a[1], a[2], b[1], b[2])) then
				return true
			end
		end
	end
	return false
end

---------------------------------------------------------------- cover
-- Cover level that the neighbour in direction (dx, dy) gives to a unit standing on (x, y).
function Rules.CoverOnSide(map, x, y, dx, dy)
	local here, there = Rules.Tile(map, x, y), Rules.Tile(map, x + dx, y + dy)
	if not here or not there then return 0 end
	local rise = there.height - here.height
	local level = there.object and there.object.cover or 0
	if rise >= 2 or (rise == 1 and level > 0) then return Rules.FULL end
	if rise == 1 then return Rules.HALF end
	if rise < 0 then return (level == Rules.FULL and rise == -1) and Rules.HALF or 0 end
	return level
end

-- Best cover a unit on (x, y) has against a shooter on (sx, sy).
function Rules.CoverAgainst(map, x, y, sx, sy)
	local best = 0
	if sx ~= x then best = max(best, Rules.CoverOnSide(map, x, y, sx > x and 1 or -1, 0)) end
	if sy ~= y then best = max(best, Rules.CoverOnSide(map, x, y, 0, sy > y and 1 or -1)) end
	return best
end

-- Is the unit next to any cover at all? Used to tell "flanked" from "in the open".
function Rules.HasAnyCover(map, x, y)
	for _, d in ipairs(Rules.DIRS) do
		if Rules.CoverOnSide(map, x, y, d[1], d[2]) > 0 then return true end
	end
	return false
end

---------------------------------------------------------------- aim curves
-- curve = { {distance, modifier}, ... } sorted by distance, linear in between.
function Rules.CurveAt(curve, distance)
	if not curve then return 0 end
	local previous = curve[1]
	if distance <= previous[1] then return previous[2] end
	for i = 2, #curve do
		local point = curve[i]
		if distance <= point[1] then
			local t = (distance - previous[1]) / (point[1] - previous[1])
			return floor(previous[2] + (point[2] - previous[2]) * t + 0.5)
		end
		previous = point
	end
	return previous[2]
end

function Rules.FireNear(map, x, y, reach)
	for ax = x - reach, x + reach do
		for ay = y - reach, y + reach do
			local tile = Rules.Tile(map, ax, ay)
			if tile and tile.fire then return true end
		end
	end
	return false
end

-- Returns { chance, crit, cover, state, parts = { {label, value}, ... } }.
-- ax, ay may differ from the attacker's tile, to preview a shot from elsewhere.
function Rules.HitChance(map, attacker, target, ability, ax, ay, reaction)
	ax, ay = ax or attacker.x, ay or attacker.y
	local parts = {}
	local total = 0
	local function add(label, value)
		if value ~= 0 then
			parts[#parts + 1] = { label, value }
			total = total + value
		end
	end
	local distance = Rules.Range(ax, ay, target.x, target.y)
	add("Aim", attacker.aim + (ability.aim or 0))
	add("Range (" .. distance .. ")", Rules.CurveAt(ability.curve, distance))

	local from, to = Rules.Tile(map, ax, ay), Rules.Tile(map, target.x, target.y)
	local cover, state = 0, "melee"
	if not ability.melee then
		local rise = from.height - to.height
		if rise > 0 then add("High ground", min(rise, 2) * Rules.HIGH_GROUND_AIM) end
		if rise < 0 then add("Low ground", Rules.LOW_GROUND_AIM) end
		cover = Rules.CoverAgainst(map, target.x, target.y, ax, ay)
		if cover > 0 then
			state = "cover"
			add(cover == Rules.FULL and "Full cover" or "Half cover", -Rules.COVER_DEFENSE[cover])
			if target.status.hunker then add("Hunkered down", -20) end
		else
			state = Rules.HasAnyCover(map, target.x, target.y) and "flanked" or "open"
		end
	end
	if (target.dodge or 0) ~= 0 then add("Dodge", -target.dodge) end
	if target.status.evade then add("Evasion", -30) end
	if attacker.status.daze then add("Dazed", -20) end
	local perks = attacker.perks
	if reaction and not (perks and perks.watchful) then add("Reaction shot", Rules.OVERWATCH_AIM) end
	local moods = 0
	if perks then
		if perks.heights and from.height > to.height then add("Head for heights", 8) end
		if perks.cornered and attacker.hp <= attacker.maxHp / 2 then add("Back to the wall", 12) end
		if perks.singed and Rules.FireNear(map, ax, ay, 2) then add("Afraid of fire", -10) end
		if perks.giantkiller and target.elite then moods = 15 end
	end
	for _, mood in ipairs(attacker.mood or {}) do
		add(mood[1], mood[2])
		moods = moods + (mood[3] or 0)
	end

	local crit = (attacker.crit or 5) + (ability.crit or 0)
	if state == "flanked" or state == "open" then crit = crit + Rules.EXPOSED_CRIT end
	crit = crit + moods
	if target.status.hunker or reaction then crit = 0 end
	if attacker.status.stealth then crit = 100 end
	return {
		chance = ability.sure and 100 or max(5, min(95, total)), crit = max(0, min(100, crit)),
		cover = cover, state = state, parts = parts, distance = distance,
	}
end

---------------------------------------------------------------- movement
-- Cost of one step, or nil if the step is not allowed.
function Rules.StepCost(map, x, y, nx, ny)
	local here, there = Rules.Tile(map, x, y), Rules.Tile(map, nx, ny)
	if not there or there.object then return nil end
	local rise = there.height - here.height
	if abs(rise) > 1 then return nil end
	local cost = 1
	if x ~= nx and y ~= ny then
		-- No cutting corners past objects or ledges.
		local a, b = Rules.Tile(map, x, ny), Rules.Tile(map, nx, y)
		if not a or not b or a.object or b.object or rise ~= 0 or a.height ~= here.height or b.height ~= here.height then
			return nil
		end
		cost = 1.5
	end
	if rise > 0 then cost = cost + 0.5 end
	if there.ground == "water" then cost = cost + 1 elseif there.ground == "lava" then cost = cost + 2 end
	if there.fire then cost = cost + 1 end
	return cost
end

function Rules.Key(x, y) return x * 100 + y end

-- Dijkstra flood. occupied(x, y) returns "block", "pass" (may cross, not stop) or nil.
-- Result: nodes[key] = { x, y, cost, from = key, stop = bool }.
function Rules.Flood(map, sx, sy, limit, occupied)
	local nodes = { [Rules.Key(sx, sy)] = { x = sx, y = sy, cost = 0, stop = true } }
	local open = { nodes[Rules.Key(sx, sy)] }
	while #open > 0 do
		local bestIndex = 1
		for i = 2, #open do
			if open[i].cost < open[bestIndex].cost then bestIndex = i end
		end
		local node = open[bestIndex]
		open[bestIndex] = open[#open]
		open[#open] = nil
		if not node.closed then
			node.closed = true
			for dx = -1, 1 do
				for dy = -1, 1 do
					if dx ~= 0 or dy ~= 0 then
						local nx, ny = node.x + dx, node.y + dy
						local step = Rules.StepCost(map, node.x, node.y, nx, ny)
						local blocked = step and occupied(nx, ny)
						if step and blocked ~= "block" and node.cost + step <= limit then
							local key = Rules.Key(nx, ny)
							local old = nodes[key]
							if not old or node.cost + step < old.cost then
								local fresh = {
									x = nx, y = ny, cost = node.cost + step,
									from = Rules.Key(node.x, node.y), stop = blocked == nil,
								}
								nodes[key] = fresh
								open[#open + 1] = fresh
							end
						end
					end
				end
			end
		end
	end
	return nodes
end

-- Steps from the flood's origin (exclusive) to (x, y) (inclusive).
function Rules.Path(nodes, x, y)
	local node = nodes[Rules.Key(x, y)]
	if not node then return nil end
	local reversed = {}
	while node.from do
		reversed[#reversed + 1] = { x = node.x, y = node.y }
		node = nodes[node.from]
	end
	local path = {}
	for i = #reversed, 1, -1 do path[#path + 1] = reversed[i] end
	return path
end
