-- Talents and weapon effects, one by one on a plain map.
local ZC = {}
for _, file in ipairs({ "Rules", "Data", "Enemies", "Maps", "Trees", "Champion", "Battle", "Bosses", "AI", "Campaign", "Hall", "Stories", "Looks" }) do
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
for _, class in ipairs({ "warrior", "paladin", "hunter", "rogue", "priest", "shaman", "mage", "warlock", "druid" }) do
	local trees = Data.talents[class]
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
eq(b.units[2].hp, 10) eq(b.units[1].hp + b.units[3].hp, 10 + 4 + 3) assert(b.units[2].status.bulwark)

b, me, e1 = field({ "mortal_strike", "enrage", "blood_craze" }, "warrior", { weapon = { key = "sulfuras", upgrade = "crusader" } })
calm(b)
e1.x, e1.y, e1.hp = 3, 3, 9
assert(b:Use(me, "t_mortal_strike", e1)) eq(e1.hp, 1, "6 and 2 from Sulfuras") eq(e1.status.dot, 2)
assert(not b:CanTarget(b.units[5], Data.abilities.mend, e1), "mortal wound")
me.hp = 4
b.side = "player" me.ap, me.cooldowns = 2, {}
b:Use(me, "heroic_strike", e1) assert(e1.dead) eq(me.hp, 6, "crusader") eq(me.status.zeal, 2)
b:EndSide() b:EndSide() eq(me.hp, 7, "blood craze")
me.hp, me.maxHp, me.enraged = 7, 12, nil
b:Hurt(me, 2) assert(me.enraged)

-- Crusader: 2 health for the kill, then 2 more damage on the next attack that lands, once
b, me, e1, e2 = field({}, "warrior", { weapon = { key = "sulfuras", upgrade = "crusader" } })
calm(b)
e1.x, e1.y, e1.hp, e2.x, e2.y = 3, 3, 1, 3, 4
me.hp = 4
b:Use(me, "heroic_strike", e1) assert(e1.dead) eq(me.hp, 6) eq(me.status.zeal, 2)
b = Battle.Restore(b:Save(), low) me, e2 = b.units[1], b.units[5]
local function swing() local was = e2.hp me.ap, me.cooldowns, b.side = 2, {}, "player" assert(b:Use(me, "heroic_strike", e2)) return was - e2.hp end
local strong = swing()
eq(me.status.zeal, nil, "spent") eq(strong - swing(), 2, "once")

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
b:EndSide() b:EndSide() eq(b.units[2].hp, 16, "keeps healing")

