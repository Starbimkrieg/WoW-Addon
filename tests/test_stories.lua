-- Affixes, difficulty levels, and the stories battles leave behind.
local ZC = {}
for _, file in ipairs({ "Rules", "Data", "Enemies", "Maps", "Trees", "Champion", "Battle", "Bosses", "AI", "Campaign", "Hall", "Stories", "Looks" }) do
	assert(loadfile(ROOT .. "/ZeppelinCommand/Game/" .. file .. ".lua"))("ZeppelinCommand", ZC)
end
local Data, Battle, Campaign, Rules = ZC.Data, ZC.Battle, ZC.Campaign, ZC.Rules
local _, play, run = assert(loadfile(ROOT .. "/tests/bot.lua"))(ZC)
local function eq(a, b, what) assert(a == b, (what or "") .. ": expected " .. tostring(b) .. ", got " .. tostring(a)) end
local function disk(value)
	if type(value) ~= "table" then assert(type(value) ~= "function") return value end
	assert(not getmetatable(value))
	local copy = {}
	for k, v in pairs(value) do copy[k] = disk(v) end
	return copy
end

-- two fighters and two enemies on open ground, everybody awake
local function field(affixes, traits)
	math.randomseed(4)
	local b = Battle.New({ plain = true, affixes = affixes, enemies = 2, squad = {
		{ class = "warrior", name = "A", id = 1, maxHp = 20, talents = {}, gear = {}, traits = traits, against = "trolls" }, { class = "priest", name = "B", id = 2, maxHp = 20, talents = {}, gear = {} } } })
	for x = 1, b.map.width do for y = 1, b.map.height do local t = b.map.tiles[x][y] t.object, t.height, t.ground = nil, 0, "grass" end end
	for i, unit in ipairs(b.units) do unit.awake, unit.visible, unit.armor = true, true, 0 unit.x, unit.y = 3 + i * 2, 6 end
	b.podAwake = { true, true }
	return b, b.units[1], b.units[2], b.units[3], b.units[4]
end
local function at(unit, x, y) unit.x, unit.y = x, y end

