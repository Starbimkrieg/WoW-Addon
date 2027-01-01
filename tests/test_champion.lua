-- Talents and weapon effects, one by one on a plain map.
local ZC = {}
for _, file in ipairs({ "Rules", "Data", "Champion", "Battle", "AI", "Campaign" }) do
	assert(loadfile(ROOT .. "/ZeppelinCommand/Game/" .. file .. ".lua"))("ZeppelinCommand", ZC)
end
local Data, Battle, Champion, Rules = ZC.Data, ZC.Battle, ZC.Champion, ZC.Rules
local function eq(a, b, what) assert(a == b, (what or "") .. ": expected " .. tostring(b) .. ", got " .. tostring(a)) end
local roll = 1 -- 1: every shot hits for the least; use low() for that
local function low(a, b) if not a then return 0 end if b then return a end return roll end

-- A flat field: fighters at the left, three enemies close together at the right.
local function field(talents, class, gear)
	local set = {}
	for _, id in ipairs(talents) do set[id] = true end
	local b = Battle.New({ plain = true, random = low, enemies = 3, squad = {
		{ class = class, name = "A", id = 1, talents = set, gear = gear or {} }, { class = "priest", name = "B", id = 2 }, { class = "mage", name = "C", id = 3 } } })
	for x = 1, b.map.width do for y = 1, b.map.height do local t = b.map.tiles[x][y] t.height, t.object, t.ground = 0, nil, "grass" end end
	for i, u in ipairs(b.units) do
		u.armor, u.awake, u.dodge = 0, true, 0
		if u.side == "player" then u.x, u.y = 2, 2 + i else u.x, u.y, u.hp, u.maxHp = 7, i * 2 - 4, 30, 30 end
	end
	b.podAwake = { true, true }
	b:UpdateSight()
	b.events = {}
	return b, b.units[1], b.units[4], b.units[5], b.units[6]
end
-- rolls of 1: always hit, always crit unless crit is 0
local function calm(b) for _, u in ipairs(b.units) do u.crit = -99 end end

