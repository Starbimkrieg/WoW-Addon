-- Battlefields of the open world. Every zone has five places, each with its own lie of the land, and each visit grows
-- a new version of it from a seed: an irregular piece of country, not a square.
-- Data.Layout returns the same shape of table as an entry of Data.maps; a space in heights is a hole in the world.
local _, ZC = ...
local Data, Rules = ZC.Data, ZC.Rules

local floor, max, min, abs, sin, cos, pi = math.floor, math.max, math.min, math.abs, math.sin, math.cos, math.pi

-- { name, lay of the land }. Saved campaigns refer to places by number: keep the order.
Data.sites = {
	["Stranglethorn Vale"] = { { "Ruins of Zul'Kunda", "ruins" }, { "Lake Nazferiti", "lake" }, { "The Savage Coast", "shore" }, { "Kurzen's Compound", "camp" }, { "Crystalvein Gorge", "gorge" } },
	["The Hinterlands"] = { { "Jintha'Alor", "terraces" }, { "Skulk Rock", "boulders" }, { "Agol'watha Falls", "river" }, { "Quel'Danil Woods", "grove" }, { "Shadra'Alor", "ruins" } },
	["Tanaris"] = { { "Sandsorrow Watch", "camp" }, { "The Noxious Lair", "crater" }, { "Southbreak Shore", "shore" }, { "Dunemaul Compound", "village" }, { "Broken Pillar", "ruins" } },
	["Felwood"] = { { "Deadwood Village", "village" }, { "Jaedenar", "ruins" }, { "Bloodvenom River", "river" }, { "Irontree Woods", "grove" }, { "Shatter Scar Vale", "crater" } },
	["Ashenvale"] = { { "Mystral Lake", "lake" }, { "Greenpaw Village", "village" }, { "Raynewood Forest", "grove" }, { "Falfarren River", "river" }, { "Fire Scar Shrine", "ruins" } },
	["Winterspring"] = { { "Winterfall Village", "village" }, { "Lake Kel'Theril", "lake" }, { "Owl Wing Thicket", "grove" }, { "Frostwhisper Gorge", "gorge" }, { "Ice Thistle Hills", "hill" } },
	["Western Plaguelands"] = { { "Felstone Field", "road" }, { "Sorrow Hill", "graveyard" }, { "The Weeping Cave", "gorge" }, { "Dalson's Tears", "village" }, { "Darrowmere Lake", "shore" } },
	["Eastern Plaguelands"] = { { "Corin's Crossing", "village" }, { "Plaguewood", "grove" }, { "Terrordale", "terraces" }, { "The Undercroft", "graveyard" }, { "Thondroril River", "river" } },
	["Duskwood"] = { { "Raven Hill Cemetery", "graveyard" }, { "Addle's Stead", "village" }, { "The Rotting Orchard", "grove" }, { "Vul'Gol Mound", "hill" }, { "Manor Mistmantle", "ruins" } },
	["Azshara"] = { { "Ruins of Eldarath", "ruins" }, { "Haldarr Encampment", "camp" }, { "The Ruined Reaches", "shore" }, { "Forlorn Ridge", "ridge" }, { "Lake Mennar", "lake" } },
	["Desolace"] = { { "Mannoroc Coven", "ruins" }, { "Valley of Spears", "gorge" }, { "Kodo Graveyard", "boulders" }, { "Ranazjar Isle", "shore" }, { "Sargeron", "terraces" } },
	["Feralas"] = { { "Gordunni Outpost", "camp" }, { "High Wilderness", "ridge" }, { "Ruins of Isildien", "ruins" }, { "The Twin Colossals", "gorge" }, { "Verdantis River", "river" } },
	["Badlands"] = { { "Camp Kosh", "camp" }, { "Lethlor Ravine", "gorge" }, { "Agmond's End", "road" }, { "Mirage Flats", "boulders" }, { "The Dustbowl", "crater" } },
	["Silithus"] = { { "Hive'Ashi", "crater" }, { "Southwind Village", "village" }, { "The Crystal Vale", "boulders" }, { "Ravaged Twilight Camp", "camp" }, { "Valor's Rest", "graveyard" } },
	["Un'Goro Crater"] = { { "The Slithering Scar", "gorge" }, { "Golakka Hot Springs", "lake" }, { "Fire Plume Ridge", "hill" }, { "The Marshlands", "river" }, { "Terror Run", "ridge" } },
	["Searing Gorge"] = { { "The Cauldron", "crater" }, { "Dustfire Valley", "gorge" }, { "Firewatch Ridge", "ridge" }, { "Blackchar Camp", "camp" }, { "The Sea of Cinders", "river" } },
	["Loch Modan"] = { { "Stonewrought Dam", "terraces" }, { "Silver Stream Valley", "river" }, { "The Loch", "shore" }, { "Mo'grosh Stronghold", "ruins" }, { "Ironband's Excavation", "crater" } },
	["Burning Steppes"] = { { "Dreadmaul Rock", "hill" }, { "Ruins of Thaurissan", "ruins" }, { "Altar of Storms", "terraces" }, { "Slither Rock", "boulders" }, { "Blackrock Pass", "gorge" } },
	["Dustwallow Marsh"] = { { "Stonemaul Ruins", "village" }, { "Wyrmbog", "boulders" }, { "The Quagmire", "river" }, { "Dreadmurk Shore", "shore" }, { "The Den of Flame", "crater" } },
}