local function near(u, e) e.x, e.y = u.x + 1, u.y end
-- Hunter
b, me, e1 = field({ "call_wolf", "ferocity" }, "hunter")
assert(b:Use(me, "t_call_wolf", nil, 3, 2))
local wolf = b.units[#b.units]
eq(wolf.name, "A's wolf") eq(wolf.maxHp, 8) eq(wolf.side, "player") eq(wolf.ap, 1)
assert(not b:Use(me, "t_call_wolf", nil, 3, 1), "once")
wolf.crit = -99 near(wolf, e1) e1.hp = 30 assert(b:Use(wolf, "pet_bite", e1)) eq(e1.hp, 26)
local saved = Battle.Restore(b:Save(), low)
eq(saved.units[#saved.units].abilities[1], "pet_bite")
for i = 1, 3 do b.units[i].dead = true end
b:CheckEnd() eq(b.over, "defeat", "a wolf can't win alone")
b, me, e1 = field({ "kill_shot" }, "hunter") calm(b)
e1.hp = 15 assert(b:Use(me, "t_kill_shot", e1)) eq(e1.hp, 7) eq(me.ap, 0)
me.ap, me.cooldowns = 1, {} b:Use(me, "t_kill_shot", e1) assert(e1.dead) eq(me.ap, 1)
b, me, e1 = field({ "wyvern_sting" }, "hunter") calm(b)
assert(b:Use(me, "t_wyvern_sting", e1)) eq(e1.status.sleep, 2)
b:EndSide() eq(e1.ap, 0) b:EndSide() eq(e1.status.sleep, 1)
b:Use(me, "shoot", e1) eq(e1.status.sleep, nil, "awake")
-- Mage
b, me, e1 = field({ "presence" }, "mage") calm(b)
assert(b:Use(me, "t_presence")) eq(me.ap, 2)
b:Use(me, "frostbolt", e1) eq(me.ap, 1) b:Use(me, "fire_blast", e1) eq(me.ap, 0) eq(e1.hp, 30 - 3 - 4)
b, me, e1 = field({ "pyroblast", "ignite" }, "mage") calm(b)
assert(b:Use(me, "t_pyroblast", e1)) eq(e1.hp, 22) eq(e1.dotDamage, 2) eq(me.ap, 0)
b, me, e1, e2 = field({ "frost_nova", "shatter" }, "mage") calm(b)
near(me, e1)
assert(b:Use(me, "t_frost_nova")) eq(e1.status.root, 1) eq(e2.status.root, nil) eq(me.ap, 1)
b:Use(me, "fire_blast", e1) eq(e1.hp, 30 - 1 - 4 - 2, "shatter")
-- Rogue
b, me, e1, e2, e3 = field({ "killing_spree" }, "rogue") calm(b)
assert(b:Use(me, "t_killing_spree", e1)) eq(e1.hp + e2.hp + e3.hp, 81, "all three struck")
b, me, e1 = field({ "vanish" }, "rogue")
near(me, e1)
assert(b:Use(me, "t_vanish")) eq(me.ap, 2, "free") assert(not b:CanTarget(e1, b:Ability(e1, e1.basic), me), "unseen")
me.crit = 0 eq(Rules.HitChance(b.map, me, e1, b:Ability(me, "sinister_strike")).crit, 100)
b:EndSide() b:EndSide() eq(me.status.stealth, 1)
near(me, e1) b:Use(me, "sinister_strike", e1) eq(me.status.stealth, nil)
b, me, e1 = field({ "mutilate" }, "rogue") calm(b) near(me, e1)
b:Use(me, "t_mutilate", e1) eq(e1.hp, 25) eq(e1.status.dot, 3)
-- Priest
b, me = field({ "infusion" }, "priest")
b.units[2].ap = 0 assert(not b:CanTarget(me, b:Ability(me, "t_infusion"), me))
assert(b:Use(me, "t_infusion", b.units[2])) eq(b.units[2].ap, 1)
b, me, e1 = field({ "holy_nova" }, "priest") near(me, e1)
b.units[2].hp = 3
assert(b:Use(me, "t_holy_nova")) eq(e1.hp, 27) eq(b.units[2].hp, 6)
b, me, e1, e2 = field({ "mind_control" }, "priest") calm(b)
assert(b:Use(me, "t_mind_control", e1)) eq(e1.status.stun, 1)
assert(e2.hp + e3.hp < 60 or b.units[6].hp < 30, "it turned on a friend")
b, me, e1 = field({ "vampiric" }, "priest") calm(b) near(me, e1)
me.hp = 4 b:Use(me, "smite", e1) eq(me.hp, 5, "smite drains")
-- Paladin
b, me = field({ "lay_hands" }, "paladin")
b.units[2].hp = 1 assert(b:Use(me, "t_lay_hands", b.units[2])) eq(b.units[2].hp, b.units[2].maxHp) eq(me.ap, 1)
b, me, e1 = field({ "protection" }, "paladin")
assert(b:Use(me, "t_protection", b.units[2])) eq(me.ap, 1) b:Hurt(b.units[2], 50) eq(b.units[2].hp, b.units[2].maxHp)
b:EndSide() assert(b.units[2].status.immune) b:EndSide() assert(not b.units[2].status.immune)
b, me, e1, e2 = field({ "divine_storm" }, "paladin") near(me, e1) e2.x, e2.y = me.x + 1, me.y + 1
me.hp = 5 assert(b:Use(me, "t_divine_storm")) eq(e1.hp + e2.hp, 52) eq(me.hp, 9)
-- Warlock
b, me, e1, e2, e3 = field({ "seed", "siphon_life" }, "warlock")
assert(b:Use(me, "t_seed", nil, 7, 5)) eq(e1.status.dot, 3) eq(e2.status.dot, 3)
me.hp = 4 b:EndSide() eq(e1.hp, 28) assert(me.hp >= 6, "siphon")
b, me, e1 = field({ "voidwalker" }, "warlock")
assert(b:Use(me, "t_voidwalker", nil, 3, 2)) assert(b:Use(b.units[#b.units], "taunt")) eq(e1.status.taunt, #b.units)
b, me, e1 = field({ "chaos_bolt" }, "warlock") calm(b) e1.armor = 5
eq(Rules.HitChance(b.map, me, e1, b:Ability(me, "t_chaos_bolt")).chance, 100)
b:Use(me, "t_chaos_bolt", e1) eq(e1.hp, 24)

-- cooldowns are counted from the turn of use, so a cooldown of 1 would never be felt: no ability may start with one
for _, class in ipairs({ "warrior", "paladin", "hunter", "rogue", "priest", "shaman", "mage", "warlock", "druid" }) do
	for _, id in ipairs(Data.fighters[class].abilities) do assert(Data.abilities[id].cooldown ~= 1, id) end
end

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