-- every talent is well formed, every capstone teaches something new, and every kit fits the bar
for class, trees in pairs(Data.talents) do
	eq(#trees, 3)
	local all = {}
	for _, tree in ipairs(trees) do
		eq(#tree, 5)
		local rows = { 0, 0, 0 }
		for _, t in ipairs(tree) do
			rows[t.row] = rows[t.row] + 1
			assert(t.icon and t.text and (t.grant or t.mods or t.stats), t.id)
			for ability in pairs(t.mods or {}) do
				local has = false
				for _, id in ipairs(Data.fighters[class].abilities) do has = has or id == ability end
				assert(has, t.id .. " changes " .. ability)
			end
			if t.row == 3 then assert(t.grant) end
			all[t.id] = true
		end
		eq(rows[1], 2) eq(rows[2], 2) eq(rows[3], 1)
	end
	-- 7 points: the widest kit is two capstones
	assert(#(Champion.Kit(class, { talents = all })) <= #Data.fighters[class].abilities + 4)
end

local b, me, e1, e2, e3 = field({ "concussion", "chain_lightning" }, "shaman")
calm(b)
eq(b:Ability(me, "lightning_bolt").damage[1], 4)
assert(b:Use(me, "t_chain_lightning", e1))
eq(30 - e1.hp, 4) eq(30 - e2.hp, 3) eq(30 - e3.hp, 2)
eq(me.cooldowns.t_chain_lightning, 3)

b, me, e1 = field({ "stormstrike" }, "shaman")
calm(b)
e1.x, e1.y = 3, 3
assert(b:Use(me, "t_stormstrike", e1)) eq(e1.hp, 25)
b:Use(b.units[3], "frostbolt", e1) eq(e1.hp, 25 - 3 - 2, "charged")
b:EndSide() b:EndSide() eq(e1.status.storm, nil)

b, me = field({ "chain_heal", "purification", "ancestral_healing" }, "shaman")
for i = 1, 3 do b.units[i].maxHp, b.units[i].hp = 20, 5 end
assert(b:Use(me, "t_chain_heal", b.units[2]))
eq(b.units[2].hp, 11) eq(b.units[1].hp + b.units[3].hp, 10 + 5 + 4) assert(b.units[2].status.bulwark)

b, me, e1 = field({ "mortal_strike", "enrage", "blood_craze" }, "warrior", { weapon = { key = "sulfuras", upgrade = "crusader" } })
calm(b)
e1.x, e1.y, e1.hp = 3, 3, 9
assert(b:Use(me, "t_mortal_strike", e1)) eq(e1.hp, 1, "6 and 2 from Sulfuras") eq(e1.status.dot, 2)
assert(not b:CanTarget(b.units[5], Data.abilities.mend, e1), "mortal wound")
me.hp = 4
b.side = "player" me.ap, me.cooldowns = 2, {}
b:Use(me, "heroic_strike", e1) assert(e1.dead) eq(me.hp, 8, "crusader")
b:EndSide() b:EndSide() eq(me.hp, 9, "blood craze")
me.hp, me.maxHp, me.enraged = 7, 12, nil
b:Hurt(me, 2) assert(me.enraged)

b, me, e1, e2 = field({ "bloodthirst" }, "warrior")
calm(b)
me.hp, e1.x, e1.y, e1.hp = 5, 3, 3, 4
assert(b:Use(me, "t_bloodthirst", e1)) eq(me.ap, 1, "one more action") eq(me.hp, 7)
b, me, e1 = field({ "shield_slam", "defiance" }, "warrior")
calm(b)
e1.x, e1.y = 3, 3
assert(b:Use(me, "taunt")) eq(e1.status.taunt, me.id) eq(me.cooldowns.taunt, 2)
assert(b:Use(me, "t_shield_slam", e1)) eq(e1.status.stun, 1)

b, me, e1, e2, e3 = field({ "starfall", "imp_moonfire" }, "druid")
calm(b)
assert(b:Use(me, "t_starfall")) eq(e1.hp + e2.hp + e3.hp, 84)
b.units[1].ap = 2 b:Use(me, "moonfire", e1) eq(e1.status.dot, 3) eq(e1.dotDamage, 2)
b, me, e1 = field({ "pounce" }, "druid")
calm(b)
b.map.tiles[5][1].object, b.map.tiles[5][2].object, b.map.tiles[5][3].object = nil, b:MakeObject("crate"), b:MakeObject("crate")
assert(b:Use(me, "t_pounce", e2 and e1 or e1)) eq(e1.status.stun, 1) eq(math.max(math.abs(me.x - e1.x), math.abs(me.y - e1.y)), 1)
b, me = field({ "tranquility", "gift_nature", "imp_rejuvenation" }, "druid")
for i = 1, 3 do b.units[i].maxHp, b.units[i].hp = 20, 5 end
assert(b:Use(me, "t_tranquility")) for i = 1, 3 do eq(b.units[i].hp, 10) end
me.ap = 1
assert(b:Use(me, "rejuvenation", b.units[2])) eq(b.units[2].hp, 15)
b:EndSide() b:EndSide() eq(b.units[2].hp, 17, "keeps healing")

-- gear tables
for key, item in pairs(Data.items) do
	assert(Champion.Describe(item.stats) ~= "" and item.item and item.tier, key)
	if item.slot == "weapon" then
		local fits = 0
		for _, r in ipairs(Data.recipes) do if Champion.Fits(r, { key = key }) then fits = fits + 1 end end
		assert(fits >= 3, key)
	end
end
for class in pairs({ warrior = 1, paladin = 1, hunter = 1, rogue = 1, priest = 1, shaman = 1, mage = 1, warlock = 1, druid = 1 }) do
	for _, slot in ipairs(Champion.SLOTS) do
		local n = 0
		for key, item in pairs(Data.items) do if item.slot == slot and Champion.CanWear(class, { key = key }) then n = n + 1 end end
		assert(n >= 2, class .. " " .. slot)
	end
end
