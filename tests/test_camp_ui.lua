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
		if Game:Deploying() then Game:Begin() end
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
assert(Screens.page == "hall" and not ZC.Board.frame.hidden, "home")
press(Screens.tabs.map)
assert(Screens.side.launch.disabled and ZC.Board.frame.hidden, "no squad yet")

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
press(Screens.tabs.hall) press(Screens.hallPage.doors.roster)
MOCK.tick(ZC, 1)
local starts, actor = 0, Screens.preview.actor
actor.SetAnimation = function() starts = starts + 1 end
MOCK.tick(ZC, 5)
assert(starts == 0, "the idle animation plays on without being restarted")
actor.SetAnimation = nil
press(Screens.tabs.hall) press(Screens.hallPage.doors.memorial)
press(Screens.tabs.map)

-- talents, gear and the workshop
local smith = data.roster[2]
assert(smith.class == "warrior")
smith.xp = 46
data.gold = 500
local sword, robe = Game.campaign:Find("dalrend"), Game.campaign:Find("arugal")
for _ = 1, 9 do Game.campaign:Find("stopwatch") end
Screens:Refresh()
assert(Screens.tabs.hall.label.text == "Guild Hall (+5)")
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
-- the crew list leads with whoever has talents to choose, and says so
press(Screens.card.gear)
local other = data.roster[3]
local was = other.xp
other.xp = ZC.Campaign.LEVELS[3]
Screens:Refresh()
for i = 1, #data.roster do
	local row = Screens.list.rows[i]
	local points = Game.campaign:Points(row.person)
	assert(row.train.hidden == (points == 0) and row.edge.hidden == (points == 0))
	assert(i == 1 or points == 0 or Game.campaign:Points(Screens.list.rows[i - 1].person) > 0, "waiting crew first")
