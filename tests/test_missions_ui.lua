-- Every new enemy, mission type and the boss, played on the real screen with the client's stand-in.
dofile(ROOT .. "/tests/mock_wow.lua")
print = function() end
local ZC = MOCK.load(ROOT)
local Game, Units, Data = ZC.Game, ZC.Units, ZC.Data
local _, play = assert(loadfile(ROOT .. "/tests/bot.lua"))(ZC)
math.randomseed(8)
SlashCmdList.ZEPPELINCOMMAND("")
local function settle()
	for _ = 1, 600 do
		MOCK.tick(ZC, 0.5)
		if Game.battle.over and not Game:Busy() and Game.settled or Game:PlayersTurn() then return end
	end
	error("playback never settled")
end
-- a model that reports its size as vectors, as the newest clients do
local scaled = 0
local probe = getmetatable(Units.probe.CreateActor and Units.probe:CreateActor())
function probe:GetActiveBoundingBox() return { x = -1, y = -1, z = 0 }, { x = 1, y = 1, z = 6 } end
function probe:SetScale(s) assert(s > 0) self.scale = s if s ~= 1 then scaled = scaled + 1 end end
for _, what in ipairs({ "satyrs", "ogres", "silithid", "dwarves", "dragonkin", "rescue", "ritual", "hold", "hakkar" }) do
	SlashCmdList.ZEPPELINCOMMAND("skirmish " .. what)
	local battle = Game.battle
	assert(Data.foes[what] and battle.foes == what or battle.mission == what or battle.boss == what, what)
	local guard = 0
	while not battle.over do
		settle()
		if battle.over then break end
		assert(ZC.HUD.support.text:find(battle:Objective(), 1, true))
		local round = battle.round
		for _, u in ipairs(battle:Living("player")) do play(u, battle) end
		settle()
		if battle.round == round and battle.side == "player" and not battle.over then Game:EndTurn() end
		guard = guard + 1
		assert(guard < 70, what .. " never ends")
	end
	settle()
	MOCK.dump()
	assert(not ZC.HUD.result.hidden)
	for _, u in ipairs(battle.units) do assert(Units.views[u.id], what .. ": nobody is missing from the screen") end
	for _, view in pairs(Units.views) do
		local tall = view.unit.def.tall
		if tall and view.loaded then assert(math.abs(view.scale - tall / 6) < 1e-9) end
		if view.unit.def.sprite then assert(not Units:Uses3D(view)) end
	end
	ZC.HUD.result.again.scripts.OnClick(ZC.HUD.result.again)
	SlashCmdList.ZEPPELINCOMMAND("camp")
end
assert(scaled > 10)
-- the last battle of a campaign, and the screen that follows
local c = Game.campaign
c:Track(99)
ZC.Screens:Open("map")
MOCK.dump()
ZC.Screens.threat = c.data.threats[1].id
ZC.Screens:Refresh()
ZC.Screens:ToggleSquad(c.data.roster[1])
ZC.Screens:Launch() MOCK.tick(ZC, 5)
assert(Game.battle.boss == "hakkar") settle()
Game.battle:Hurt(Game.battle:Boss(), 999) Game.battle:CheckEnd() Game.settled = false settle()
assert(c.data.over == "won" and not ZC.HUD.result.hidden)
ZC.HUD.result.again.scripts.OnClick(ZC.HUD.result.again)
MOCK.dump()
assert(ZC.Screens.over.title.text == "Azeroth is saved" and not ZC.Screens.over.hidden)
ZC.Screens.over.again.scripts.OnClick(ZC.Screens.over.again)
assert(not Game.campaign.data.over)