-- C crate, K keg, R rubble, S carved ruin, W stone wall, T tree, O boulder, L log, B bush, G grave, F fence, P pillar,
-- N tent, X crystal, U cactus, H bones, A barrel; w water or lava, comma dirt, _ paving.
Data.letters = { C = "crate", K = "keg", R = "rubble", S = "ruin", W = "brick", T = "tree", O = "rock", L = "log", B = "bush", G = "grave",
	F = "fence", P = "pillar", N = "tent", X = "crystal", U = "cactus", H = "bones", A = "barrel" }

-- What lies about in each kind of country, and what each lay of the land adds to it. More letters, more often.
local WILD = {
	jungle = "TTTTBBBOLLR", forest = "TTTTBBLLOOR", fel = "TTTOBBLLXH", snow = "TTTOOLLXRB", blight = "TTTOLLHHBR", desert = "TUUUOOHHRR",
	ash = "TOOOHHRRPR", hive = "XXOOHHHURR", marsh = "TTTBBBLLOR",
}
local EXTRA = { ruins = "PPRRSR", village = "FFAACC", camp = "CCCAALF", road = "FFCCAL", graveyard = "GGGFRP", grove = "TTTTTBL", boulders = "OOOOOR",
	terraces = "RRPPO", gorge = "OOR", crater = "OORR", ridge = "OOR", hill = "OOR", river = "LBO", lake = "BLO", shore = "LOC" }

local GRID = 19

---------------------------------------------------------------- tools
-- A small random generator of its own, so that a seed always grows the same place.
local function dice(seed)
	local state = seed % 2147483646 + 1
	return function(low, high)
		state = state * 16807 % 2147483647
		local t = state / 2147483647
		if not low then return t end
		if not high then low, high = 1, low end
		return low + floor(t * (high - low + 1))
	end
end

-- Smooth, rolling noise between -1 and 1.
local function rolling(roll, scale)
	local waves = {}
	for i = 1, 4 do
		local a = roll() * 2 * pi
		local f = (0.35 + roll() * 0.55) / scale
		waves[i] = { cos(a) * f, sin(a) * f, roll() * 2 * pi }
	end
	return function(x, y)
		local sum = 0
		for _, w in ipairs(waves) do sum = sum + sin(x * w[1] + y * w[2] + w[3]) end
		return sum / 2.6
	end
end

local function near(list, x, y)
	local best = 99
	for _, spot in ipairs(list) do best = min(best, Rules.Distance(x, y, spot[1], spot[2])) end
	return best
end

---------------------------------------------------------------- lays of the land
-- Each shapes the ground of g. u runs from the landing place to the enemy, v across, both 0 in the middle.
-- g.Height, g.Put (a letter) and g.Each do the work; g.n is noise, g.roll the dice.
local LAND = {}

