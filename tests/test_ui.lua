-- Plays battles through the real UI code: cursor, clicks, keys and event playback.
dofile(ROOT .. "/tests/mock_wow.lua")
print_real = print
print = function() end
local ZC = MOCK.load(ROOT)
local Game, Board, Camera, Units, Rules, Data = ZC.Game, ZC.Board, ZC.Camera, ZC.Units, ZC.Rules, ZC.Data
math.randomseed(11)
SlashCmdList.ZEPPELINCOMMAND("")
assert(Game.mode == "camp" and ZC.Screens.page == "hall" and not ZC.Screens.root.hidden, "opens in the guild hall")
SlashCmdList.ZEPPELINCOMMAND("skirmish")
assert(Camera.status == "calibrated (pixels)", Camera.status)

local function point(x, y)
	local p = Board.Point(x, y, Game.battle.map.tiles[x][y].height)
	MOCK.mouse = { Board.frame:GetLeft() + p[1], Board.frame:GetBottom() + p[2] }
	MOCK.focus = Board.frame
	MOCK.tick(ZC, 0.04)
end
local function click(which)
	Board.frame.scripts.OnMouseDown(Board.frame, which or "LeftButton")
	Board.frame.scripts.OnMouseUp(Board.frame, which or "LeftButton")
end
local function key(k) ZC.Game.window.scripts.OnKeyDown(ZC.Game.window, k) end
local function settle()
	for _ = 1, 400 do
		MOCK.tick(ZC, 0.5)
		if Game:Deploying() then Game:Begin() end
		if Game.battle.over and not Game:Busy() or Game:PlayersTurn() then return end
	end
	error("playback never settled")
end

-- placing the squad comes first: only green tiles, and no one acts yet
do
	MOCK.tick(ZC, 1)
	local b = Game.battle
	assert(b.deploying and Game:Deploying() and not Game:PlayersTurn() and ZC.HUD.endTurn.label.text == "Begin")
	local one, two = b.units[1], b.units[2]
	click() -- nothing under the mouse
	point(two.x, two.y) click() assert(Game.selected == two)
	point(one.x, one.y) click() assert(Game.selected == one)
	local free, count = nil, 0
	for _, tile in pairs(b:Zone()) do
		count = count + 1
		if not b:UnitAt(tile.x, tile.y) and Board:Pick(Board.Point(tile.x, tile.y, b.map.tiles[tile.x][tile.y].height)[1], Board.Point(tile.x, tile.y, b.map.tiles[tile.x][tile.y].height)[2]) == tile.x then free = tile end
	end
	assert(count >= 12, "room to choose: " .. count)
	point(free.x, free.y) click()
	assert(one.x == free.x and one.y == free.y)
	MOCK.tick(ZC, 1)
	assert(Units.views[one.id].x == free.x and Units.views[one.id].y == free.y)
	local foe = b:Living("enemy")[1]
	assert(not b:Place(one, foe.x, foe.y) and not b:Move(one, free.x + 1, free.y) and not b:Usable(one, one.basic))
	for _, e in ipairs(b:Living("enemy")) do assert(not e.visible and not e.awake) end
	key("TAB") assert(Game.selected ~= one)
	MOCK.dump()
	key("SPACE")
	assert(not b.deploying and ZC.HUD.turn.text:find("Round 1"))
end
settle()

-- Board and models agree to within a pixel, at every rotation and zoom.
local function aligned()
	for _, view in pairs(Units.views) do
		if MOCK.models and view.visible and not view.dead then
			local p = view.actor.pos
			local x, y = view.scene:Project3DPointTo2D(p[1], p[2], p[3])
			local b = Board.Point(view.x, view.y, view.height)
			assert(math.abs(x / MOCK.scale - b[1]) < 1 and math.abs(y / MOCK.scale - b[2]) < 1, "model is off its tile")
		end
	end
