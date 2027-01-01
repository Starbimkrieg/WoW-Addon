-- The campaign through its real screens: hiring, launching, fighting, logging out and losing.
dofile(ROOT .. "/tests/mock_wow.lua")
print = function() end
local ZC = MOCK.load(ROOT)
local Game, Screens, Campaign, Data = ZC.Game, ZC.Screens, ZC.Campaign, ZC.Data
local _, play = assert(loadfile(ROOT .. "/tests/bot.lua"))(ZC)
math.randomseed(21)

local function press(button)
	assert(not button.hidden and not button.disabled, "button is not available: " .. tostring(button.label and button.label.text))
	button.scripts.OnClick(button)
	MOCK.dump() -- every region on screen must have a place
end
local function settle()
	for _ = 1, 400 do
		MOCK.tick(ZC, 0.5)
		if Game.battle.over and not Game:Busy() and Game.settled or Game:PlayersTurn() then return end
	end
	error("playback never settled")
end
local function disk(value)
	if type(value) ~= "table" then assert(type(value) ~= "function" and type(value) ~= "userdata") return value end
	assert(not getmetatable(value))
	local copy = {}
	for k, v in pairs(value) do copy[k] = disk(v) end
	return copy
end
-- Log out and back in: a fresh copy of the addon with only the saved variables.
local function relog()
	for _, f in ipairs(MOCK.all) do if f.scripts.OnEvent then f.scripts.OnEvent(f, "PLAYER_LOGOUT") end end
	local db, char = disk(ZeppelinCommandDB), disk(ZeppelinCommandCharDB)
	for i = #MOCK.all, 1, -1 do MOCK.all[i].scripts = {} end
	UIParent.children = {}
	ZeppelinCommandDB, ZeppelinCommandCharDB = db, char
	ZC = MOCK.load(ROOT)
	Game, Screens, Campaign, Data = ZC.Game, ZC.Screens, ZC.Campaign, ZC.Data
	_, play = assert(loadfile(ROOT .. "/tests/bot.lua"))(ZC)
	SlashCmdList.ZEPPELINCOMMAND("")
end