end
assert(Screens.list.title.text:find("to spend"))
for _, row in ipairs(Screens.list.rows) do if row.person == other then press(row.train) break end end
assert(Screens.sub == "talents" and Screens.pick == other and not Screens.talentPanel.next.hidden)
press(Screens.talentPanel.next)
assert(Screens.pick == smith and Screens.sub == "talents")
other.xp = was
press(Screens.card.talents)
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
press(Screens.tabs.hall) press(Screens.hallPage.doors.workshop)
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
-- the hall: building, furniture, hovering and clicking on the crew
press(Screens.tabs.hall)
data.gold = 3000
for _, row in ipairs(Screens.hallPanel.rows) do press(row.buy) if not row.buy.hidden then press(row.buy) end assert(row.buy.hidden) end
assert(ZC.Board:Cell(9, 8).object == "chest")
-- real totems: all four, the chosen one the tallest, and never counted among the crew
do
	local props, tallest = ZC.Units.props, nil
	assert(#props == 4)
	for _, view in ipairs(props) do
		assert(view.unit.display > 4000 and not view.plate:IsShown())
		if not tallest or view.unit.def.tall > tallest.unit.def.tall then tallest = view end
	end
	assert(tallest.unit.display == Game.campaign:Totem().display)
end
data.roster[3].recovering = 2
Screens:Refresh()
MOCK.tick(ZC, 12)
local places, seated = {}, 0
for _, view in pairs(ZC.Units.views) do
	local place = view.x .. "," .. view.y
	assert(not places[place] and not ZC.Board:Cell(view.x, view.y).object, "a free place for everyone: " .. place)
	places[place] = true
	assert(view.plate.hidden and (view.unit.person.recovering == 0) == (view.rest ~= ZC.Units.ANIM.sleep))
end
local someone
for _, view in pairs(ZC.Units.views) do if view.unit.person == smith then someone = view end end
local feet = ZC.Board.Point(someone.x, someone.y, 0, 0.5)
local window = ZC.Board.frame
MOCK.mouse = { window:GetLeft() + feet[1], window:GetBottom() + feet[2] }
local cursor = GetCursorPosition
GetCursorPosition = function() return MOCK.mouse[1] * MOCK.scale, MOCK.mouse[2] * MOCK.scale end
MOCK.tick(ZC, 0.1)
assert(Screens.pointed == smith, "pointing at a fighter")
-- names follow the camera, and dragging is not clicking
local function named()
	for _, label in ipairs(Screens.names) do
		if label:IsShown() and label.text:find(smith.name) then local p = label.points.BOTTOM return p[3], p[4] end
	end
end
local function follows()
	local head = ZC.Board.Point(someone.x, someone.y, 0, someone.unit.pose == "sit" and 1.7 or 2.4)
	local x, y = named()
	assert(x and math.abs(x - head[1]) < 0.01 and math.abs(y - head[2]) < 0.01, "the name left its owner")
end
local hall, before = Screens.hallPage.scripts, named()
hall.OnMouseWheel(nil, 1) follows() assert(named() ~= before)
hall.OnMouseWheel(nil, 1) follows()
hall.OnMouseDown(nil, "LeftButton")
MOCK.mouse[1] = MOCK.mouse[1] + 60
MOCK.tick(ZC, 0.1) follows()
hall.OnMouseUp(nil, "LeftButton")
assert(Screens.page == "hall", "a drag opens nothing")
MOCK.mouse[1] = MOCK.mouse[1] - 60
for _ = 1, 4 do hall.OnMouseWheel(nil, -1) follows() end
hall.OnMouseWheel(nil, 1) hall.OnMouseWheel(nil, 1)
feet = ZC.Board.Point(someone.x, someone.y, 0, 0.5)
MOCK.mouse = { window:GetLeft() + feet[1], window:GetBottom() + feet[2] }
MOCK.tick(ZC, 0.1)
hall.OnMouseDown(nil, "LeftButton") hall.OnMouseUp(nil, "LeftButton")
assert(Screens.page == "roster" and Screens.pick == smith and ZC.Board.frame.hidden and not next(ZC.Units.views))
MOCK.mouse = { 0, 0 }
-- a full house has room, however many are hurt
local real = data.roster
for hurt = 0, 12 do
	data.roster = {}
	for i = 1, 12 do data.roster[i] = { id = 100 + i, name = "F" .. i, class = "mage", isPlayer = i == 1 or nil, xp = 0, kills = 0, missions = 0, recovering = i <= hurt and 3 or 0, talents = {}, gear = {} } end
	places = {}
	local map = Screens:HallMap()
	for _, u in ipairs(Screens:HallCrew()) do
		assert(not places[u.x .. "," .. u.y] and not map.tiles[u.x][u.y].object and not map.tiles[u.x][u.y].fire, hurt .. " hurt: " .. u.x .. "," .. u.y)
		places[u.x .. "," .. u.y] = true
	end
end
data.roster = real
data.roster[3].recovering = 0
-- choices before a flight
press(Screens.tabs.map)
assert(Game.campaign:Seats() == 5)
press(Screens.choices[2]) assert(Screens.choiceShield.hidden, "no squad, no blessing")
for i = 1, 5 do press(Screens.side.rows[i]) end
assert(#Screens.squad == 5)
press(Screens.choices[1]) press(Screens.choiceMenu.rows[4]) assert(data.totem == "water")
press(Screens.choices[2]) press(Screens.choiceMenu.rows[2]) assert(data.blessing)
if data.blessing ~= "warlock" then assert(Screens.choices[3].hidden) end
local lock = Game.campaign:Fighter(Screens.squad[2]) local was = lock.class
lock.class, data.blessing = "warlock", "warlock" Screens:Refresh()
press(Screens.choices[3]) press(Screens.choiceMenu.rows[3]) assert(data.soulstone == Screens.squad[3])
lock.class = was Screens:Refresh() assert(Screens.choices[3].hidden)
press(Screens.choices[1]) press(Screens.choiceShield) assert(Screens.choiceShield.hidden)
for i = 1, 5 do press(Screens.side.rows[i]) end
data.gold = 100

local function mission()
	if Screens.page ~= "map" then press(Screens.tabs.map) end
	if #Screens.squad > 0 then Game.campaign.data.soulstone = Screens.squad[1] end
	-- everyone flies with a capstone, so that companions and the like are played on the real screen
	for _, f in ipairs(Game.campaign.data.roster) do
		f.xp = math.max(f.xp, 50)
		for _, n in ipairs(capstones[f.class] or {}) do
			Game.campaign:Learn(f, ZC.Data.talents[f.class][math.floor((n - 1) / 5) + 1][(n - 1) % 5 + 1].id)
		end
	end
	Screens:Refresh()
	for _, row in ipairs(Screens.side.rows) do
		if not row.hidden and row.fighter.recovering == 0 and not Screens:InSquad(row.fighter.id) and #Screens.squad < Game.campaign:Seats() then press(row) end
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
		if missions % 4 == 1 and not Game.battle.over then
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
		if Screens.page ~= "map" then press(Screens.tabs.map) end
		press(Screens.side.wait)
	end
end
assert(missions >= 4 and relogs >= 1, "played " .. missions)
assert(companions > 0, "nobody called a companion")

-- lose, and begin anew
if Screens.page ~= "map" then press(Screens.tabs.map) end
Game.campaign.data.dread = 99
while not Game.campaign.data.over do press(Screens.side.wait) end
assert(not Screens.over.hidden)
press(Screens.over.again)
assert(Game.campaign.data.day == 1 and #Game.campaign.data.fallen == 0 and Screens.over.hidden)

-- abandoning asks how hard the next one should be; harder ones open with a win
press(Screens.hallPage.doors.memorial)
local old, over = Game.campaign, Screens.over
press(Screens.card.action)
assert(Game.campaign == old and not over.hidden and over.rows[2].disabled)
press(over.cancel)
assert(over.hidden and Game.campaign == old)
old.data.over = "won" Game:Credit() Game:Credit() old.data.over = nil
assert(ZC.db.clears.normal == 1, "counted once")
press(Screens.card.action) press(over.rows[2])
assert(over.again.label.text == "Begin on Hard" and over.rows[3].disabled)
press(over.again)
assert(Game.campaign ~= old and over.hidden and Game.campaign.data.difficulty == "hard")
press(Screens.tabs.map)
assert(#Game.campaign.data.threats[1].affixes >= 1 and not Screens.side.affixes[1].hidden)
Screens.side.affixes[1].scripts.OnEnter(Screens.side.affixes[1])

-- a fighter's story, on the crew page, on the map and among the fallen
do
	local c = Game.campaign
	local me = c.data.roster[1]
	c:Gain(me, "wary", "Feralas", { foes = Data.zones[c.data.threats[1].zone].foes })
	c:Gain(me, "scarred", "Feralas")
	Screens:Refresh()
	Screens.side.rows[1].scripts.OnEnter(Screens.side.rows[1])
	assert(Screens.side.rows[1].name.text:find("wary", 1, true))
	press(Screens.tabs.hall) press(Screens.hallPage.doors.roster) press(Screens.card.story)
	local panel = Screens.storyPanel
	assert(not panel.hidden and not panel.rows[2].hidden and panel.rows[3].hidden and panel.tale.text:find("never quite healed", 1, true))
	assert(Screens.card.name.text == me.name .. " the Scarred")
	press(Screens.card.story) assert(panel.hidden)
	me.died, me.where, me.killer = 1, "Feralas", "an ogre"
	table.insert(c.data.fallen, 1, me)
	press(Screens.tabs.hall) press(Screens.hallPage.doors.memorial) press(Screens.card.story)
	assert(not panel.hidden and Screens.card.talents.hidden) press(panel.back) assert(panel.hidden and not Screens.list.hidden)
	table.remove(c.data.fallen, 1)
end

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
