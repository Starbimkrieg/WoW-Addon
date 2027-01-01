-- The guild hall: every building, and everything a squad takes along from it.
local ZC = {}
for _, file in ipairs({ "Rules", "Data", "Trees", "Champion", "Battle", "AI", "Campaign", "Hall" }) do
	assert(loadfile(ROOT .. "/ZeppelinCommand/Game/" .. file .. ".lua"))("ZeppelinCommand", ZC)
end
local Data, Battle, Campaign = ZC.Data, ZC.Battle, ZC.Campaign
local function eq(a, b, what) assert(a == b, (what or "") .. ": expected " .. tostring(b) .. ", got " .. tostring(a)) end
local function crew(classes)
	math.randomseed(3)
	local c = Campaign.New({ player = { name = "Me", class = classes[1] } })
	c.data.gold = 9999
	for i = 2, #classes do c:Hire({ name = "N" .. i, class = classes[i] }) end
	c.data.gold = 9999
	return c
end
local function ids(c) local t = {} for i, f in ipairs(c.data.roster) do t[i] = f.id end return t end
local function build(c, id, n) for _ = 1, n or 1 do assert(c:Build(id), id) end end

-- an economy of buildings
local c = crew({ "warrior", "mage" })
eq(c:Income(), 8) build(c, "treasury", 2) eq(c:Income(), 20) assert(not c:Build("treasury"), "no third level")
eq(c.data.gold, 9999 - 120 - 200)
build(c, "infirmary") eq(c:Healing(), 5)
build(c, "tavern", 2) eq(Campaign.LevelFor(c:Hire({ name = "Vet", class = "rogue" }).xp), 3)
build(c, "forge") eq(c:Price(ZC.Champion.Recipe.fiery), 63)
build(c, "dock") eq(c:Travel({ travel = 3 }), 2) eq(c:Travel({ travel = 1 }), 1)
build(c, "scrying") c.data.threats = {} assert(c:SpawnThreat().days >= 8)
c.data.gold = 50 assert(not c:CanBuild("warroom"))

-- the lodge improves loot
local function tiers(level)
	math.randomseed(1)
	local total, g = 0, crew({ "warrior", "mage", "priest", "hunter" })
	build(g, "lodge", level)
	for _ = 1, 600 do local r = {} g:Loot({ danger = 3, zone = 1 }, r) total = total + (r.item and Data.items[r.item].tier or 0) end
	return total
end
local none, one, two = tiers(0), tiers(1), tiers(2)
assert(none < one and one < two, none .. " " .. one .. " " .. two)

-- nothing comes along until it is built
c = crew({ "warrior", "mage", "priest", "druid", "shaman" })
local all = ids(c)
eq(#c:Totems(), 0) eq(#c:Blessings(all), 0) c.data.soulstone = 1 eq(c:Soulstone(all), nil)
assert(not c:CanLaunch(c.data.threats[1].id, all), "four seats")
build(c, "warroom") assert(c:CanLaunch(c.data.threats[1].id, all))
build(c, "totems") eq(#c:Totems(), 2) c.data.totem = "fire" eq(c:Totem(), nil, "not yet")
build(c, "totems") eq(c:Totem().id, "fire")
build(c, "blessings") eq(#c:Blessings(all), 5) eq(c:Blessing(all).class, "warrior")
c.data.blessing = "hunter" eq(c:Blessing(all).class, "warrior", "no hunter here")
c.data.blessing = "priest" eq(c:Blessing(all).class, "priest")
build(c, "soulwell") eq(c:Soulstone(all).id, 1)
local hp = Campaign.Strength(c.data.roster[1])
local b = c:Launch(c.data.threats[1].id, all)
eq(#b:Living("player"), 5) eq(b.units[1].maxHp, hp + 2) assert(b.units[1].soulstone and not b.units[2].soulstone)
eq(b:Ability(b.units[2], "flamestrike").damage[1], Data.abilities.flamestrike.damage[1] + 1, "fire totem")
b = Battle.Restore(b:Save())
eq(b:Ability(b.units[2], "flamestrike").damage[1], Data.abilities.flamestrike.damage[1] + 1, "after a logout") eq(b.totem, "fire")
-- the soulstone answers one deadly blow
b:Hurt(b.units[1], 99, { pure = true })
assert(not b.units[1].dead and b.units[1].hp == math.floor(b.units[1].maxHp / 2))
b:Hurt(b.units[1], 99, { pure = true })
assert(b.units[1].dead)
b.over = "victory" c:Finish(b)
eq(c.data.soulWait, 6) assert(not c:SoulReady()) c:Advance(6) assert(c:SoulReady())

-- a fight where each totem and blessing does what it says
local function fight(totem, blessing)
	local g = crew({ "warrior", "mage", "priest", "druid" })
	g.data.roster[2].class = blessing or "mage"
	for _, id in ipairs({ "totems", "totems", "blessings" }) do build(g, id) end
	if not blessing then g.data.hall.blessings = nil end
	g.data.totem, g.data.blessing = totem, blessing
	local battle = g:Launch(g.data.threats[1].id, ids(g))
	return battle, battle.units[1], battle:Living("enemy")[1]
end
local plain, hero = fight("none")
local move, armor = hero.move, hero.armor
plain, hero = fight("air") eq(hero.move, move + 1)
plain, hero = fight("earth") eq(hero.armor, armor + 1)
b, hero = fight("water")
hero.hp = 1 b:EndSide() b.side = "enemy" for _, e in ipairs(b:Living("enemy")) do e.acted = true end b:StepEnemy()
assert(hero.hp == 2 or hero.hp == 3, "water heals: " .. hero.hp)
b, hero = fight("none", "shaman") eq(hero.ap, 3)
local reach = 0 for _, n in pairs(b:Reach(hero)) do reach = math.max(reach, n.cost) end
assert(reach <= hero.move * 2, "a walk is at most a dash")
b, hero = fight("none", "warlock")
b:Hurt(hero, math.ceil(hero.maxHp / 2), { pure = true })
eq(hero.hp, hero.maxHp - math.ceil(hero.maxHp / 2) + 4)
b:Hurt(hero, 4, { pure = true }) eq(hero.hp, hero.maxHp - math.ceil(hero.maxHp / 2), "only once")
local foe
b, hero, foe = fight("none", "druid")
foe.x, foe.y, foe.visible, b.side = hero.x, hero.y + 2, true, "enemy"
b.random = function(low, high) return low and high and low or 1 end
local before = foe.hp
b:Resolve(foe, hero, { name = "Bite", damage = { 1, 1 }, melee = true, curve = { { 0, 0 } } })
eq(foe.hp, before - 2, "thorns")
b:Resolve(foe, hero, { name = "Shot", damage = { 1, 1 }, curve = { { 0, 0 } }, range = 9 })
eq(foe.hp, before - 2, "not at range")
for class, blessing in pairs(Data.blessings) do
	b, hero = fight("none", class)
	eq(b.blessing, class) assert(blessing.haste or next(blessing.stats))
end