SlashCmdList.ZEPPELINCOMMAND("")
local data = Game.campaign.data
assert(#data.roster == 1 and data.roster[1].name == "Erikk" and data.roster[1].isPlayer)
assert(Screens.side.launch.disabled, "no squad yet")

-- recruit from the guild list, filter, scroll, and look at mercenaries
press(Screens.tabs.recruit)
assert(#ZC.Guild.members == 40, "you are not your own recruit")
assert(Screens.list.rows[1].person.level == 59)
Screens.list.scripts.OnMouseWheel(Screens.list, -1)
assert(Screens.offset == 3)
press(Screens.list.filter)
assert(tostring(Screens.classMenu.rows[0].count.text) == "40" and tostring(Screens.classMenu.rows[1].count.text) == "5")
press(Screens.classMenu.rows[8])
assert(Screens.list.rows[1].person.class == "warlock" and Screens.classes.hidden)
press(Screens.list.filter) press(Screens.classes)
assert(Screens.classes.hidden and Screens.class == "warlock", "a click elsewhere changes nothing")
press(Screens.list.filter) press(Screens.classMenu.rows[1])
assert(Screens.list.rows[1].person.class == "warrior")
press(Screens.card.action)
Screens.class = nil; Screens:Refresh()
for _ = 1, 3 do press(Screens.card.action) end
assert(#data.roster == 5 and data.gold == 100)
assert(data.roster[2].race and data.roster[2].sex, "race is known")
press(Screens.list.source)
assert(Screens.list.rows[1].person.hired and not Screens.list.rows[7].person)
press(Screens.tabs.roster)
MOCK.tick(ZC, 1)
local starts, actor = 0, Screens.preview.actor
actor.SetAnimation = function() starts = starts + 1 end
MOCK.tick(ZC, 5)
assert(starts == 0, "the idle animation plays on without being restarted")
actor.SetAnimation = nil
press(Screens.tabs.memorial)
press(Screens.tabs.map)

-- talents, gear and the workshop
local smith = data.roster[2]
assert(smith.class == "warrior")
smith.xp = 46
data.gold = 500
local sword, robe = Game.campaign:Find("dalrend"), Game.campaign:Find("arugal")
for _ = 1, 9 do Game.campaign:Find("stopwatch") end
Screens:Refresh()
assert(Screens.tabs.roster.label.text == "Roster (+5)")
Screens.side.rows[2].scripts.OnClick(Screens.side.rows[2], "RightButton")
assert(Screens.page == "roster" and Screens.pick == smith and Screens.sub == "gear")
press(Screens.gearPanel.rows[1])
assert(smith.gear.weapon == sword)
MOCK.tick(ZC, 1)
Screens.gearPanel.scripts.OnMouseWheel(Screens.gearPanel, -1)
assert(Screens.subOffset == 1)
press(Screens.gearPanel.rows[1])
assert(smith.gear.trinket and #data.stash == 9)
press(Screens.gearPanel.slots[3])
assert(not smith.gear.trinket and #data.stash == 10)
Screens.gearPanel.scripts.OnMouseWheel(Screens.gearPanel, -5)
press(Screens.gearPanel.rows[7].sell)
assert(data.gold == 515 and #data.stash == 9)
press(Screens.card.talents)
local arms = Screens.talentPanel.trees[1].nodes
press(arms[5]) assert(not smith.talents.mortal_strike, "locked")
arms[1].scripts.OnEnter(arms[1])
for i = 1, 5 do press(arms[i]) end
assert(smith.talents.mortal_strike and Game.campaign:Points(smith) == 0)
Screens.pick = data.roster[1] Screens:Refresh()
MOCK.dump()
press(Screens.card.talents)
assert(not Screens.list.hidden)
press(Screens.tabs.workshop)
assert(Screens.recipeRows[4].disabled, "not learned")
press(Screens.recipeRows[1])
press(Screens.bench.rows[1])
press(Screens.bench.craft)
assert(sword.coating == "sharpening" and data.gold == 500 and Screens.bench.craft.disabled)
press(Screens.recipeRows[2])
data.stash = {}
press(Screens.tabs.map)
data.gold = 100

local capstones = { paladin = { 11, 12, 13, 15 }, hunter = { 1, 2, 3, 5 }, warlock = { 6, 7, 8, 10 }, mage = { 1, 2, 3, 5 }, rogue = { 11, 12, 13, 15 }, priest = { 11, 12, 13, 15 }, warrior = { 6, 7, 8, 10 }, druid = { 6, 7, 8, 10 } }
local function mission()
	-- everyone flies with a capstone, so that companions and the like are played on the real screen
	for _, f in ipairs(Game.campaign.data.roster) do
		f.xp = math.max(f.xp, 50)
		for _, n in ipairs(capstones[f.class] or {}) do
			Game.campaign:Learn(f, ZC.Data.talents[f.class][math.floor((n - 1) / 5) + 1][(n - 1) % 5 + 1].id)
		end
	end
	Screens:Refresh()
	for _, row in ipairs(Screens.side.rows) do
		if not row.hidden and row.fighter.recovering == 0 and not Screens:InSquad(row.fighter.id) and #Screens.squad < 4 then press(row) end
	end
	press(Screens.side.launch)
	assert(Screens.flight and Screens.side.wait.disabled, "in the air")
	MOCK.tick(ZC, 4)
	assert(Game.mode == "battle" and Game.campaign.data.mission)
end
local function fight(turns)
	for _ = 1, turns do
		if Game.battle.over then break end
		local round = Game.battle.round
		for _, u in ipairs(Game.battle:Living("player")) do play(u, Game.battle) end
		settle()
		-- the turn ends by itself when everyone is spent
		if Game.battle.round == round and Game.battle.side == "player" and not Game.battle.over then Game:EndTurn() settle() end
	end
end

local missions, relogs, companions = 0, 0, 0
while not Game.campaign.data.over and missions < 8 do
	if #Game.campaign:Ready() >= 3 and #Game.campaign.data.threats > 0 then
		missions = missions + 1
		mission()
		settle()
		fight(2)
		if missions % 2 == 0 and not Game.battle.over then
			local before = {}
			for i, u in ipairs(Game.battle.units) do before[i] = u.name .. u.hp .. u.x .. u.y .. tostring(u.dead) end
			relog(); relogs = relogs + 1
			assert(Game.mode == "battle" and Game.campaignBattle, "the battle is still there")
			for i, u in ipairs(Game.battle.units) do assert(before[i] == u.name .. u.hp .. u.x .. u.y .. tostring(u.dead), "same battle") end
			settle()
		end
		if missions % 4 == 1 then
			-- log out in the very moment the last blow lands, before the result is shown
			while not Game.battle.over do
				for _, u in ipairs(Game.battle:Living("player")) do play(u, Game.battle) end
				if Game.battle.over then break end
				Game.battle:EndSide()
				while Game.battle.side == "enemy" and not Game.battle.over do Game.battle:StepEnemy() end
			end
			assert(Game.campaign.data.mission)
			relog(); settle()
		end
		fight(60)
		assert(Game.battle.over and not ZC.HUD.result.hidden)
		for _, u in ipairs(Game.battle.units) do if u.owner then companions = companions + 1 assert(ZC.Units.views[u.id]) end end
		MOCK.dump()
		assert(not Game.campaign.data.mission, "booked")
		local day, count = Game.campaign.data.day, #Game.campaign.data.news
		if missions % 3 == 0 then
			relog()
			assert(Game.mode == "camp" and Game.campaign.data.day == day, "results are not booked twice")
		else
			press(ZC.HUD.result.again)
		end
		assert(Game.mode == "camp")
	elseif #Game.campaign.data.roster < 6 and Game.campaign.data.gold >= 50 then
		press(Screens.tabs.recruit) press(Screens.card.action) press(Screens.tabs.map)
	else
		press(Screens.side.wait)
	end
end
assert(missions >= 4 and relogs >= 1, "played " .. missions)
assert(companions > 0, "nobody called a companion")

-- lose, and begin anew
Game.campaign.data.dread = 99
while not Game.campaign.data.over do press(Screens.side.wait) end
assert(not Screens.over.hidden)
press(Screens.over.again)
assert(Game.campaign.data.day == 1 and #Game.campaign.data.fallen == 0 and Screens.over.hidden)

-- abandoning takes two clicks
press(Screens.tabs.memorial)
local old = Game.campaign
press(Screens.card.action)
assert(Game.campaign == old)
press(Screens.card.action)
assert(Game.campaign ~= old)

-- a skirmish leaves the campaign alone
SlashCmdList.ZEPPELINCOMMAND("skirmish")
assert(Game.mode == "battle" and not Game.campaignBattle)
SlashCmdList.ZEPPELINCOMMAND("camp")
assert(Game.mode == "camp")

-- no guild, no world map art, unreadable values: mercenaries still turn up
MOCK.guild = {}
press(Screens.tabs.recruit)
assert(#Screens:People() == 6)
MOCK.guild = { { "Hidden-Realm", 60, true, "MAGE", "x", "Gnome", 2 } }
issecretvalue = function(v) return v == "Hidden-Realm" end
ZC.Guild:Scan()
assert(#ZC.Guild.members == 0)