local base = select(4, field()).maxHp
local b, one, two, foe, other = field({ "fortified" }) assert(foe.maxHp >= base + 2)
b = field({ "teeming" }) eq(#b:Living("enemy"), 3)
b, one, two, foe = field({ "raging" }) foe.awake = true b:Hurt(foe, foe.hp - 2, { pure = true }) assert(foe.enraged)
-- bolstering and bursting: only those close by
b, one, two, foe, other = field({ "bolstering", "bursting" })
at(foe, 5, 5) at(one, 5, 6) at(two, 9, 9) at(other, 7, 5)
local hp, bonus = other.hp, other.bonus
b.credit = one b:Hurt(foe, 99)
eq(other.hp, hp + 2) eq(other.bonus, bonus + 1) eq(one.hp, 18, "burst") eq(two.hp, 20) eq(one.kills, 1)
-- a fighter who dies in the burst
b, one, two, foe = field({ "bursting" }) at(foe, 5, 5) at(one, 5, 6) one.hp = 1 b.credit = one b:Hurt(foe, 99) assert(one.dead) eq(one.killer, "a bursting corpse")
-- sanguine: heals them, hurts us, survives a save, dries up
b, one, two, foe, other = field({ "sanguine" }) at(one, 1, 1) at(two, 1, 3)
b:Hurt(foe, 99) local px, py = foe.x, foe.y
assert(b:Pool(px, py)) b = Battle.Restore(disk(b:Save())) assert(b:Pool(px, py) and b:Has("sanguine"))
one, other = b.units[1], b.units[4]
at(other, px, py) other.hp = 1 b.side = "player" b:EndSide() eq(other.hp, math.min(other.maxHp, 4), "the blood heals them")
at(other, 12, 10) at(one, px, py) hp = one.hp b.side = "enemy" b:EndSide() eq(one.hp, hp - 1)
for _ = 1, 3 do b.side = "enemy" b:EndSide() end assert(not b:Pool(px, py))
-- volcanic: warned on even rounds, harmless to those who step off
b, one, two, foe, other = field({ "volcanic" }) at(foe, 12, 1) at(other, 12, 2)
b.side = "enemy" b:EndSide() eq(b.round, 2) assert(b:Marked(one.x, one.y) and b:Marked(two.x, two.y))
at(one, 1, 9) assert(not b:Marked(1, 9)) b:EndSide() eq(one.hp, 20) eq(two.hp, 17) assert(not b.marked)
-- necrotic: no healing after a melee hit
b, one, two, foe = field({ "necrotic" }) at(foe, one.x, one.y + 1) foe.aim = 500
while not one.status.mortal do b:Resolve(foe, one, { name = "x", kind = "attack", melee = true, range = 1, damage = { 1, 1 } }) end
assert(not b:CanTarget(two, { kind = "heal", range = 20 }, one))
-- quaking: every third round, side by side
b, one, two, foe, other = field({ "quaking" }) at(foe, 12, 1) at(other, 12, 2) at(one, 2, 2) at(two, 3, 2)
b.round = 2 b:Strike() eq(one.hp, 20) b.round = 3 b:Strike() eq(one.hp, 18) eq(two.hp, 18) at(two, 4, 2) b:Strike() eq(one.hp, 18)
b, one = field({ "grievous" }) one.hp = 9 b.side = "enemy" b:EndSide() eq(one.hp, 8) one.hp = 10 b.side = "enemy" b:EndSide() eq(one.hp, 10)

-- traits in battle
local attack = { kind = "attack", range = 20, damage = { 1, 1 } }
local function odds(traits, set)
	local battle, me, mate, target = field(nil, traits)
	at(mate, 1, 10)
	if set then set(battle, me, mate, target) end
	battle:Moods()
	return Rules.HitChance(battle.map, me, target, attack)
end
local function lower(_, me) me.aim = 50 end
local plain = odds(nil, lower)
eq(odds({ { id = "lone" } }, lower).chance, plain.chance + 10)
eq(odds({ { id = "lone" } }, function(_, me, mate) me.aim = 50 at(mate, me.x, me.y + 1) end).chance, plain.chance - 5)
eq(odds({ { id = "friend", who = 2, with = "B" } }, function(_, me, mate) me.aim = 50 at(mate, me.x, me.y + 2) end).chance, plain.chance + 8)
eq(odds({ { id = "rival", who = 2, with = "B" } }, function(_, me, mate) me.aim = 50 mate.kills = 1 end).crit, plain.crit + 12)
eq(odds({ { id = "cornered" } }, function(_, me) me.aim, me.hp = 50, 10 end).chance, plain.chance + 12)
eq(odds({ { id = "singed" } }, function(battle, me) me.aim = 50 battle:Ignite(me.x + 1, me.y, 2) end).chance, plain.chance - 10)
eq(odds({ { id = "heights" } }, function(battle, me) me.aim = 50 battle.map.tiles[me.x][me.y].height = 1 end).chance, plain.chance + 10 + 8)
eq(odds({ { id = "giantkiller" } }, function(_, me, _, target) me.aim, target.elite = 50, "swift" end).crit, plain.crit + 15)
b, one, two, foe = field(nil, { { id = "fireborn" }, { id = "watchful" } }) b:Ignite(one.x, one.y, 2) b:Scorch(one) eq(one.hp, 20)
eq(Rules.HitChance(b.map, one, foe, attack, nil, nil, true).chance, Rules.HitChance(b.map, one, foe, attack).chance)
-- a trait against one kind of enemy only counts against them
b, one = field(nil, { { id = "bane", foes = "trolls" } }) eq(b:Ability(one, one.basic).damage[1], Data.abilities[one.basic].damage[1] + 1)
b, one = field(nil, { { id = "bane", foes = "ogres" } }) eq(b:Ability(one, one.basic).damage[1], Data.abilities[one.basic].damage[1])
-- a friend's death
b, one, two = field(nil, { { id = "friend", who = 2, with = "B" } }) b:Hurt(two, 99) eq(one.status.zeal, 2)
for id, def in pairs(Data.traits) do
	local name, text = ZC.Champion.Trait({ id = id, foes = def.foes and "ogres", with = "Bob", left = 2 })
	assert(not (name .. text):find("%%"), id)
end

-- how a story goes: fear, then a grudge; shaken, then steeled; friends, then vengeance
math.randomseed(3)
local c = Campaign.New({ player = { name = "Me", class = "warrior" } })
c.data.gold = 9999
local me, bob = c.data.roster[1], c:Hire({ name = "Bob", class = "priest" })
Campaign.STORY_CHANCE = 100
local function after(mine, his, won)
	return c:Stories({ units = { { fighter = me.id, name = "Me", kills = mine.kills or 0, dead = mine.dead, deeds = mine }, { fighter = bob.id, name = "Bob", kills = his.kills or 0, dead = his.dead, deeds = his } } }, "ogres", "Feralas", won)
end
c:Gain(me, "wary", "Feralas", { foes = "ogres" })
local hpBefore, aim = Campaign.Strength(me, "ogres") eq(aim, select(2, Campaign.Strength(me)) - 8) eq(Campaign.Feels(me, "ogres"), -1) eq(Campaign.Feels(me, "trolls"), 0)
eq(#after({}, {}, true), 0, "no kill, still afraid")
after({ kills = 1 }, {}, true) assert(Campaign.Trait(me, "grudge", "ogres") and not Campaign.Trait(me, "wary") and me.nick == "the Bold") eq(Campaign.Feels(me, "ogres"), 1)
c:Gain(bob, "shaken", "Feralas", { left = 2 })
after({}, {}, true) assert(Campaign.Trait(bob, "shaken")) after({}, {}, true) assert(Campaign.Trait(bob, "steeled") and not Campaign.Trait(bob, "shaken"))
for _ = 1, 20 do after({}, {}, true) end
assert(Campaign.Trait(me, "friend").who == bob.id and Campaign.Trait(bob, "friend").with == "Me")
after({ burned = 6 }, {}, true) assert(Campaign.Trait(me, "singed") or Campaign.Trait(me, "fireborn")) assert(#me.traits <= Campaign.TRAITS_MAX)
table.remove(c.data.roster, 2) after({}, { dead = true }, true)
assert(Campaign.Trait(me, "vengeful", "ogres") and not Campaign.Trait(me, "friend"))
assert(Campaign.Load(disk(c.data)).data.roster[1].tale[1].text:find("zeppelin"))
Campaign.STORY_CHANCE = 65

-- difficulty: affixes, levels and Dread; older saves are Normal
for _, rules in ipairs(Campaign.DIFFICULTIES) do
	local g = Campaign.New({ difficulty = rules.id, boss = "onyxia", player = { name = "Me", class = "mage" } })
	for danger = 1, 5 do for _ = 1, 30 do
		local list = g:Affixes(danger) or {}
		local seen = {}
		for _, id in ipairs(list) do assert(not seen[id] and id ~= "tyrannical") seen[id] = true end
		if rules.id ~= "normal" then eq(#list, rules.affixes[danger >= 4 and 2 or 1]) elseif danger < 3 then eq(#list, 0) end
	end end
	for _, id in ipairs(g:Affixes(5, true) or {}) do assert(id ~= "volcanic") end
	eq(#(g:Affixes(5, true) or {}), rules.affixes[3])
	eq(select(2, g:Foes({ danger = 1, zone = 1 })), 1 + math.min(1, rules.level))
end
local old = disk(c.data) old.difficulty = nil for _, f in ipairs(old.roster) do f.traits, f.tale = nil, nil end
old = Campaign.Load(old) eq(old.data.difficulty, "normal") eq(Campaign.Feels(old.data.roster[1], "ogres"), 0)
assert(old:Launch(old.data.threats[1].id, { old.data.roster[1].id }))

-- what each affix does to the odds
local classes = { "warrior", "hunter", "mage", "priest", "paladin", "rogue", "shaman", "warlock", "druid" }
local kinds = { "none" } for _, affix in ipairs(Data.affixes) do if not affix.boss then kinds[#kinds + 1] = affix.id end end
local line = {}
for _, id in ipairs(kinds) do
	local won = 0
	for seed = 1, 30 do
		math.randomseed(seed)
		local squad = {}
		for i = 1, 4 do local class = classes[(seed + i * 2) % 9 + 1] squad[i] = { class = class, name = "F" .. i, id = i } end
		local fight = Battle.New({ map = ({ "ruins", "hollow", "graves", "canyon", "outpost" })[seed % 5 + 1], foes = ({ "trolls", "undead", "furbolgs", "ogres", "satyrs" })[seed % 5 + 1], squad = squad, enemies = 5, affixes = id ~= "none" and { id } or nil })
		run(fight)
		if fight.over == "victory" then won = won + 1 end
	end
	line[#line + 1] = id .. " " .. won
end
print("      wins of 30 with each affix: " .. table.concat(line, ", "))
-- and what whole campaigns leave behind on each difficulty
for _, rules in ipairs(Campaign.DIFFICULTIES) do
	local tally, told, members, won, lost = {}, 0, 0, 0, 0
	for seed = 1, 6 do
		math.randomseed(seed)
		local g, n = Campaign.New({ difficulty = rules.id, player = { name = "Me", class = classes[seed] } }), 0
		while not g.data.over and g.data.day < 45 do
			while #g.data.roster < 6 do n = n + 1 if not g:Hire({ name = "R" .. n, class = classes[math.random(9)] }) then break end end
			for _, f in ipairs(g.data.roster) do
				for _, tree in ipairs(Data.talents[f.class]) do for _, t in ipairs(tree) do g:Learn(f, t.id) end end
				for _, item in ipairs({ unpack(g.data.stash) }) do if ZC.Champion.CanWear(f.class, item) and not f.gear[Data.items[item.key].slot] then g:Equip(f, item) end end
			end
			for _, hall in ipairs(Data.hall) do g:Build(hall.id) end
			local ready, best = g:Ready(), nil
			for _, t in ipairs(g.data.threats) do if t.days and (not best or t.danger < best.danger) then best = t end end
			if best and #ready >= 4 then
				local ids = {} for i = 1, 4 do ids[i] = ready[i].id end
				local fight = g:Launch(best.id, ids)
				if fight then fight = Battle.Restore(disk(fight:Save())) run(fight) if not fight.over then fight.over = "victory" end assert(g:Finish(fight)) end
			else g:Advance(1) end
			disk(g.data)
		end
		won, lost = won + g.data.tally.won, lost + g.data.tally.lost
		for _, list in ipairs({ g.data.roster, g.data.fallen }) do for _, f in ipairs(list) do
			members = members + 1 assert(#(f.traits or {}) <= Campaign.TRAITS_MAX + 1)
			for _, trait in ipairs(f.traits or {}) do tally[trait.id] = (tally[trait.id] or 0) + 1 told = told + 1 end
		end end
	end
	local parts = {} for id, count in pairs(tally) do parts[#parts + 1] = id .. " " .. count end table.sort(parts)
	print(("      %s: %d won, %d lost; %d traits on %d fighters: %s"):format(rules.name, won, lost, told, members, table.concat(parts, ", ")))
end
