-- Mission types, the newer enemies' tricks, and the final boss.
local ZC = {}
for _, file in ipairs({ "Rules", "Data", "Enemies", "Maps", "Trees", "Champion", "Battle", "Bosses", "AI", "Campaign", "Hall", "Stories", "Looks" }) do
	assert(loadfile(ROOT .. "/ZeppelinCommand/Game/" .. file .. ".lua"))("ZeppelinCommand", ZC)
end
local Rules, Data, Battle, Campaign = ZC.Rules, ZC.Data, ZC.Battle, ZC.Campaign
local _, play, run = assert(loadfile(ROOT .. "/tests/bot.lua"))(ZC)
local function eq(a, b, what) assert(a == b, (what or "") .. ": expected " .. tostring(b) .. ", got " .. tostring(a)) end
local function disk(v)
	if type(v) ~= "table" then assert(type(v) ~= "function") return v end
	assert(not getmetatable(v))
	local c = {} for k, x in pairs(v) do c[k] = disk(x) end return c
end
local classes = { "warrior", "priest", "mage", "hunter", "paladin", "rogue", "shaman", "warlock", "druid" }
-- a squad as it would be late in a campaign: level 6, a tree each and decent gear
local function squad(seed, xp, size, boss)
	local g = Campaign.New({ boss = boss or "hakkar", player = { name = "Me", class = classes[seed % 9 + 1] } })
	g.data.gold = 99999
	local ids = { g.data.roster[1].id }
	for i = 2, size or 5 do ids[i] = g:Hire({ name = "F" .. i, class = classes[(seed + i * 2) % 9 + 1] }).id end
	for _, f in ipairs(g.data.roster) do
		f.xp = xp
		while g:Points(f) > 0 do
			local open = {}
			for _, tree in ipairs(Data.talents[f.class]) do for _, t in ipairs(tree) do if g:CanLearn(f, t.id) then open[#open + 1] = t end end end
			table.sort(open, function(a, b) if a.row ~= b.row then return a.row > b.row end return a.id < b.id end)
			g:Learn(f, open[1].id)
		end
		if xp > 30 then
			for key, item in pairs(Data.items) do if item.tier == 2 and ZC.Champion.CanWear(f.class, { key = key }) then g:Equip(f, g:Find(key)) end end
		end
	end
	if xp > 30 then for _, b in ipairs(Data.hall) do while g:Build(b.id) do end end end
	return g, ids
end

-- every kind of mission against everyone, saved and restored along the way
local score = {}
local foes = { "trolls", "furbolgs", "undead", "satyrs", "ogres", "silithid", "dwarves", "dragonkin" }
local turn = 0
for seed = 1, 32 * 3 do
	for _, kind in ipairs({ "rescue", "ritual", "hold" }) do
		turn = turn + 1
		math.randomseed(turn)
		local g, ids = squad(seed, 12, 4)
		local zone repeat zone = math.random(#Data.zones) until Data.zones[zone].foes == foes[seed % 8 + 1] and not Data.zones[zone].lair
		g.data.threats = { { id = 999, zone = zone, kind = kind, danger = 2, map = ({ "ruins", "hollow", "graves", "canyon", "outpost" })[turn % 5 + 1], travel = 1, days = 5, gold = 50,
			captive = kind == "rescue" and g:Captive(2) or nil } }
		local b = g:Launch(999, ids)
		for _ = 1, turn % 4 do
			if not b.over then for _, u in ipairs(b:Living("player")) do play(u, b) end b:EndSide() while b.side == "enemy" and not b.over do b:StepEnemy() end end
		end
		b = Battle.Restore(disk(b:Save()))
		assert(#b:Objective() > 5)
		run(b)
		assert(b.over, kind .. " never ended")
		local before = #g.data.roster
		local report = g:Finish(b)
		score[kind] = score[kind] or { 0, 0, 0 }
		score[kind][1], score[kind][2], score[kind][3] = score[kind][1] + (b.over == "victory" and 1 or 0), score[kind][2] + 1, score[kind][3] + (report.joined and 1 or 0)
		if report.joined then assert(g.data.roster[#g.data.roster].name == report.joined) end
	end
end
for kind, s in pairs(score) do print(("      %-9s %d/%d wins%s"):format(kind, s[1], s[2], kind == "rescue" and ", " .. s[3] .. " captives joined" or "")) end

-- rescue: bound, left alone, freed by standing beside, or killed in round 8
local function rescue()
	math.randomseed(4)
	return Battle.New({ plain = true, enemies = 2, mission = "rescue", captive = { class = "rogue", name = "Ann", level = 2, maxHp = 10, aim = 70 } })
end
local b = rescue()
local ann = b:Captive()
assert(ann and ann.ap == 0 and ann.maxHp == 10 and not b.over)
for _, e in ipairs(b:Living("enemy")) do assert(not e.visible, "a captive is no lookout") end
b.units[1].x, b.units[1].y = b:FreeSpot(ann.x, ann.y) b:UpdateSight()
assert(not b:Captive() and ann.ap == 1)
for _, u in ipairs(b.units) do if u.side == "player" and u ~= ann then u.dead = true end end
assert(b:CheckEnd() and b.over == "defeat", "a captive can't win alone")
b = rescue() ann = b:Captive()
for _ = 2, 8 do assert(not ann.dead) b.side = "enemy" b:EndSide() end
assert(ann.dead and not b.over)

-- hold: no victory until every wave has come
math.randomseed(2)
b = Battle.New({ plain = true, enemies = 5, mission = "hold" })
local waves, met = 0, #b:Living("enemy")
for _ = 1, 3 do
	for _, e in ipairs(b:Living("enemy")) do e.dead = true end
	local done = b:CheckEnd()
	if waves < 2 then
		assert(not done, "waves are still to come")
		b.side = "player" b:EndSide()
		assert(#b:Living("enemy") > 0 and b:Living("enemy")[1].awake)
		met = met + #b:Living("enemy")
		waves = waves + 1
		b.side = "player"
	else assert(done and b.over == "victory") end
end
eq(met, 7, "two more than usual")

-- waves come over the edge, away from the squad and never twice from the same place
for seed = 1, 60 do
	math.randomseed(seed)
	b = Battle.New({ enemies = 7, mission = "hold", elites = 4, level = 4, map = ({ "ruins", "hollow", "graves", "canyon", "outpost" })[seed % 5 + 1] })
	local last, elites = nil, 0
	-- the squad camps where the enemy began
	for i = 1, 4 do local u = b.units[i] u.x, u.y = 0, 0 u.x, u.y = b:FreeSpot(b.source.pods[2][1][1], b.source.pods[2][1][2]) end
	for wave = 1, 2 do
		for _, e in ipairs(b:Living("enemy")) do e.dead = true end
		b.side = "player" b:EndSide()
		local near = 99
		for _, e in ipairs(b:Living("enemy")) do
			if e.elite then elites = elites + 1 assert(Data.Elite[e.elite]) end
			for _, u in ipairs(b:Living("player")) do near = math.min(near, Rules.Distance(e.x, e.y, u.x, u.y)) end
		end
		assert(near >= 4, ("seed %d, wave %d lands %.1f tiles away"):format(seed, wave, near))
		for _, gate in ipairs(b.entered) do if last then for _, was in ipairs(last) do assert(Rules.Distance(gate[1], gate[2], was[1], was[2]) >= 3) end end end
		last = b.entered
		b = Battle.Restore(disk(b:Save()))
	end
	assert(elites >= 1)
end

-- placing the squad: the zone is roomy and clear of enemies, fighters trade places, and it survives a save
for seed = 1, 40 do
	math.randomseed(seed)
	b = Battle.New({ deploy = true, enemies = 6, map = ({ "ruins", "hollow", "graves", "canyon", "outpost", "temple" })[seed % 6 + 1], mission = seed % 2 == 0 and "rescue" or nil, captive = { class = "rogue", name = "Ann", level = 2 } })
	b = Battle.Restore(disk(b:Save())) assert(b.deploying)
	local size = 0
	local one, two = b.units[1], b.units[2]
	for _, tile in pairs(b:Zone()) do
		size = size + 1
		for _, e in ipairs(b:Living("enemy")) do assert(not e.awake and Rules.Distance(tile.x, tile.y, e.x, e.y) >= 4) end
		assert(one.x == tile.x and one.y == tile.y or b:Place(one, tile.x, tile.y))
	end
	assert(size >= 12, "room to choose: " .. size)
	local x, y = two.x, two.y
	b:Place(two, one.x, one.y) b:Place(one, x, y) assert(one.x ~= two.x or one.y ~= two.y)
	local used = {} for _, u in ipairs(b.units) do local k = Rules.Key(u.x, u.y) assert(not used[k]) used[k] = true end
	b:Begin() assert(not b.deploying and not b:Place(one, two.x, two.y))
end

-- a stronger guild meets more, tougher and elite enemies; a new one is left as it was
do
	local weak, strong = squad(1, 0, 4), squad(1, 80, 5)
	weak.data.hall = {} for _, f in ipairs(weak.data.roster) do f.gear = {} end
	eq(weak:Might(), 0) assert(strong:Might() > 11)
	local n, l, e = Campaign.Force(1, "trolls", weak:Might()) eq(n, 4) eq(l, 1) eq(e, 0)
	n, l, e = Campaign.Force(5, "trolls", strong:Might()) assert(n >= 8 and l >= 8 and e >= 3)
	math.randomseed(1)
	b = Battle.New({ enemies = 6, elites = 6, level = 6 })
	for _, foe in ipairs(b:Living("enemy")) do assert(foe.elite and foe.name:find(Data.Elite[foe.elite].name)) end
end

-- ritual: the stone calls for help until it is gone
b = Battle.New({ plain = true, enemies = 3, mission = "ritual" })
local stone = b:Find(function(u) return u.type == "ritual_stone" end)
b.round = 3 b:EndSide() eq(#b:Living("enemy"), 5)
b:Puppet(stone)
b.side, b.round = "player", 6 b:EndSide() eq(#b:Living("enemy"), 6)
stone.dead = true b.side, b.round = "player", 9 b:EndSide() eq(#b:Living("enemy"), 5)

-- lava burns all but dragonkin, and never holds a flame
math.randomseed(3)
b = Battle.New({ plain = true, map = "canyon", biome = "ash", foes = "dragonkin", enemies = 2 })
eq(b.map.tiles[1][5].ground, "lava")
local hero, drake = b.units[1], b:Living("enemy")[1]
local hp, other = hero.hp, drake.hp
hero.x, hero.y = 1, 5 b:Scorch(hero) eq(hero.hp, hp - 2)
drake.x, drake.y = 2, 5 b:Scorch(drake) eq(drake.hp, other)
b:Ignite(1, 5, 3) assert(not b.map.tiles[1][5].fire)

-- Hakkar: corrupted blood spreads to neighbours only, and turns his siphon against him
math.randomseed(5)
local g, ids = squad(1, 46)
g.data.clues, g.data.lair = Data.bosses.hakkar.clues - 1, nil
g:Track(1)
assert(g.data.lair and g.data.threats[1].boss == "hakkar" and not g.data.threats[1].days)
b = g:Launch(g.data.threats[1].id, ids)
local boss = assert(b:Boss()) eq(boss.name, "Hakkar the Soulflayer")
for _, e in ipairs(b:Living("enemy")) do if e ~= boss then e.dead = true end end
local a, c, d = b.units[1], b.units[2], b.units[3]
for i = 4, 5 do b.units[i].dead = true end
b.water = nil for i = 1, 3 do b.units[i].perks = {} end
boss.awake, boss.visible = true, true
a.x, a.y, c.x, c.y, d.x, d.y = 7, 6, 8, 6, 8, 2
a.status.plague = 3
for x = 6, 9 do for y = 7, 10 do b.map.tiles[x][y].object = nil end end
b.round = 1 b.side = "enemy" b:EndSide()
assert(a.status.plague == 2 and c.status.plague == 2 and not d.status.plague, "only the neighbour catches it")
eq(b:Living("player")[1].hp, a.maxHp - 1)
boss.status.siphon, boss.hp, boss.phase = true, 30, 2
local cHp, dHp = c.hp, d.hp
b:EndSide()
assert(boss.hp <= 30 - 8 + 2 and c.hp == cHp, ("two poisoned fighters hurt him: %d, %d of %d"):format(boss.hp, c.hp, cHp))
assert(not boss.status.siphon)
boss.status.stun, boss.status.sleep = 1, 2
b.side = "player" b:EndSide()
eq(boss.ap, 3, "nothing holds him")
-- his priests come as he weakens, and his death ends it all
boss.hp, boss.phase = math.floor(boss.maxHp / 2), 0
b.side = "player" b:EndSide()
eq(#b:Living("enemy"), 3) eq(b:Find(function(u) return u.type == "blood_priest" end).awake, true)
b:Hurt(boss, 999) b:CheckEnd() eq(b.over, "victory")
g:Finish(b) eq(g.data.over, "won")
-- a lost assault leaves the lair where it is
g, ids = squad(2, 46) g:Track(99)
b = g:Launch(g.data.threats[1].id, ids) b.over = "defeat"
for _, u in ipairs(b.units) do if u.side == "player" then u.dead = true end end
g:Finish(b) eq(g.data.threats[1].boss, "hakkar")

-- Onyxia: in the air only ranged attacks reach her, marked ground burns whoever stays, and she lands again
math.randomseed(6)
g, ids = squad(3, 46, nil, "onyxia") g:Track(99)
eq(Data.zones[g.data.threats[1].zone].lair, "onyxia")
b = g:Launch(g.data.threats[1].id, ids)
boss = b:Boss() eq(boss.name, "Onyxia")
for _, e in ipairs(b:Living("enemy")) do if e ~= boss then eq(e.type, "onyxian_warder") e.dead = true end end
for i = 1, 5 do local u = b.units[i] u.perks, u.maxHp, u.hp = {}, 60, 60 end
boss.awake, boss.visible, b.water = true, true, nil
boss.hp = math.floor(boss.maxHp / 2)
b.side = "player" b:EndSide()
assert(boss.status.flying and boss.phase == 1) eq(#b:Living("enemy"), 7, "six whelps")
local sword, bolt = { kind = "attack", melee = true, range = 1 }, { kind = "attack", range = 20 }
a = b.units[1] a.x, a.y = boss.x + 1, boss.y
assert(not b:CanTarget(a, sword, boss) and not b:CanTarget(a, { kind = "charge", range = 9 }, boss) and b:CanTarget(a, bolt, boss))
for _, e in ipairs(b:Living("enemy")) do if e ~= boss then e.dead = true end end
b.side = "enemy" b:EndSide()
assert(#b.marked >= 48 and b.markedDamage == 6)
b = Battle.Restore(disk(b:Save())) boss = b:Boss() a = b.units[1]
assert(boss.status.flying and b.marked)
local safe, caught
for x = 1, b.map.width do for y = 1, b.map.height do if Rules.Walkable(b.map, x, y) and not b:UnitAt(x, y) then if b:Marked(x, y) then caught = { x, y } else safe = { x, y } end end end end
for i = 2, 5 do b.units[i].dead = true end
a.x, a.y = caught[1], caught[2] a.armor = 0
b:Erupt(boss) assert(a.hp <= 60 - 6 and not b.marked)
b.marked, a.hp, a.x, a.y = { { x = caught[1], y = caught[2] } }, 60, safe[1], safe[2]
b:Erupt(boss) eq(a.hp, 60, "off the red ground")
boss.air = 4 b.side = "player" b:EndSide()
assert(not boss.status.flying and boss.phase == 2, "she tires and lands")
a.status.fear = true b.side = "enemy" b:EndSide() eq(a.ap, 1, "afraid") eq(a.status.fear, nil)
b:Hurt(boss, 999) b:CheckEnd() eq(b.over, "victory")
g:Finish(b) eq(g.data.over, "won")

-- Emperor Thaurissan: lines of fire, a shield while his fireguards stand, rage when Moira falls
local function meet(key, seed)
	math.randomseed(seed)
	g, ids = squad(3, 46, nil, key) g:Track(99)
	eq(Data.zones[g.data.threats[1].zone].lair, key)
	b = g:Launch(g.data.threats[1].id, ids)
	boss = b:Boss() eq(boss.type, key)
	for i = 1, 5 do local u = b.units[i] u.perks, u.maxHp, u.hp, u.armor = {}, 60, 60, 0 end
	boss.awake, boss.visible, b.water = true, true, nil
end
local function kind(name) return b:Find(function(unit) return unit.type == name end) end
meet("thaurissan", 6)
assert(kind("moira") and not boss.status.aflame)
ZC.Bosses.thaurissan.Player(b, boss) assert(not b.marked)
ZC.Bosses.thaurissan.Player(b, boss) assert(#b.marked >= 9 and b:Marked(b.units[1].x, b.units[1].y) ~= nil)
b.marked = nil
boss.hp = math.floor(boss.maxHp * 0.6)
b.side = "player" b:EndSide()
assert(boss.status.aflame and kind("fireguard"))
b = Battle.Restore(disk(b:Save())) boss = b:Boss()
local before = boss.hp
b:Hurt(boss, 9, {}) eq(boss.hp, before, "the shield holds")
while kind("fireguard") do b:Hurt(kind("fireguard"), 99, {}) end
assert(not boss.status.aflame)
b:Hurt(boss, 9, {}) assert(boss.hp < before)
assert(not boss.enraged) b:Hurt(kind("moira"), 99, {}) assert(boss.enraged)
b:Hurt(boss, 999) b:CheckEnd() eq(b.over, "victory")

-- King Gordok: a charge down the red path, or into nothing; boulders that stay
meet("gordok", 6)
assert(kind("chorush"))
for _, e in ipairs(b:Living("enemy")) do if e ~= boss then e.dead = true end end
ZC.Bosses.gordok.Player(b, boss)
assert(#b.marked >= 6 and boss.rushX)
b = Battle.Restore(disk(b:Save())) boss = b:Boss()
local clear = {}
for y = 1, b.map.height do for x = 1, b.map.width do if Rules.Walkable(b.map, x, y) and not b:UnitAt(x, y) and not b:Marked(x, y) then clear[#clear + 1] = { x, y } end end end
for i = 1, 5 do b.units[i].x, b.units[i].y = clear[i][1], clear[i][2] end
local fromX, fromY = boss.x, boss.y
b.side = "player" b:EndSide()
assert(boss.status.reeling and boss.ap == 0 and (boss.x ~= fromX or boss.y ~= fromY), "he runs himself senseless")
before = boss.hp b:Hurt(boss, 5, {}) local open = before - boss.hp
boss.status.reeling = nil before = boss.hp b:Hurt(boss, 5, {}) eq(open - (before - boss.hp), 2)
boss.status.reeling, boss.beat = nil, 0
ZC.Bosses.gordok.Player(b, boss)
a = b.units[1] a.x, a.y = b.marked[1].x, b.marked[1].y
if b:UnitAt(a.x, a.y) == boss then a.x, a.y = b.marked[#b.marked].x, b.marked[#b.marked].y end
before = a.hp
ZC.Bosses.gordok.Enemy(b, boss)
assert(a.hp <= before - 6 and a.status.fear and not boss.status.reeling and not b.marked)
boss.beat = 1 ZC.Bosses.gordok.Player(b, boss)
assert(boss.rocks and #b.marked >= 4)
local rocks = boss.rocks
for i = 1, 5 do b.units[i].x, b.units[i].y = clear[i + 5][1], clear[i + 5][2] end
ZC.Bosses.gordok.Enemy(b, boss)
assert(not boss.rocks and not b.marked)
boss.hp = math.floor(boss.maxHp * 0.6) ZC.Bosses.gordok.Enemy(b, boss) assert(kind("ogre_brute") and not kind("ogre_brute").dead)
b:Hurt(boss, 999) b:CheckEnd() eq(b.over, "victory")

-- each campaign draws its boss, and the last one rests
local drawn = {}
for _ = 1, 40 do
	drawn[Campaign.New({}).data.boss] = true
	assert(Campaign.New({ last = "hakkar" }).data.boss ~= "hakkar")
end
assert(drawn.hakkar and drawn.onyxia and drawn.thaurissan and drawn.gordok)

-- how hard are they?
for _, key in ipairs({ "hakkar", "onyxia", "thaurissan", "gordok" }) do
for _, xp in ipairs({ 32, 46, 80 }) do
	local won, rounds, left = 0, 0, 0
	for seed = 1, 20 do
		math.randomseed(seed)
		g, ids = squad(seed, xp, nil, key) g:Track(99)
		b = g:Launch(g.data.threats[1].id, ids)
		for _ = 1, seed % 3 do
			if not b.over then for _, u in ipairs(b:Living("player")) do play(u, b) end b:EndSide() while b.side == "enemy" and not b.over do b:StepEnemy() end end
		end
		b = Battle.Restore(disk(b:Save()))
		run(b)
		if b.over == "victory" then won = won + 1 end
		rounds, left = rounds + b.round, left + #b:Living("player")
	end
	print(("      %s against level %d: %d/20 wins, %.1f rounds, %.1f left standing"):format(key, Campaign.LevelFor(xp), won, rounds / 20, left / 20))
end
end

-- an older save gets a boss, and credit for what it has won
local old = disk(g.data) old.boss, old.clues, old.lair, old.tally.won = nil, nil, nil, 20
old = Campaign.Load(old) assert(old.data.boss and old.data.lair)
-- lairs never turn up as ordinary threats
g = squad(3, 0)
for _ = 1, 300 do g.data.threats = {} g.data.day = math.random(60) assert(not Data.zones[g:SpawnThreat().zone].lair) end