end
aligned()
for _ = 1, 4 do
	key("Q"); Board.frame.scripts.OnMouseWheel(Board.frame, 1); aligned()
	for x = 1, 14, 3 do for y = 1, 12, 3 do
		if ZC.Rules.Tile(Game.battle.map, x, y) and Game.battle.map.tiles[x][y].height == 0 then
			local p = Board.Point(x, y, 0)
			local px, py = Board:Pick(p[1], p[2])
			local back = Board:Cell(px, py)
			assert((px == x and py == y) or back.height > 0, "picked the wrong tile")
		end
	end end
end
Camera.zoom = 1; Game:Zoom(-1)

-- Sweep the cursor over the board: it must always name the tile drawn there. Also in a mirrored
-- picture, which once made one tile swallow every click.
local function sweep()
	local checked = 0
	for x = 1, 14 do for y = 1, 12 do
		local cell = Board:Cell(x, y)
		if cell and cell.height == 0 and not cell.object then
			local p = Board.Point(x, y, 0)
			local px, py = Board:Pick(p[1], p[2])
			local front = px and Board:Cell(px, py)
			assert(front and ((px == x and py == y) or front.height > 0), ("cursor on %d,%d picked %s,%s"):format(x, y, tostring(px), tostring(py)))
			checked = checked + 1
		end
	end end
	assert(checked > 60)
	assert(not Board:Pick(5, 690) and not Board:Pick(1150, 5), "nothing is picked off the map")
end
assert(Camera.kx > 0, "the picture is not mirrored")
assert(Units.probe.lightType == 0, "directional light")
sweep()
Camera.kx = -Camera.kx; Game:Reproject(); sweep()
Camera.kx = -Camera.kx; Game:Reproject()
MOCK.axis = 1; Camera:Calibrate(Units.probe); assert(Camera.kx > 0 and Camera.side == 1, "other axis convention")
MOCK.axis = -1; Camera:Calibrate(Units.probe); assert(Camera.kx > 0 and Camera.side == -1)
Game:Reproject()

