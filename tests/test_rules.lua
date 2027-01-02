local ZC = {}
for _, file in ipairs({ "Rules", "Data", "Enemies", "Maps", "Trees", "Champion", "Battle", "Bosses", "AI", "Campaign", "Looks" }) do
	assert(loadfile(ROOT .. "/ZeppelinCommand/Game/" .. file .. ".lua"))("ZeppelinCommand", ZC)
end
local Rules, Data, Battle = ZC.Rules, ZC.Data, ZC.Battle
local function eq(a, b, what) assert(a == b, (what or "") .. ": expected " .. tostring(b) .. ", got " .. tostring(a)) end

local function grid(w, h)
	local map = { width = w, height = h, tiles = {} }
	for x = 1, w do map.tiles[x] = {} for y = 1, h do map.tiles[x][y] = { height = 0, ground = "grass" } end end
	return map
end
local function prop(map, x, y, kind) map.tiles[x][y].object = Battle.MakeObject(nil, kind) end

-- sightlines
local m = grid(9, 9)
assert(Rules.HasLine(m, 1, 5, 9, 5), "open ground")
prop(m, 5, 5, "crate")
assert(Rules.HasLine(m, 1, 5, 9, 5), "half cover does not block sight")
prop(m, 5, 5, "ruin")
assert(not Rules.HasLine(m, 1, 5, 9, 5), "full cover blocks sight")
assert(Rules.HasLine(m, 4, 5, 9, 5), "leaning out of full cover")
m = grid(9, 9)
for y = 1, 9 do m.tiles[5][y].height = 2 end
assert(not Rules.HasLine(m, 1, 5, 9, 5), "a ridge blocks sight")
m.tiles[1][5].height = 2
assert(Rules.HasLine(m, 1, 5, 5, 5), "level with the ridge top")

-- cover and flanking
m = grid(9, 9)
prop(m, 5, 5, "crate")
eq(Rules.CoverAgainst(m, 6, 5, 1, 5), 1, "cover toward shooter")
eq(Rules.CoverAgainst(m, 6, 5, 6, 1), 0, "flanked from the side")
eq(Rules.CoverAgainst(m, 6, 5, 9, 5), 0, "shot from behind")
local shooter = { x = 1, y = 5, aim = 70, status = {} }
local target = { x = 6, y = 5, status = {} }
local ab = { range = 12 }
local odds = Rules.HitChance(m, shooter, target, ab)
eq(odds.chance, 50, "half cover"); eq(odds.state, "cover"); eq(odds.crit, 5)
shooter.x, shooter.y = 6, 1
odds = Rules.HitChance(m, shooter, target, ab)
eq(odds.chance, 70); eq(odds.state, "flanked"); eq(odds.crit, 40)
m.tiles[6][1].height = 2
eq(Rules.HitChance(m, shooter, target, ab).chance, 90, "high ground")

-- aim curves: fire blast beats steady shot up close and loses far away
local blast, shot = Data.abilities.fire_blast.curve, Data.abilities.shoot.curve
assert(Rules.CurveAt(blast, 1) > Rules.CurveAt(shot, 1) + 50)
assert(Rules.CurveAt(blast, 6) < Rules.CurveAt(shot, 6) - 25)
eq(Rules.CurveAt({ { 1, 0 }, { 3, 10 } }, 2), 5, "interpolation")
for id, a in pairs(Data.abilities) do assert(a.kind ~= "attack" or a.melee or a.curve, id .. " needs a curve") end