function LAND.ridge(g)
	local bend, side = g.roll() * 6, g.roll(2) == 1 and 1 or -1
	local one, two = side * (1.5 + g.roll() * 2), -side * (3.5 + g.roll() * 2)
	g.Each(function(x, y, u, v)
		local d = abs(u - 1.6 * sin(v * 0.45 + bend))
		local pass = min(abs(v - one), abs(v - two))
		if pass > 1.2 and d < 1.9 then g.Height(x, y, d < 0.8 and pass > 2.2 and 2 or 1) end
	end)
end

function LAND.river(g)
	local bend, one = g.roll() * 6, 1 + g.roll() * 3.5
	local two = -1.5 - g.roll() * 3.5
	g.Each(function(x, y, u, v)
		local d = abs(u - 1.7 * sin(v * 0.42 + bend))
		if d < 1.05 then g.Put(x, y, min(abs(v - one), abs(v - two)) < 0.8 and "," or "w")
		elseif u > 3.5 and g.n(x, y) > 0.25 then g.Height(x, y, 1) end
	end)
end

function LAND.lake(g)
	local cu, cv = g.roll() * 2 - 1, g.roll() * 3 - 1.5
	local a, b = 2.2 + g.roll(), 2.6 + g.roll() * 1.4
	g.Each(function(x, y, u, v)
		local d = ((u - cu) / a) ^ 2 + ((v - cv) / b) ^ 2 + g.n(x, y) * 0.35
		if d < 1 then g.Put(x, y, "w") elseif g.n(x + 40, y) > 0.5 then g.Height(x, y, 1) end
	end)
end

function LAND.shore(g)
	local side, bend = g.roll(2) == 1 and 1 or -1, g.roll() * 6
	g.Each(function(x, y, u, v)
		local d = v * side - 3 - sin(u * 0.6 + bend) * 0.9
		if d > 0 then g.Put(x, y, "w") elseif d < -5.5 then g.Height(x, y, d < -7.5 and 2 or 1) elseif d > -1 and g.roll(3) == 1 then g.Put(x, y, ",") end
	end)
end

function LAND.hill(g)
	local cu, cv = 0.5 + g.roll() * 2, g.roll() * 3 - 1.5
	local du, dv = -1 - g.roll() * 2, cv > 0 and -4.5 or 4.5
	g.Each(function(x, y, u, v)
		local d = Rules.Distance(u, v, cu, cv) + g.n(x, y) * 0.7
		local e = Rules.Distance(u, v, du, dv) + g.n(x, y) * 0.5
		if d < 1.8 then g.Height(x, y, 2) elseif d < 3.3 or e < 1.7 then g.Height(x, y, 1) end
	end)
end

function LAND.gorge(g)
	local bend, wide = g.roll() * 6, 2.1 + g.roll() * 0.7
	g.Each(function(x, y, u, v)
		local d = abs(v - 1.5 * sin(u * 0.4 + bend))
		if d > wide + 1.6 then g.Height(x, y, 2) elseif d > wide then g.Height(x, y, 1) elseif d < 0.7 then g.Put(x, y, ",") end
	end)
end

function LAND.terraces(g)
	local first, second = -1.2 + g.roll(), 3 + g.roll()
	g.Each(function(x, y, u, v)
		local at = u + g.n(x, y) * 0.9 + sin(v * 0.5) * 0.5
		if at > second then g.Height(x, y, 2) elseif at > first then g.Height(x, y, 1) end
		if abs(v) < 0.8 then g.Put(x, y, "_") end
	end)
end

function LAND.crater(g)
	local cu, cv = g.roll() * 1.5, g.roll() * 2 - 1
	g.Each(function(x, y, u, v)
		local d = Rules.Distance(u, v, cu, cv) + g.n(x, y) * 0.8
		if d < 1.1 then g.Put(x, y, "w") elseif d > 5.6 then g.Height(x, y, 2) elseif d > 3.9 then g.Height(x, y, 1) end
	end)
end

function LAND.boulders(g)
	g.Each(function(x, y)
		local n = g.n(x, y)
		if n > 0.85 then g.Height(x, y, 2) elseif n > 0.45 then g.Height(x, y, 1) end
	end)
end