-- Cover can be clicked and broken: once to aim, once more to strike.
do
	local b, unit, spot = Game.battle, Game.selected, nil
	local ability = b:Ability(unit, unit.basic)
	local x, y = unit.x, unit.y
	for _, d in ipairs({ { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }) do
		local tile = ZC.Rules.Tile(b.map, x + d[1], y + d[2])
		if not spot and tile and not tile.object and not b:UnitAt(x + d[1], y + d[2]) and tile.height == b.map.tiles[x][y].height then spot = { x + d[1], y + d[2], tile } end
	end
	spot[3].object = b:MakeObject("crate")
	Board:SetObject(spot[1], spot[2], "crate")
	Game:PressAbility(1)
	assert(Game.ability and b:CanShootObject(unit, ability, spot[1], spot[2]))
	point(spot[1], spot[2]) click()
	assert(Game.spot and ZC.HUD.target.state:GetText():find("Supply crate"), "says what will happen")
	click() settle()
	assert(unit.ap < 2 and (not spot[3].object or spot[3].object.hp < 4), "the crate took a blow: " .. unit.ap .. " " .. (spot[3].object and spot[3].object.hp or "gone"))
	spot[3].object, unit.ap = nil, 2
	Board:SetObject(spot[1], spot[2], nil)
	Game:Cancel() Game:Refresh()
end

-- A click moves the selected fighter and spends an action.
local unit = Game.selected
local goal
for _, n in pairs(Game.nodes) do if n.stop and n.from and n.cost <= 3 and n.cost >= 2 and not Units:Pick(unpack(Board.Point(n.x, n.y, 0))) then goal = n end end
point(goal.x, goal.y)
assert(Game.hover.x == goal.x and Game.hover.y == goal.y, "hover finds the tile")
click(); settle()
assert(unit.x == goal.x and unit.y == goal.y and unit.ap == 1, "moved")

local function battle(limit)
	local turns = 0
	while not Game.battle.over and turns < limit do
		turns = turns + 1
		assert(Game:PlayersTurn())
		local u = Game.selected
		local best
		for i, id in ipairs(u.abilities) do
			local a = Game.battle:Ability(u, id)
			if Game.battle:Usable(u, id) and not Game.ability then
				key(tostring(i))
				if a.kind ~= "self" and Game.target and (Game.target.side == "enemy" or Game.target.hp < Game.target.maxHp) then best = a key("TAB") key("ENTER") break end
				if a.kind == "aoe" or a.kind == "trap" or a.kind == "blink" then
					local foe
					for _, e in ipairs(Game.battle:Living("enemy")) do if e.visible and Game.battle:CanTargetTile(u, a, e.x, e.y) then foe = e end end
					if foe then point(foe.x, foe.y) click() click() best = a break end
				end
				if Game.ability then click("RightButton") end
			end
		end
		if not best then
			assert(not Game.ability, "right click cancels")
		end
		if not best and u.ap == 2 then
			local pick, score
			for _, n in pairs(Game.nodes) do
				local s = n.x + n.y + (Rules.HasAnyCover(Game.battle.map, n.x, n.y) and 3 or 0) + math.random()
				if n.stop and n.from and (not score or s > score) then pick, score = n, s end
			end
			point(pick.x, pick.y)
			if Game.hover.x == pick.x and Game.hover.y == pick.y and not Game.hover.unit then click() else Game.battle:Move(u, pick.x, pick.y) end
		elseif not best then
			key(tostring(#u.abilities - 1)) key("SPACE") -- overwatch
		end
		settle(); aligned()
		for _, v in pairs(Units.views) do
			assert(v.hp == v.unit.hp and v.dead == (v.unit.dead or false), v.unit.name .. " screen out of step")
			if not v.dead then assert(v.x == v.unit.x and v.y == v.unit.y, v.unit.name .. " drawn on the wrong tile") end
		end
		for _, cell in ipairs(Board.order) do
			local tile = Game.battle.map.tiles[cell.x][cell.y]
			assert(cell.object == (tile.object and tile.object.kind) and cell.fire == (tile.fire ~= nil), "board out of step")
		end
	end
end
for round = 1, 3 do
	battle(200)
	assert(Game.battle.over and not ZC.HUD.result.hidden, "result shown")
	Game:NewBattle(); settle()
end

-- Entering combat hides the window; no protected calls are made.
MOCK.combat = true
for _, f in ipairs(MOCK.all) do if f.scripts.OnEvent then f.scripts.OnEvent(f, "PLAYER_REGEN_DISABLED") end end
assert(Game.window.hidden)
SlashCmdList.ZEPPELINCOMMAND("")
assert(Game.window.hidden, "stays closed in combat")
key("1")
MOCK.combat = false

-- Without models or projection data the token view still plays.
MOCK.models, MOCK.project = false, "none"
SlashCmdList.ZEPPELINCOMMAND("skirmish"); settle()
assert(Camera.status:find("estimated"))
for _, v in pairs(Units.views) do if v.visible then assert(not v.token.hidden and v.scene.hidden, "token shown") end end
battle(3)
for _, c in ipairs({ "debug", "tokens", "sound", "scale 0.9", "help" }) do SlashCmdList.ZEPPELINCOMMAND(c) end

-- the left button drags the camera too, and a drag is not a click
Game:NewBattle() MOCK.tick(ZC, 1)
local unit, x, y, fx = Game.selected, Game.selected.x, Game.selected.y, Camera.focus.x
MOCK.mouse = { 600, 400 }
Board.frame.scripts.OnMouseDown(Board.frame, "LeftButton")
MOCK.mouse = { 660, 430 } MOCK.tick(ZC, 0.1)
Board.frame.scripts.OnMouseUp(Board.frame, "LeftButton")
assert(Camera.focus.x ~= fx and unit.x == x and unit.y == y and unit.ap == 2)