-- movement: a height-2 wall cannot be climbed, one level can
m = grid(3, 1)
m.tiles[2][1].height = 2
local free = function() end
assert(not Rules.Flood(m, 1, 1, 9, free)[Rules.Key(3, 1)])
m.tiles[2][1].height = 1
eq(#Rules.Path(Rules.Flood(m, 1, 1, 9, free), 3, 1), 2)

-- map: start tiles are free, nobody starts in sight, everyone can walk to everyone
for seed = 1, 90 do
	math.randomseed(seed)
	local b = Battle.New({ map = ({ "ruins", "hollow", "graves" })[seed % 3 + 1], enemies = 6 })
	local nodes = Rules.Flood(b.map, b.units[1].x, b.units[1].y, 99, free)
	for _, u in ipairs(b.units) do
		assert(Rules.Walkable(b.map, u.x, u.y), u.name .. " starts inside a prop on " .. b.mapKey)
		assert(nodes[Rules.Key(u.x, u.y)], u.name .. " is cut off")
		if u.side == "enemy" then assert(not u.visible and not u.awake, u.name .. " visible at start on " .. b.mapKey) end
	end
end
-- symmetry of sight on the real map
local b = Battle.New({ plain = true })
for i = 1, 3000 do
	local ax, ay, bx, by = math.random(14), math.random(12), math.random(14), math.random(12)
	if Rules.Walkable(b.map, ax, ay) and Rules.Walkable(b.map, bx, by) then
		eq(Rules.HasLine(b.map, ax, ay, bx, by), Rules.HasLine(b.map, bx, by, ax, ay), "sight is mutual")
	end
end

-- kegs chain, cover is destroyed, fire burns out
b = Battle.New({ plain = true })
b.map.tiles[5][5].object, b.map.tiles[6][5].object = b:MakeObject("keg"), b:MakeObject("keg")
b.map.tiles[7][5].object = b:MakeObject("crate")
b:DamageObject(5, 5, 1)
assert(not b.map.tiles[6][5].object and not b.map.tiles[7][5].object, "chain reaction")
assert(b.map.tiles[5][5].fire)
for _ = 1, 4 do b:BurnDown() end
assert(not b.map.tiles[5][5].fire)

-- overwatch fires once at a moving enemy, traps spare their owner's side
b = Battle.New({ plain = true })
for x = 1, 14 do for y = 1, 12 do b.map.tiles[x][y] = { height = 0, ground = "grass" } end end
local hunter, troll = b.units[2], b.units[5]
for i, u in ipairs(b.units) do if u ~= hunter and u ~= troll then u.x, u.y = i, 12 end end
hunter.x, hunter.y, troll.x, troll.y, troll.visible, troll.hp = 1, 1, 7, 1, true, 50
assert(b:Use(hunter, "overwatch"))
b.events = {}
b:Walk(troll, { { x = 6, y = 1 }, { x = 5, y = 1 } })
local reactions = 0
for _, e in ipairs(b.events) do if e.type == "attack" and e.reaction then reactions = reactions + 1 end end
eq(reactions, 1, "one reaction shot")
hunter.ap, hunter.hp, hunter.x = 2, 9, 2
assert(b:Use(hunter, "trap", nil, 4, 1))
b:Walk(hunter, { { x = 3, y = 1 } })
local hp = troll.hp
b:Walk(troll, { { x = 4, y = 1 } })
assert(troll.hp < hp, "trap hurt the troll"); eq(hunter.hp, 9, "trap spared its side")

-- the trap reaches five tiles and no further
b = Battle.New({ plain = true })
hunter = b.units[2]
hunter.x, hunter.y = 3, 3
for x = 1, 14 do for y = 1, 12 do b.map.tiles[x][y] = { height = 0, ground = "grass" } end end
assert(b:CanTargetTile(hunter, Data.abilities.trap, 8, 3) and not b:CanTargetTile(hunter, Data.abilities.trap, 9, 3))

-- two equal trolls facing two equal fighters pick different targets
b = Battle.New({ plain = true })
for x = 1, 14 do for y = 1, 12 do b.map.tiles[x][y] = { height = 0, ground = "grass" } end end
local first, second, axe, bow = b.units[3], b.units[4], b.units[5], b.units[8]
eq(axe.type, "axe_thrower") eq(bow.type, "headhunter")
for _, u in ipairs(b.units) do u.dead = not (u == first or u == second or u == axe or u == bow) or nil end
for _, u in ipairs({ first, second }) do u.hp, u.maxHp, u.armor = 30, 30, 0 end
first.x, first.y, second.x, second.y = 3, 5, 3, 7
axe.x, axe.y, bow.x, bow.y = 9, 6, 10, 6
axe.awake, bow.awake, b.side = true, true, "enemy"
b.events = {}
ZC.AI.Act(b, axe) ZC.AI.Act(b, bow)
local struck = {}
for _, e in ipairs(b.events) do if e.type == "attack" then struck[#struck + 1] = e.target end end
assert(#struck == 2 and struck[1] ~= struck[2], "trolls spread their attacks")

-- everyone has a model, and mercenaries hold still for a day
for _, side in ipairs({ "Alliance", "Horde" }) do
	for class in pairs({ warrior = 1, paladin = 1, hunter = 1, rogue = 1, priest = 1, shaman = 1, mage = 1, warlock = 1, druid = 1 }) do
		for _, race in ipairs({ "Human", "Orc", "Dwarf", "NightElf", "Scourge", "Tauren", "Gnome", "Troll", "Skyborne" }) do
			for sex = 1, 3 do assert(type(Data.Look(side, class, race, sex)) == "number") end
		end
		assert(type(Data.Look(side, class)) == "number")
	end
	for day = 1, 50 do
		local a, c = Data.Mercenaries(side, day), Data.Mercenaries(side, day)
		for i = 1, 6 do assert(a[i].name == c[i].name and Data.fighters[a[i].class]) end
	end
end