function LAND.grove(g)
	local bend = g.roll() * 6
	g.Each(function(x, y, u, v)
		if g.n(x, y) > 0.6 then g.Height(x, y, 1) end
		if abs(v - 2 * sin(u * 0.45 + bend)) < 0.6 then g.Put(x, y, ",") end
	end)
end

-- Walls of a room, with a door on some side and gaps where it has crumbled. gone: percent missing.
local function room(g, x, y, w, h, letter, gone, floorLetter)
	for ax = x, x + w - 1 do
		for ay = y, y + h - 1 do
			local rim = ax == x or ay == y or ax == x + w - 1 or ay == y + h - 1
			if rim and g.roll(100) > gone then g.Put(ax, ay, g.roll(5) == 1 and "R" or letter)
			else g.Put(ax, ay, floorLetter) end
		end
	end
end

function LAND.ruins(g)
	g.Each(function(x, y, u) if u > 1 and g.n(x, y) > 0.35 then g.Height(x, y, 1) end end)
	local taken = {}
	for _ = 1, 14 do
		local x, y = g.roll(4, GRID - 6), g.roll(4, GRID - 6)
		if #taken < 4 and near(taken, x, y) > 5 and g.In(x, y) and g.In(x + 3, y + 3) then
			taken[#taken + 1] = { x, y }
			room(g, x, y, g.roll(3, 5), g.roll(3, 4), g.troll and "S" or "W", 48, "_")
		end
	end
end

function LAND.village(g)
	local bend, taken = g.roll() * 6, {}
	g.Each(function(x, y, u, v) if abs(v - 1.5 * sin(u * 0.5 + bend)) < 0.9 then g.Put(x, y, ",") end end)
	for _ = 1, 24 do
		local x, y = g.roll(3, GRID - 4), g.roll(3, GRID - 4)
		if #taken < 5 and near(taken, x, y) > 4 and g.In(x, y) and g.In(x + 1, y + 1) then
			taken[#taken + 1] = { x, y }
			if g.wild then g.Put(x, y, "N") if g.roll(2) == 1 then g.Put(x + 2, y + 1, "N") end
			else room(g, x, y, g.roll(2, 3), 3, "W", 20, "_") end
			for i = 0, g.roll(1, 3) do g.Put(x + i - 1, y - 2, "F") end
		end
	end
	g.Each(function(x, y, u) if u > 3 and g.n(x, y) > 0.5 then g.Height(x, y, 1) end end)
end

function LAND.camp(g)
	local around = g.roll() * pi
	local count = g.roll(4, 5)
	for i = 1, count do
		local a = around + i * 2 * pi / count
		local x, y = g.At(1 + cos(a) * 3.4, sin(a) * 3.6)
		g.Put(x, y, "N")
		if g.roll(2) == 1 then g.Put(x + 1, y, ("CAK"):sub(g.roll(3), -1):sub(1, 1)) end
	end
	g.Each(function(x, y, u, v)
		if Rules.Distance(u, v, 1, 0) < 2 then g.Put(x, y, ",") elseif abs(v) > 4.5 and g.n(x, y) > 0 then g.Height(x, y, 1) end
	end)
	for v = -5, 5 do -- a palisade toward the landing place, with gaps
		if g.roll(100) <= 62 then
			local x, y = g.At(-3.4 + sin(v) * 0.4, v)
			g.Put(x, y, "F")
		end
	end
end

function LAND.road(g)
	local bend = g.roll() * 6
	g.Each(function(x, y, u, v)
		local d = v - 1.8 * sin(u * 0.35 + bend)
		if abs(d) < 1 then g.Put(x, y, ",")
		elseif abs(d) < 2 and g.roll(100) <= 42 then g.Put(x, y, "F")
		elseif d > 4 and g.n(x, y) > -0.2 then g.Height(x, y, 1) end
	end)
	for i = -1, 1 do -- abandoned wagons
		local x, y = g.At(i * 3.2, 1.8 * sin(i * 3.2 * 0.35 + bend))
		g.Put(x, y, "C") g.Put(x + 1, y, i == 0 and "K" or "A")
	end
end

function LAND.graveyard(g)
	local cu, cv = 0.5, g.roll() * 2 - 1
	local shiftX, shiftY = g.roll(0, 2), g.roll(0, 1)
	g.Each(function(x, y, u, v)
		local d = max(abs(u - cu) / 4.4, abs(v - cv) / 4.8)
		if g.n(x, y) > 0.55 then g.Height(x, y, 1) end
		if d < 0.92 and (x + shiftX) % 3 == 0 and (y + shiftY) % 2 == 0 and g.roll(100) <= 66 then g.Put(x, y, "G")
		elseif abs(d - 1) < 0.09 and g.roll(100) <= 45 then g.Put(x, y, "F") end
	end)
	local x, y = g.At(cu + 2, cv)
	room(g, x, y, 3, 3, "W", 30, "_") -- the crypt
end

---------------------------------------------------------------- growing a place
local function grow(land, biome, foes, seed)
	local roll = dice(seed)
	local ground, height, letter = {}, {}, {}
	for x = 1, GRID do ground[x], height[x], letter[x] = {}, {}, {} end
	local function In(x, y) return ground[x] and ground[x][y] or false end

	-- The outline: an oval at a slant, its edge pushed in and out.
	local mid = (GRID + 1) / 2
	local long, short = 8.9 + roll() * 0.9, 6.3 + roll() * 0.9
	local slant = pi / 4 + (roll() - 0.5) * 1.5
	local bumps = {}
	for k = 2, 6 do bumps[k] = { (roll() * 0.5 + 0.5) * (k < 4 and 0.13 or 0.08), roll() * 2 * pi } end
	for x = 1, GRID do
		for y = 1, GRID do
			local dx, dy = x - mid, y - mid
			local p, q = (dx * cos(slant) + dy * sin(slant)) / long, (dy * cos(slant) - dx * sin(slant)) / short
			local angle, edge = math.atan2(q, p), 1
			for k, bump in pairs(bumps) do edge = edge + bump[1] * sin(k * angle + bump[2]) end
			ground[x][y] = (p * p + q * q) ^ 0.5 < edge and x > 1 and y > 1 and x < GRID and y < GRID or nil
		end
	end
	for _ = 1, 3 do -- no spikes, no slits
		for x = 1, GRID do
			for y = 1, GRID do
				local sides = 0
				for _, d in ipairs(Rules.DIRS) do if In(x + d[1], y + d[2]) then sides = sides + 1 end end
				if In(x, y) and sides < 2 then ground[x][y] = nil elseif not In(x, y) and sides > 2 then ground[x][y] = true end
			end
		end
	end

	local function uv(x, y) return (x + y - 2 * mid) / 1.41421, (x - y) / 1.41421 end
	local g = { roll = roll, n = rolling(roll, 1.6), In = In, troll = foes == "trolls", wild = foes ~= "undead" and foes ~= "dwarves" and biome ~= "hive" }
	function g.Height(x, y, h) if In(x, y) then height[x][y] = h end end
	function g.Put(x, y, what) if In(x, y) then letter[x][y] = what end end
	function g.At(u, v) return floor(mid + (u + v) / 1.41421 + 0.5), floor(mid + (u - v) / 1.41421 + 0.5) end
	function g.Each(fn) for x = 1, GRID do for y = 1, GRID do if In(x, y) then fn(x, y, uv(x, y)) end end end end
	LAND[land](g)

	-- The landing place: the near end, level and clear.
	local list, size = {}, 0
	g.Each(function(x, y)
		size = size + 1
		local room = 0
		for ax = x - 1, x + 1 do for ay = y - 1, y + 1 do if In(ax, ay) then room = room + 1 end end end
		if room >= 8 then list[#list + 1] = { x, y, x + y + roll() * 1.5 } end
	end)
	if size < 125 or #list < 20 then return end
	table.sort(list, function(a, b) if a[3] ~= b[3] then return a[3] < b[3] end return a[1] < b[1] end)
	local start = list[1]
	local squad = {}
	for _, d in ipairs({ { 0, 0 }, { 0, -1 }, { -1, 0 }, { -1, -1 }, { 1, 0 }, { 0, 1 }, { 1, 1 } }) do
		local x, y = start[1] + d[1], start[2] + d[2]
		if #squad < 5 and In(x, y) then squad[#squad + 1] = { x, y } end
	end
	if #squad < 5 then return end
	g.Each(function(x, y)
		local d = near(squad, x, y)
		if d < 1.5 then
			height[x][y] = 0
			if d < 1 or letter[x][y] == "w" then letter[x][y] = nil end
		end
	end)

	-- Two groups of enemies, apart from each other and out of sight.
	local pods = {}
	for pod = 1, 2 do
		local spots = {}
		for _, spot in ipairs(list) do
			local d = near(squad, spot[1], spot[2])
			if d >= (pod == 1 and 7.5 or 9) and d <= 15 and letter[spot[1]][spot[2]] ~= "w" and (pod == 1 or near(pods[1], spot[1], spot[2]) > 3.5) then spots[#spots + 1] = spot end
		end
		if #spots == 0 then return end
		local lead = spots[roll(#spots)]
		pods[pod] = { { lead[1], lead[2] } }
		for _ = 1, 20 do
			local x, y = lead[1] + roll(-2, 2), lead[2] + roll(-2, 2)
			if #pods[pod] < 3 and In(x, y) and letter[x][y] ~= "w" and near(pods[pod], x, y) >= 1.4 and near(squad, x, y) >= 7 then pods[pod][#pods[pod] + 1] = { x, y } end
		end
		if #pods[pod] < 3 then return end
	end
	local taken = {}
	for _, group in ipairs({ squad, pods[1], pods[2] }) do
		for _, spot in ipairs(group) do
			taken[#taken + 1] = spot
			if Data.letters[letter[spot[1]][spot[2]]] then letter[spot[1]][spot[2]] = nil end
		end
	end

	-- Cover all over, at uneven distances, and never two open steps too many.
	local palette = WILD[biome] .. EXTRA[land] .. EXTRA[land]
	local objects, order = {}, {}
	g.Each(function(x, y)
		if Data.letters[letter[x][y]] then objects[#objects + 1] = { x, y } end
		order[#order + 1] = { x, y }
	end)
	for i = #order, 2, -1 do local j = roll(i) order[i], order[j] = order[j], order[i] end
	local kegs = roll(1, 3)
	for _, spot in ipairs(order) do
		local x, y = spot[1], spot[2]
		if not letter[x][y] or letter[x][y] == "," and roll(3) == 1 then
			if near(objects, x, y) > 1.45 + roll() * 0.95 and near(taken, x, y) >= 1 then
				local pick = roll(#palette)
				letter[x][y] = kegs > 0 and roll(9) == 1 and "K" or palette:sub(pick, pick)
				if letter[x][y] == "K" then kegs = kegs - 1 end
				objects[#objects + 1] = { x, y }
				if roll(100) <= 34 then -- a second one beside it
					local d = Rules.DIRS[roll(4)]
					local ax, ay = x + d[1], y + d[2]
					if In(ax, ay) and not letter[ax][ay] and near(taken, ax, ay) >= 1 then
						letter[ax][ay] = letter[x][y] ~= "K" and roll(2) == 1 and letter[x][y] or palette:sub(roll(#palette))
						letter[ax][ay] = letter[ax][ay]:sub(1, 1)
						objects[#objects + 1] = { ax, ay }
					end
				end
			end
		end
	end

	-- Everywhere must be within reach: ramps where the ground is too steep, gaps where props wall something off.
	local map = { width = GRID, height = GRID, tiles = {} }
	for x = 1, GRID do
		map.tiles[x] = {}
		for y = 1, GRID do
			if In(x, y) then
				local kind = Data.letters[letter[x][y]]
				map.tiles[x][y] = { height = height[x][y] or 0, ground = letter[x][y] == "w" and "water" or "grass", object = kind and { cover = Data.objects[kind].cover } or nil }
			end
		end
	end
	local nodes, lost
	for _ = 1, 40 do
		nodes, lost = Rules.Flood(map, squad[1][1], squad[1][2], 99, function() end), nil
		for _, spot in ipairs(order) do
			local x, y = spot[1], spot[2]
			local tile = map.tiles[x][y]
			if not tile.object and not nodes[Rules.Key(x, y)] and not lost then
				for _, d in ipairs(Rules.DIRS) do
					local bx, by = x + d[1], y + d[2]
					local beside = Rules.Tile(map, bx, by)
					if beside and not lost then
						if nodes[Rules.Key(bx, by)] then
							tile.height = beside.height + (tile.height > beside.height and 1 or -1)
							lost = true
						elseif beside.object then
							local cx, cy = bx + d[1], by + d[2]
							if nodes[Rules.Key(cx, cy)] then
								beside.object, letter[bx][by] = nil, nil
								beside.height = Rules.Tile(map, cx, cy).height
								lost = true
							end
						end
					end
				end
			end
		end
		if not lost then break end
	end
	local stuck = 0
	for _, spot in ipairs(order) do if not map.tiles[spot[1]][spot[2]].object and not nodes[Rules.Key(spot[1], spot[2])] then stuck = stuck + 1 end end
	if lost or stuck > 4 then return end
	for _, spot in ipairs(taken) do if not nodes[Rules.Key(spot[1], spot[2])] then return end end
	for _, pod in ipairs(pods) do
		for _, spot in ipairs(pod) do
			if nodes[Rules.Key(spot[1], spot[2])].cost > 24 then return end
			for _, mate in ipairs(squad) do
				if Rules.Distance(spot[1], spot[2], mate[1], mate[2]) <= Rules.SIGHT and Rules.HasLine(map, spot[1], spot[2], mate[1], mate[2]) then return end
			end
		end
	end

	-- Crop, and write it down.
	local x0, x1, y0, y1 = GRID, 1, GRID, 1
	g.Each(function(x, y) x0, x1, y0, y1 = min(x0, x), max(x1, x), min(y0, y), max(y1, y) end)
	if size > 0.8 * (x1 - x0 + 1) * (y1 - y0 + 1) then return end -- too square
	local heights, props = {}, {}
	for y = y1, y0, -1 do
		local a, b = {}, {}
		for x = x0, x1 do
			local tile = map.tiles[x][y]
			a[#a + 1] = tile and tostring(tile.height) or " "
			b[#b + 1] = tile and letter[x][y] or "."
		end
		heights[#heights + 1], props[#props + 1] = table.concat(a), table.concat(b)
	end
	for _, group in ipairs({ squad, pods[1], pods[2] }) do
		for _, spot in ipairs(group) do spot[1], spot[2] = spot[1] - x0 + 1, spot[2] - y0 + 1 end
	end
	return { heights = heights, props = props, squad = squad, pods = pods, wild = true }
end

-- site: one to five.
function Data.Layout(zone, site, seed)
	local place = Data.sites[zone.zone][site]
	for attempt = 0, 199 do
		local layout = grow(place[2], zone.biome, zone.foes, seed + attempt * 7919)
		if layout then
			layout.name, layout.tries = place[1], attempt + 1
			return layout
		end
	end
	error("no battlefield grows at " .. place[1])
end

---------------------------------------------------------------- the lairs
-- Built by hand, with their corners worn away. Ground near anything that matters stays.
local function fray(source, seed, power, room)
	local roll = dice(seed)
	local w, h = #source.heights[1], #source.heights
	local keep, rough = {}, rolling(roll, 1)
	for _, list in ipairs({ source.squad, source.pods[1], source.pods[2], { source.boss } }) do for _, spot in ipairs(list) do keep[#keep + 1] = spot end end
	for y = 1, h do
		local row = {}
		for x = 1, w do
			local dx, dy = abs(x - (w + 1) / 2) / (w / 2), abs(y - (h + 1) / 2) / (h / 2)
			local out = (dx ^ power + dy ^ power) ^ (1 / power) + rough(x, y) * room
			local at = h - y + 1
			row[x] = out > 1.03 and near(keep, x, y) > 1.5 and " " or source.heights[at]:sub(x, x)
		end
		source.heights[h - y + 1] = table.concat(row)
	end
end
fray(Data.maps.lair, 5, 3, 0.1)
fray(Data.maps.temple, 8, 3, 0.08)
fray(Data.maps.arena, 1, 3.2, 0)
fray(Data.maps.throne, 2, 4, 0.03)
