-- Who wears what: real gear when a guildie is near or was met before, class outfits otherwise.
dofile(ROOT .. "/tests/mock_wow.lua")
print = function() end
local ZC = MOCK.load(ROOT)
local Game, Screens, Wardrobe = ZC.Game, ZC.Screens, ZC.Wardrobe
math.randomseed(3)
SlashCmdList.ZEPPELINCOMMAND("")
Screens:Open("recruit")
local data = Game.campaign.data
local function hire(sex, class)
	for _, person in ipairs(ZC.Guild.members) do
		if person.sex == sex and person.class == class and not Game.campaign:IsKnown(person.name) then return assert(Game.campaign:Hire(person)) end
	end
	error("no such guildie")
end
data.gold = 1000
-- The player is a woman, so women can be dressed at once.
local woman = hire(3, "rogue")
local man = hire(2, "hunter")
local body = Wardrobe:Body(woman)
assert(body.kind == "dressed" and body.actor.display == "player" and body.actor.race == 7 and #body.actor.worn == 10, "class outfit")
assert(not Wardrobe:Body(man), "nobody to borrow a male body from")
Screens:Open("roster")
Screens.pick = man
Screens:Refresh()
assert(type(Screens.preview.actor.display) == "number", "an NPC stands in")
MOCK.dump()

-- A stranger walks past.
MOCK.units.mouseover = { guid = "Player-1-555", sex = 2 }
MOCK.fire("UPDATE_MOUSEOVER_UNIT")
assert(not MOCK.inspected, "strangers are not inspected")
MOCK.tick(ZC, 3)
MOCK.units.mouseover = nil
body = Wardrobe:Body(man)
assert(body.kind == "dressed" and body.actor.sex == 2 and #body.actor.worn == 9 and body.finished)
assert(Screens.preview.actor == body.actor and not body.scene.hidden, "the card picked it up")

-- The guildie is met: gear is read, and the body becomes the real one.
MOCK.now = 200
local worn = { [1] = 501, [3] = 502, [5] = 503, [7] = 504, [8] = 505, [16] = 506 }
MOCK.units.target = { guid = woman.guid, sex = 3, mate = true, items = worn }
MOCK.fire("PLAYER_TARGET_CHANGED")
assert(MOCK.inspected == "target")
MOCK.fire("INSPECT_READY", woman.guid)
assert(Wardrobe.bodies[woman.name].kind == "real" and Wardrobe.bodies[woman.name].actor.worn == "own")
assert(ZeppelinCommandDB.gear[woman.guid].count == 6)
MOCK.units.target = nil

-- Next session she is offline, but her clothes are remembered.
Wardrobe:Trim({})
body = Wardrobe:Body(woman)
assert(body.kind == "dressed" and #body.actor.worn == 6 and body.actor.worn[1] == 501)

-- In battle the same bodies stand on the board, and come back to the card afterwards.
local mate = hire(3, "druid")
local late = hire(2, "priest")
data.mission = nil
Screens:Open("map")
Screens.squad = { data.roster[1].id, woman.id, mate.id, late.id }
Screens:Refresh() Screens:Launch()
MOCK.tick(ZC, 5)
local function view(fighter) for _, v in pairs(ZC.Units.views) do if v.unit.fighter == fighter.id and v.unit.side == "player" then return v end end end
assert(view(woman).actor == Wardrobe.bodies[woman.name].actor and view(woman).scene.parent == ZC.Board.frame)
assert(type(view(late).actor.display) == "number")
MOCK.dump()
MOCK.units.mouseover = { guid = "Player-1-556", sex = 2 }
MOCK.combat = true
MOCK.fire("UPDATE_MOUSEOVER_UNIT") -- never during real combat
assert(type(view(late).actor.display) == "number")
MOCK.combat = false
MOCK.fire("UPDATE_MOUSEOVER_UNIT")
MOCK.tick(ZC, 2)
assert(view(late).actor.sex == 2 and view(late).loaded, "dressed in the middle of a battle")
MOCK.dump()
data.mission = nil
Game:ShowCamp()
Screens:Open("roster")
Screens.pick = woman
Screens:Refresh()
assert(Screens.preview.actor == Wardrobe.bodies[woman.name].actor and Screens.preview.scene.parent == Screens.card)
MOCK.dump()

-- Values the game hides, and a client without the calls: no errors, NPCs stand in.
issecretvalue = function() return true end
MOCK.fire("UPDATE_MOUSEOVER_UNIT")
MOCK.fire("NAME_PLATE_UNIT_ADDED", "mouseover")
issecretvalue = nil
MOCK.models = false
Wardrobe:Trim({})
Screens.pick = mate
Screens:Refresh()
