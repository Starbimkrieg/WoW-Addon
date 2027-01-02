-- The game window: input, turn flow and playback of battle events.
local ADDON, ZC = ...
local Rules, Data, Battle = ZC.Rules, ZC.Data, ZC.Battle
local Camera, Board, Units, HUD = ZC.Camera, ZC.Board, ZC.Units, ZC.HUD
local Campaign, Guild, Screens, Wardrobe = ZC.Campaign, ZC.Guild, ZC.Screens, ZC.Wardrobe
local Game = { tweens = {}, wait = 0, index = 1 }
ZC.Game = Game

local ANIM = Units.ANIM
local WIDTH, HEIGHT = 1180, 740
local BOLTS = {
	frost = { 0.45, 0.8, 1 }, fire = { 1, 0.45, 0.1 }, holy = { 1, 0.95, 0.6 },
	shadow = { 0.65, 0.25, 0.95 }, nature = { 0.35, 1, 0.4 }, shock = { 0.5, 0.65, 1 },
}

local function say(message) print("|cffffd100Zeppelin Command:|r " .. message) end

local function sound(name)
	local kit = SOUNDKIT and SOUNDKIT[name]
	if kit and not (ZC.db and ZC.db.mute) then PlaySound(kit) end
end

---------------------------------------------------------------- window
function Game:CreateWindow()
	local window = CreateFrame("Frame", "ZeppelinCommandFrame", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
	self.window = window
	window:SetSize(WIDTH, HEIGHT)
	window:SetPoint("CENTER")
	window:SetFrameStrata("HIGH")
	window:SetToplevel(true)
	window:EnableMouse(true)
	window:SetMovable(true)
	window:SetClampedToScreen(true)
	window:SetScale(ZC.db.scale or math.min(1, UIParent:GetWidth() * 0.94 / WIDTH, UIParent:GetHeight() * 0.94 / HEIGHT))
	if window.SetBackdrop then
		window:SetBackdrop({
			bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background-Dark",
			edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Gold-Border",
			tile = true, tileSize = 32, edgeSize = 32, insets = { left = 10, right = 10, top = 10, bottom = 10 },
		})
	end
	local title = window:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	title:SetPoint("TOP", 0, -14)
	title:SetText("Zeppelin Command")
	self.title = title
	local close = CreateFrame("Button", nil, window, "UIPanelCloseButton")
	close:SetPoint("TOPRIGHT", -6, -6)
	close:SetScript("OnClick", function() window:Hide() end)
	local handle = CreateFrame("Frame", nil, window)
	handle:SetPoint("TOPLEFT", 10, -8)
	handle:SetPoint("TOPRIGHT", -40, -8)
	handle:SetHeight(24)
	handle:EnableMouse(true)
	handle:RegisterForDrag("LeftButton")
	handle:SetScript("OnDragStart", function() window:StartMoving() end)
	handle:SetScript("OnDragStop", function() window:StopMovingOrSizing() end)

	local board = Board:Create(window)
	board:SetPoint("TOPLEFT", 12, -34)
	board:SetSize(WIDTH - 24, HEIGHT - 46)
	board:EnableMouse(true)
	board:EnableMouseWheel(true)
	board:SetScript("OnMouseDown", function(_, which) self:MouseDown(which) end)
	board:SetScript("OnMouseUp", function(_, which) self:MouseUp(which) end)
	board:SetScript("OnMouseWheel", function(_, delta) self:Zoom(delta) end)

	self.fx = CreateFrame("Frame", nil, board)
	self.fx:SetAllPoints(board)
	self.fx:SetFrameLevel(board:GetFrameLevel() + 120)
	self.texts, self.sparks = {}, {}

	HUD:Create(window, self)
	Screens:Create(window, self)
	window:SetScript("OnUpdate", function(_, elapsed) self:Update(elapsed) end)
	window:EnableKeyboard(true)
	window:SetScript("OnKeyDown", function(_, key) self:KeyDown(key) end)
	window:Hide()
end

function Game:Open()
	if InCombatLockdown() then say("finish your fight first.") return end
	if not self.window then self:CreateWindow() end
	self.window:Show()
	if self.mode then return end
	local saved = ZC.char
	self.campaign = Campaign.Load(saved.campaign)
	if not self.campaign then
		self:NewCampaign()
		if self:Unlocked("hard") then Screens:Fresh() end -- there is a choice to make
		return
	end
	self:Credit()
	local mission = self.campaign.data.mission
	if mission and saved.battle then
		self.campaignBattle = true
		self:StartBattle(Battle.Restore(saved.battle))
		HUD:Log("The battle picks up where you left it.", "warn")
	else
		self.campaign.data.mission = nil
		self:ShowCamp()
	end
	saved.battle = nil
end

---------------------------------------------------------------- campaign
-- Harder campaigns open for every character once the one before has been won.
function Game:Unlocked(id)
	local needs = Campaign.Difficulty[id] and Campaign.Difficulty[id].needs
	return not needs or (ZC.db.clears[needs] or 0) > 0
end

-- Counts a won campaign, once.
function Game:Credit()
	local data = self.campaign and self.campaign.data
	if not data or data.over ~= "won" or data.credited then return end
	data.credited = true
	ZC.db.clears[data.difficulty] = (ZC.db.clears[data.difficulty] or 0) + 1
end

function Game:NewCampaign(difficulty)
	local last = self.campaign and self.campaign.data.boss
	self.campaign = Campaign.New({ faction = UnitFactionGroup("player"), player = Guild:Me(), last = last, difficulty = difficulty and self:Unlocked(difficulty) and difficulty or "normal" })
	ZC.char.campaign, ZC.char.battle = self.campaign.data, nil
	self:ShowCamp()
end

-- Between battles. The board is hidden so that it costs nothing.
function Game:ShowCamp()
	self.mode, self.battle, self.campaignBattle = "camp", nil, nil
	Units:Clear()
	Board.frame:Hide()
	HUD.root:Hide()
	GameTooltip:Hide()
	for _, pool in ipairs({ self.texts, self.sparks }) do for _, t in ipairs(pool) do t:Hide() t.busy = nil end end
	self.title:SetText("Zeppelin Command")
	Screens:Show()
end

function Game:Look(person)
	return Data.Look(self.campaign and self.campaign.data.faction or UnitFactionGroup("player"), person.class, person.race, person.sex)
end

function Game:Deploy(threat, squad)
	local battle = self.campaign:Launch(threat, squad, function(fighter) return self:Look(fighter) end, true)
	if not battle then Screens:Show() return end
	self.campaignBattle = true
	self:StartBattle(battle)
end

function Game:AfterBattle()
	if self.campaignBattle or self.mode == "camp" then self:ShowCamp() else self:NewBattle() end
end

-- SavedVariables are written at logout, so this is the moment to pack up a running battle.
function Game:Pack()
	if self.campaign then ZC.char.campaign = self.campaign.data end
	if self.campaign and self.campaign.data.mission and self.campaignBattle and self.battle then
		ZC.char.battle = self.battle:Save()
	elseif self.mode then
		ZC.char.battle = nil
	end
end

function Game:Toggle()
	if self.window and self.window:IsShown() then self.window:Hide() else self:Open() end
end

---------------------------------------------------------------- battles
-- A one-off fight outside the campaign.
-- what: an enemy such as "ogres", a kind of mission such as "rescue", or a boss such as "hakkar".
-- Affixes may follow, as in "ogres bursting quaking".
function Game:NewBattle(words)
	self.campaignBattle = nil
	local what, affixes, site, asked = nil, {}, nil, nil
	for word in (words or ""):gmatch("%S+") do
		if Data.Affix[word] then affixes[#affixes + 1] = word
		elseif tonumber(word) then site = math.max(1, math.min(5, math.floor(tonumber(word))))
		else what = what or word end
	end
	local faction = UnitFactionGroup("player")
	local options = { faction = faction, place = "Gurubashi Ruins, Stranglethorn Vale" }
	local boss = Data.bosses[what]
	local fits = {}
	for _, zone in ipairs(Data.zones) do -- by faction, or by the name of the zone: /zc skirmish feralas 3
		if not zone.lair and what and (zone.foes == what or zone.zone:lower():gsub("[^a-z]", ""):find(what:lower():gsub("[^a-z]", ""), 1, true)) then fits[#fits + 1] = zone end
	end
	asked = #fits > 0 and fits[math.random(#fits)]
	for _, zone in ipairs(Data.zones) do
		if boss and zone.lair == what or not boss and zone == asked then
			options.foes, options.tribe, options.biome, options.place = zone.foes, zone.tribe, zone.biome, zone.zone
			options.map = boss and boss.map
			if not boss then
				options.layout = Data.Layout(zone, site or math.random(5), math.random(1000000))
				options.place = options.layout.name .. ", " .. zone.zone
			end
			break
		end
	end
	if not options.foes then
		local zone = Data.zones[1]
		options.biome, options.layout = zone.biome, Data.Layout(zone, site or math.random(5), math.random(1000000))
		options.place = options.layout.name .. ", " .. zone.zone
	end
	options.enemies = 5 + (options.foes and Data.foes[options.foes].more or 0)
	if Data.missions[what] and what ~= "boss" then
		options.mission = what
		options.captive = { name = "Captive", class = "rogue", display = Data.Look(faction, "rogue"), level = 1 }
	end
	if boss then -- a seasoned crew, since he is no match for beginners
		options.boss, options.enemies, options.level, options.squad = what, boss.guards, boss.level, {}
		for i, class in ipairs({ "warrior", "hunter", "mage", "priest", "paladin" }) do
			local def = Data.fighters[class]
			options.squad[i] = { class = class, name = def[faction] and def[faction].name or def.title, display = Data.Look(faction, class),
				maxHp = def.hp + 7, aim = def.aim + 15, level = 6, talents = {}, gear = {} }
			for _, talent in ipairs(Data.talents[class][1]) do options.squad[i].talents[talent.id] = true end
		end
	end
	options.deploy, options.affixes = true, #affixes > 0 and affixes or nil
	self:StartBattle(Battle.New(options))
end

function Game:StartBattle(battle)
	self.mode, self.battle = "battle", battle
	Screens:Hide()
	Board.frame:Show()
	HUD.root:Show()
	self.title:SetText("Zeppelin Command  -  " .. battle.place)
	self.settled, self.pending, self.hover, self.floats = false, nil, nil, {}
	self.reported, self.report = nil, nil
	self.tweens, self.wait, self.index = {}, 0, 1
	self.selected, self.ability, self.target, self.spot, self.hoverX = nil, nil, nil, nil, nil
	for _, t in ipairs(self.texts) do t:Hide() t.busy = nil end
	for _, t in ipairs(self.sparks) do t:Hide() t.busy = nil end
	HUD.result:Hide()
	HUD:HideTarget()
	HUD:ClearLog()
	Camera.turn, Camera.zoom, self.pan = 0, 1.25, nil
	Camera:Init(Board.frame, self.battle.map)
	Units:Init()
	Camera:Calibrate(Units.probe)
	Camera:Fit()
	self.recheck = 0.3 -- the client may only know its projection after a first drawn frame
	Board:Load(self.battle)
	Units:Load(self.battle)
	for _, trap in pairs(battle.traps) do Board:SetTrap(trap.x, trap.y, true) end
	local lead = battle:Living("player")[1] or battle.units[1]
	Camera.focus.x, Camera.focus.y = Camera:World(lead.x + 2, lead.y + 2)
	self:Reproject()
	HUD:SetTurn(battle.side, battle.round, battle.deploying)
	HUD:SetSupport(battle)
	HUD:Log("The enemy is out there somewhere. Move up, and stay in cover.", "warn")
	self:SelectNext()
end

function Game:Busy()
	return self.wait > 0 or #self.tweens > 0 or self.index <= #self.battle.events
end

function Game:PlayersTurn()
	return self.battle.side == "player" and not self.battle.over and not self.battle.deploying and not self:Busy()
end

-- Before the first turn, while the squad is being placed.
function Game:Deploying() return self.battle.deploying and not self:Busy() or false end

function Game:Begin()
	if not self:Deploying() then return end
	self.battle:Begin()
	HUD:SetTurn(self.battle.side, self.battle.round)
	HUD:SetHint("")
	self.settled = false
end

function Game:Select(unit)
	if unit.dead or unit.side ~= "player" or not (self:PlayersTurn() or self:Deploying()) then return end
	self.selected = unit
	self:LookAt(unit.x, unit.y)
	self:ClearAbility()
end

function Game:SelectNext()
	local squad = self.battle:Living("player")
	local start = 0
	for i, unit in ipairs(squad) do if unit == self.selected then start = i end end
	for i = 1, #squad do
		local unit = squad[(start + i - 1) % #squad + 1]
		if unit.ap > 0 then
			self.selected = unit
			self:LookAt(unit.x, unit.y)
			self:ClearAbility()
			return true
		end
	end
	return false
end

function Game:ClearAbility()
	self.ability, self.target, self.spot = nil, nil, nil
	HUD:HideTarget()
	self:Refresh()
end

function Game:PressAbility(index)
	local unit = self.selected
	local id = unit and unit.abilities[index]
	if not id or not self:PlayersTurn() then return end
	local ability = self.battle:Ability(unit, id)
	if not self.battle:Usable(unit, id) then return end
	if self.ability == ability then
		if ability.kind == "self" then self:Confirm() else self:ClearAbility() end
		return
	end
	self.ability, self.target, self.spot = ability, nil, nil
	local targets = self.battle:Targets(unit, ability)
	if #targets > 0 then
		-- Start on the best odds (or the most wounded friend).
		table.sort(targets, function(a, b) return self:Worth(a) > self:Worth(b) end)
		self.target = targets[1]
	end
	self:Refresh()
end

function Game:Worth(target)
	if target.side == "player" then return target.maxHp - target.hp - target.id / 100 end
	return Rules.HitChance(self.battle.map, self.selected, target, self.ability).chance - target.hp / 100 - target.id / 10000
end

function Game:CycleTarget()
	local targets = self.battle:Targets(self.selected, self.ability)
	for i, target in ipairs(targets) do
		if target == self.target then self.target = targets[i % #targets + 1] self:Refresh() return end
	end
	self.target = targets[1]
	self:Refresh()
end

function Game:Confirm()
	if not self:PlayersTurn() or not self.ability or not self.selected then return end
	local ability, unit = self.ability, self.selected
	local done
	if self.target then done = self.battle:Use(unit, ability.id, self.target)
	elseif self.spot then done = self.battle:Use(unit, ability.id, nil, self.spot.x, self.spot.y)
	elseif ability.kind == "self" then done = self.battle:Use(unit, ability.id) end
	if done then self:ClearAbility() end
end

function Game:Cancel() if self.ability then self:ClearAbility() end end

function Game:EndTurn()
	if self:Deploying() then self:Begin() return end
	if not self:PlayersTurn() then return end
	self.battle:EndSide()
	self:ClearAbility()
end

---------------------------------------------------------------- input
function Game:Cursor()
	local x, y = GetCursorPosition()
	local scale = Board.frame:GetEffectiveScale()
	return x / scale - Board.frame:GetLeft(), y / scale - Board.frame:GetBottom()
end

function Game:MouseDown(which)
	local x, y = self:Cursor()
	self.press = { which = which, x = x, y = y, fx = Camera.focus.x, fy = Camera.focus.y }
end

function Game:MouseUp(which)
	local press = self.press
	self.press = nil
	if not press or press.which ~= which or press.dragged then return end
	if which == "RightButton" then self:Cancel() return end
	if which == "LeftButton" and self:Deploying() then self:ClickZone() elseif which == "LeftButton" and self:PlayersTurn() then self:Click() end
end

function Game:Drag()
	local press = self.press
	if not press then return end
	local x, y = self:Cursor()
	local dx, dy = x - press.x, y - press.y
	if not press.dragged and dx * dx + dy * dy < 36 then return end
	press.dragged = true
	self.pan = nil
	if press.lastX == x and press.lastY == y then return end
	press.lastX, press.lastY = x, y
	local yards = Camera.distance / Camera.zoom / Camera.kx
	local r, f = Camera.right, Camera.forward
	local ground = math.cos(Camera.PITCH)
	local across, along = -dx * yards, -dy * yards / math.sin(Camera.PITCH)
	local spare = Camera.slide and 8 or 0
	local limitX, limitY = Camera.map.width * Camera.TILE / 2 + spare, Camera.map.height * Camera.TILE / 2 + spare
	local nx = press.fx + r[1] * across + f[1] / ground * along
	local ny = press.fy + r[2] * across + f[2] / ground * along
	Camera.focus.x = math.max(-limitX, math.min(limitX, nx))
	Camera.focus.y = math.max(-limitY, math.min(limitY, ny))
	self:Reproject()
end

function Game:Zoom(delta)
	local before, slide = Camera.zoom, Camera.slide
	Camera.zoom = math.max(0.8, math.min(3, before * (delta > 0 and 1.15 or 1 / 1.15)))
	if slide then -- keep what is in the middle of the room's part of the window where it is
		local change = 1 / Camera.zoom - 1 / before
		Camera.focus.x, Camera.focus.y = Camera.focus.x + slide.x * change, Camera.focus.y + slide.y * change
	end
	self.pan = nil
	if Camera.zoom <= 1.01 then Camera.focus.x, Camera.focus.y = Camera.home.x, Camera.home.y end
	self:Reproject()
end

-- Glide to a tile. Only when zoomed in; otherwise the whole map is on screen already.
function Game:LookAt(x, y, always)
	if Camera.zoom <= 1.01 then return end
	local wx, wy = Camera:World(x, y)
	if not always then
		local at, w, h = Board.Point(x, y, 0), Board.frame:GetSize()
		if at[1] > w * 0.22 and at[1] < w * 0.74 and at[2] > h * 0.27 and at[2] < h * 0.72 then return end
	end
	self.pan = { x = wx, y = wy }
end

function Game:Glide(elapsed)
	local pan, focus = self.pan, Camera.focus
	if not pan then return end
	local t = math.min(1, elapsed * 7)
	focus.x, focus.y = focus.x + (pan.x - focus.x) * t, focus.y + (pan.y - focus.y) * t
	if math.abs(pan.x - focus.x) + math.abs(pan.y - focus.y) < 0.15 then self.pan = nil end
	self:Reproject()
end

function Game:Rotate(step)
	Camera.turn = (Camera.turn + step) % 4
	Camera:Update()
	Camera:Fit()
	self:Reproject()
end

function Game:Reproject()
	Camera:Update()
	Board:Layout()
	Units:Layout()
	if Screens.hallKey then Screens:PlaceNames() end
	self.hoverX = nil
end

-- Placing the squad: pick a fighter, then a green tile.
function Game:ClickZone()
	local unit, hover = self.selected, self.hover
	if not hover or not hover.x then return end
	if hover.unit and hover.unit.side == "player" then
		if not hover.unit.status.bound then self:Select(hover.unit) end
	elseif unit and not self.battle:Place(unit, hover.x, hover.y) then
		HUD:SetHint("Fighters can only start on the green tiles.")
	end
end

function Game:Click()
	local battle, unit, hover = self.battle, self.selected, self.hover
	if not unit or not hover then return end
	local over = hover.unit
	if self.ability then
		local kind = self.ability.kind
		if over and battle:CanTarget(unit, self.ability, over) then
			if self.target == over then self:Confirm() else self.target, self.spot = over, nil self:Refresh() end
		elseif hover.x and (battle:CanShootObject(unit, self.ability, hover.x, hover.y)
			or battle:CanTargetTile(unit, self.ability, hover.x, hover.y)) then
			if self.spot and self.spot.x == hover.x and self.spot.y == hover.y then
				self:Confirm()
			else
				self.target, self.spot = nil, { x = hover.x, y = hover.y }
				self:Refresh()
			end
		elseif over and over.side == "player" and kind ~= "heal" and kind ~= "shield" then
			self:Select(over)
		end
		return
	end
	if over and over.side == "player" then
		if over.ap > 0 then self:Select(over) end
	elseif over then
		-- Clicking a troll readies the basic attack on it.
		local ability = battle:Ability(unit, unit.basic)
		if battle:Usable(unit, unit.basic) and battle:CanTarget(unit, ability, over) then
			self.ability, self.target = ability, over
			self:Refresh()
		else
			HUD:SetHint("No clear attack on " .. over.name .. " from here.")
		end
	elseif hover.x then
		if battle:Move(unit, hover.x, hover.y) then
			self:Refresh()
		else
			HUD:SetHint(battle.map.tiles[hover.x][hover.y].object and "Something is in the way there."
				or unit.name .. " can't reach that tile this turn.")
		end
	end
end

function Game:KeyDown(key)
	local used = false
	if self.mode == "camp" then
		if key == "ESCAPE" and self.window:IsMouseOver() then
			used = true
			self.window:Hide()
		end
	elseif self.window:IsMouseOver() and self.battle then
		used = true
		local number = tonumber(key)
		if number and number >= 1 and number <= 8 then self:PressAbility(number)
		elseif key == "Q" then self:Rotate(1)
		elseif key == "E" then self:Rotate(-1)
		elseif (key == "SPACE" or key == "ENTER") and self:Deploying() then self:Begin()
		elseif key == "TAB" and (self:PlayersTurn() or self:Deploying()) then
			if self.ability and self.target then self:CycleTarget() else self:SelectNext() end
		elseif (key == "SPACE" or key == "ENTER") and self.ability then self:Confirm()
		elseif key == "ESCAPE" then
			if self.ability then self:Cancel() else self.window:Hide() end
		else used = false end
	end
	if not InCombatLockdown() then self.window:SetPropagateKeyboardInput(not used) end
end

---------------------------------------------------------------- what is highlighted
local HINTS = {
	attack = "Click a target, then click it again to attack.", charge = "Pick an enemy to charge.",
	aoe = "Click a tile to aim, click it again to cast.", trap = "Click a tile, then again to set the trap.",
	blink = "Click a tile, then again to blink there.", heal = "Pick a wounded ally.", summon = "Click a tile, then again to summon there.", shield = "Pick an ally.",
}

function Game:Refresh()
	local battle, unit = self.battle, self.selected
	local free = self:PlayersTurn()
	Board:ClearMarks()
	Board:ClearRings()
	for _, view in pairs(Units.views) do Units:SetSight(view, nil) end
	HUD:UpdateSquad(battle, unit)
	HUD:UpdateActions(battle, unit, self.ability, not free)
	self.nodes, self.zone = nil, nil
	if self:Deploying() then
		self.zone = battle:Zone()
		for _, tile in pairs(self.zone) do Board:Mark(tile.x, tile.y, "mark", 0.3, 0.9, 0.35, 0.5) end
		if unit then Board:Mark(unit.x, unit.y, "ring", 0.4, 1, 0.4) end
		HUD:HideTarget()
		HUD:SetHint("Click a fighter, then a green tile to place them. Press Begin when you're ready.")
		return
	end
	for _, pool in pairs(battle.pools) do Board:Mark(pool.x, pool.y, "area", 0.6, 0, 0.1, 0.75) end
	if free then for _, spot in ipairs(battle.marked or {}) do Board:Mark(spot.x, spot.y, "area", 1, 0.15, 0.05, 0.85) end end
	if not free or not unit or unit.dead then HUD:SetHint("") HUD:HideTarget() return end
	Board:Mark(unit.x, unit.y, "ring", 0.4, 1, 0.4)
	local ability = self.ability
	if not ability then
		HUD:HideTarget()
		if unit.ap > 0 then
			self.nodes = battle:Reach(unit)
			local one = battle:MoveAllowance(unit)
			for _, node in pairs(self.nodes) do
				if node.stop and node.from and not battle:Marked(node.x, node.y) and not battle:Pool(node.x, node.y) then -- red ground stays red
					if node.cost <= one and unit.ap >= 1 then Board:Mark(node.x, node.y, "mark", 0.25, 0.6, 1, 0.55)
					else Board:Mark(node.x, node.y, "mark", 1, 0.8, 0.2, 0.38) end
				end
			end
			HUD:SetHint(unit.ap == 2 and "Blue: move and still act. Yellow: dash, uses both actions." or "One action left: move, or use an ability.")
		end
		return
	end

	local odds
	for _, target in ipairs(battle:Targets(unit, ability)) do
		local friend = target.side == "player"
		Board:Mark(target.x, target.y, "ring", friend and 0.4 or 1, friend and 1 or 0.3, 0.25, target == self.target and 1 or 0.5)
		if ability.kind == "attack" then
			Units:SetSight(Units.views[target.id], Rules.HitChance(battle.map, unit, target, ability).chance .. "%")
		end
	end
	if self.target then
		if self.target.side == "enemy" then
			local x, y
			if ability.kind == "charge" then
				local tile = battle:ChargeTile(unit, ability, self.target)
				if tile then x, y = tile.x, tile.y Board:Mark(x, y, "mark", 1, 0.5, 0.2, 0.8) end
			end
			odds = Rules.HitChance(battle.map, unit, self.target, ability, x, y)
			self:MarkCover(self.target.x, self.target.y, x or unit.x, y or unit.y)
		end
	elseif ability.kind == "aoe" or ability.kind == "blink" or ability.kind == "trap" or ability.kind == "summon" then
		for _, cell in ipairs(Board.order) do
			if battle:CanTargetTile(unit, ability, cell.x, cell.y) then Board:Mark(cell.x, cell.y, "mark", 0.6, 0.45, 1, 0.45) end
		end
	elseif ability.nova then
		for _, other in ipairs(battle.units) do
			if battle:InNova(unit, ability, other) then
				local friend = other.side == "player"
				Board:Mark(other.x, other.y, "ring", friend and 0.4 or 1, friend and 1 or 0.3, 0.25, 1)
			end
		end
	elseif ability.kind == "attack" then -- kegs stand out, other cover that can be broken only faintly
		for _, cell in ipairs(Board.order) do
			if battle:CanShootObject(unit, ability, cell.x, cell.y) then
				if battle.map.tiles[cell.x][cell.y].object.explodes then Board:Mark(cell.x, cell.y, "ring", 1, 0.6, 0.1)
				else Board:Mark(cell.x, cell.y, "ring", 0.9, 0.85, 0.7, 0.3) end
			end
		end
	end
	local aim = self.spot or (not self.target and self.hover and self.hover.x and self.hover)
	if aim and ability.radius and battle:CanTargetTile(unit, ability, aim.x, aim.y) then
		for _, spot in ipairs(battle:Area(aim.x, aim.y, ability.radius)) do
			Board:Mark(spot.x, spot.y, "area", 1, 0.45, 0.1, self.spot and 1 or 0.6)
		end
	elseif self.spot then
		Board:Mark(self.spot.x, self.spot.y, "area", 1, 0.45, 0.1, 1)
	end
	local prompt
	if not self.target and not self.spot and ability.kind ~= "self" then
		prompt = (ability.kind == "attack" or ability.kind == "charge") and (ability.kind == "attack" and "No target in reach from here. You can also attack cover to break it." or "No target in reach from here.") or HINTS[ability.kind]
	elseif self.spot and ability.kind == "attack" then -- breaking something
		local object, bonus = battle.map.tiles[self.spot.x][self.spot.y].object, (unit.bonus or 0) + 2
		prompt = object.explodes and ("The %s blows up, and hurts everyone beside it."):format(object.name:lower())
			or ("%s: sturdiness %d. Your attack never misses it, and takes off %d-%d."):format(object.name, object.hp, ability.damage[1] + bonus, ability.damage[2] + bonus)
	elseif not odds then
		prompt = ability.text
	end
	HUD:ShowTarget(ability, self.target, odds, prompt)
	HUD.target.confirm:SetEnabled(self.target ~= nil or self.spot ~= nil or ability.kind == "self")
	HUD:SetHint(HINTS[ability.kind] or "Press the button again, or Confirm.")
end

-- Shield icons on each side of a tile that offers cover. With a shooter, only the sides that count.
function Game:MarkCover(x, y, sx, sy)
	self.shields = self.shields or {}
	for _, shield in ipairs(self.shields) do shield:Hide() end
	if not x then return end
	for i, d in ipairs(Rules.DIRS) do
		local level = Rules.CoverOnSide(self.battle.map, x, y, d[1], d[2])
		local faces = not sx or (d[1] ~= 0 and (sx - x) * d[1] > 0) or (d[2] ~= 0 and (sy - y) * d[2] > 0)
		if level > 0 and faces then
			local shield = self.shields[i]
			if not shield then
				shield = self.fx:CreateTexture(nil, "ARTWORK")
				shield:SetSize(24, 24)
				self.shields[i] = shield
			end
			shield:SetTexture(ZC.MEDIA .. (level == 2 and "shield_full" or "shield_half"))
			shield:SetVertexColor(0.55, 0.85, 1)
			local at = Board.Point(x + d[1] * 0.5, y + d[2] * 0.5, self.battle.map.tiles[x][y].height, 0.7)
			shield:ClearAllPoints()
			shield:SetPoint("CENTER", Board.frame, "BOTTOMLEFT", at[1], at[2])
			shield:Show()
		end
	end
end

function Game:UpdateHover()
	local battle = self.battle
	local px, py = self:Cursor()
	if px == self.hoverX and py == self.hoverY then return end
	self.hoverX, self.hoverY = px, py
	local over = Board.frame:IsMouseOver() and not (GetMouseFoci and GetMouseFoci()[1] ~= Board.frame)
	local x, y, unit
	if over then
		x, y = Board:Pick(px, py)
		unit = x and battle:UnitAt(x, y) or nil
		if unit and not unit.visible then unit = nil end
		-- Bodies count too, unless the tile behind is a legal place to walk.
		local node = not self.ability and self.nodes and x and self.nodes[Rules.Key(x, y)]
		if not unit and not (node and node.stop) then
			unit = Units:Pick(px, py)
			if unit then x, y = unit.x, unit.y end
		end
	end
	local old = self.hover
	if old and old.x == x and old.y == y and old.unit == unit then return end
	self.hover = { x = x, y = y, unit = unit }
	self:Tooltip(unit, x, y)
	if self:Deploying() then
		local spot = x and self.zone and self.zone[Rules.Key(x, y)]
		if not x then Board:SetCursor() elseif spot then Board:SetCursor(x, y, 0.4, 1, 0.4) else Board:SetCursor(x, y, 1, 0.25, 0.2) end
		if spot then self:MarkCover(x, y) else self:MarkCover() end
		return
	end
	if not self:PlayersTurn() then Board:SetCursor() return end
	self:PointAt(x, y, unit)
	if self.ability then
		if self.ability.radius and not self.spot then self:Refresh() end
		return
	end
	self:PreviewMove(x, y)
end

-- Green: a click here does something. Red: it can't. White: selects a fighter.
function Game:PointAt(x, y, unit)
	if not x or not self.selected then Board:SetCursor() return end
	local battle, mover, ability = self.battle, self.selected, self.ability
	local good
	if ability then
		good = (unit and battle:CanTarget(mover, ability, unit)) or battle:CanTargetTile(mover, ability, x, y)
			or battle:CanShootObject(mover, ability, x, y)
	elseif unit then
		if unit.side == "player" then Board:SetCursor(x, y, 1, 1, 1) return end
		good = battle:CanTarget(mover, battle:Ability(mover, mover.basic), unit)
	else
		local node = self.nodes and self.nodes[Rules.Key(x, y)]
		good = node and node.stop and node.from
	end
	if good then Board:SetCursor(x, y, 0.4, 1, 0.4) else Board:SetCursor(x, y, 1, 0.25, 0.2) end
end

-- Path, cover and sightlines for the tile under the cursor.
function Game:PreviewMove(x, y)
	for _, cell in ipairs(Board.order) do cell.dot:Hide() end
	for _, view in pairs(Units.views) do Units:SetSight(view, nil) end
	self:MarkCover()
	local unit = self.selected
	local node = self.nodes and x and self.nodes[Rules.Key(x, y)]
	if not unit or not node or not node.stop or not node.from then return end
	for _, step in ipairs(Rules.Path(self.nodes, x, y)) do Board:Mark(step.x, step.y, "dot", 1, 1, 1, 0.9) end
	self:MarkCover(x, y)
	local basic = self.battle:Ability(unit, unit.basic)
	for _, enemy in ipairs(self.battle:Living("enemy")) do
		if enemy.visible and Rules.HasLine(self.battle.map, x, y, enemy.x, enemy.y) then
			local label = "|cffffffffIn sight|r"
			if not basic.melee and Rules.Range(x, y, enemy.x, enemy.y) <= basic.range then
				local odds = Rules.HitChance(self.battle.map, unit, enemy, basic, x, y)
				label = (odds.state == "cover" and "|cffffffff" or "|cff66ff66Flank ") .. odds.chance .. "%|r"
			end
			Units:SetSight(Units.views[enemy.id], label)
		end
	end
end

function Game:Tooltip(unit, x, y)
	local tile = x and Rules.Tile(self.battle.map, x, y)
	if not unit and not (tile and (tile.object or tile.fire or tile.ground == "lava" or self.battle:Marked(x, y) or self.battle:Pool(x, y))) then GameTooltip:Hide() return end
	GameTooltip:SetOwner(Board.frame, "ANCHOR_CURSOR")
	if unit then
		local color = Units:Color(unit)
		GameTooltip:AddLine(unit.name, color[1], color[2], color[3])
		local elite = unit.elite and Data.Elite[unit.elite]
		if elite then GameTooltip:AddLine("Elite: " .. elite.text, 1, 0.6, 0.2) end
		GameTooltip:AddLine(("Health %d/%d   Aim %d   Move %d%s"):format(
			unit.hp, unit.maxHp, unit.aim, self.battle:MoveAllowance(unit), unit.armor > 0 and "   Armor " .. unit.armor or ""), 1, 1, 1)
		if unit.traits and #unit.traits > 0 then Screens:TraitLines(unit) end
	elseif tile.object then
		GameTooltip:AddLine(tile.object.name, 1, 0.82, 0)
		GameTooltip:AddLine((tile.object.cover == 2 and "Full cover (-40 aim)" or "Half cover (-20 aim)")
			.. (tile.object.explodes and ", explosive" or ""), 1, 1, 1)
		local whole, left = Data.objects[tile.object.kind], tile.object.breaks and Data.objects[tile.object.breaks].name:lower()
		if whole then GameTooltip:AddLine(("Sturdiness %d/%d. %s"):format(tile.object.hp, whole.hp, left and "Breaks into: " .. left .. "." or "Can be destroyed."), 0.75, 0.75, 0.75) end
	end
	if tile.ground == "lava" then GameTooltip:AddLine("Lava: 2 damage to anyone here", 1, 0.45, 0.2) end
	if self.battle:Marked(x, y) then GameTooltip:AddLine(("Danger here on the enemy's turn: about %d damage"):format(self.battle.markedDamage), 1, 0.3, 0.2) end
	if self.battle:Pool(x, y) then GameTooltip:AddLine("Blood: heals enemies for 3, hurts your fighters for 1", 1, 0.3, 0.3) end
	if tile.fire then GameTooltip:AddLine("Burning: 2 damage to anyone here", 1, 0.45, 0.2) end
	GameTooltip:Show()
end

---------------------------------------------------------------- effects
function Game:Tween(seconds, step, done)
	self.tweens[#self.tweens + 1] = { time = 0, length = seconds, step = step, done = done }
end

local function take(pool, make)
	for _, item in ipairs(pool) do if not item.busy then item.busy = true item:Show() return item end end
	local item = make()
	item.busy = true
	pool[#pool + 1] = item
	return item
end

function Game:Float(view, message, r, g, b, big)
	if not view.visible then return end
	local at = Units:Head(view)
	local label = take(self.texts, function() return self.fx:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge") end)
	label:SetText(message)
	label:SetTextColor(r, g, b)
	-- Numbers in quick succession stack instead of overlapping.
	local lift = (view.floating or 0) * 24
	view.floating = (view.floating or 0) + 1
	label.age = 0
	self.floats = self.floats or {}
	self.floats[#self.floats + 1] = { label = label, view = view, x = at[1], y = at[2] + 16 + lift, age = 0, scale = big and 1.35 or 1 }
end

function Game:AnimateFloats(elapsed)
	for i = #(self.floats or {}), 1, -1 do
		local f = self.floats[i]
		f.age = f.age + elapsed
		f.label:ClearAllPoints()
		f.label:SetPoint("CENTER", Board.frame, "BOTTOMLEFT", f.x, f.y + f.age * 26)
		f.label:SetAlpha(math.max(0, math.min(1, 2.4 - f.age * 1.8)))
		if f.age > 1.35 then
			f.label:Hide()
			f.label.busy = nil
			f.view.floating = math.max(0, (f.view.floating or 1) - 1)
			table.remove(self.floats, i)
		end
	end
end

function Game:Spark(name, color, blend)
	local spark = take(self.sparks, function() return self.fx:CreateTexture(nil, "ARTWORK") end)
	spark:SetTexture(name)
	spark:SetBlendMode(blend or "ADD")
	spark:SetVertexColor(color[1], color[2], color[3])
	spark:SetRotation(0)
	spark:SetAlpha(1)
	return spark
end

local function release(spark) spark:Hide() spark.busy = nil end

local function put(spark, x, y, size)
	spark:ClearAllPoints()
	spark:SetPoint("CENTER", Board.frame, "BOTTOMLEFT", x, y)
	spark:SetSize(size, size)
end

function Game:Flash(x, y, color, size, seconds)
	local at = Board.Point(x, y, self.battle.map.tiles[x][y].height, 0.8)
	local spark = self:Spark(ZC.MEDIA .. "glow", color)
	self:Tween(seconds or 0.4, function(t)
		put(spark, at[1], at[2], size * Camera.zoom * (0.4 + 0.6 * t))
		spark:SetAlpha(1 - t * t)
	end, function() release(spark) end)
end

function Game:Shoot(event, seconds)
	local ability = event.ability
	local from = Board.Point(event.x, event.y, self.battle.map.tiles[event.x][event.y].height, 1.4)
	local to = Board.Point(event.tx, event.ty, self.battle.map.tiles[event.tx][event.ty].height, 1.1)
	if not event.hit then to[1], to[2] = to[1] + (to[1] - from[1]) * 0.15 + 20, to[2] + (to[2] - from[2]) * 0.15 + 14 end
	local color, spark, size = BOLTS[ability.bolt], nil, 34
	if color then
		spark = self:Spark(ZC.MEDIA .. "glow", color)
		size = 46
	elseif ability.bolt == "axe" or ability.bolt == "stone" then
		spark = self:Spark("Interface\\Icons\\" .. ability.icon, { 1, 1, 1 }, "BLEND")
		size = 24
	else
		spark = self:Spark(ZC.MEDIA .. "arrow", { 1, 1, 1 }, "BLEND")
	end
	local angle = math.atan2(to[2] - from[2], to[1] - from[1])
	self:Tween(seconds, function(t)
		put(spark, from[1] + (to[1] - from[1]) * t, from[2] + (to[2] - from[2]) * t + math.sin(t * math.pi) * 14, size * Camera.zoom)
		if not color then spark:SetRotation((ability.bolt == "axe" or ability.bolt == "stone") and -t * 14 or angle) end
	end, function() release(spark) end)
end

---------------------------------------------------------------- event playback
-- Each handler starts its visuals and returns how long to hold the next event.
local play = {}

function play.log(_, e) HUD:Log(e.text, e.color) end

function play.turn(game, e)
	HUD:SetTurn(e.side, e.round)
	game.selected = nil
	sound(e.side == "player" and "IG_QUEST_LIST_OPEN" or "RAID_WARNING")
	for _, view in pairs(Units.views) do Units:UpdatePlate(view) end
	return 0.5
end

function play.sight(_, e)
	local view = Units.views[e.unit.id]
	if view.dead then return end
	view.visible = e.visible
	view.x, view.y = e.x, e.y
	view.height = Units.map.tiles[e.x][e.y].height
	Units:Place(view)
end

function play.place(game, e)
	local view = Units.views[e.unit.id]
	view.x, view.y, view.height = e.x, e.y, Units.map.tiles[e.x][e.y].height
	Units:Place(view)
	game:Flash(e.x, e.y, { 0.4, 1, 0.5 }, 110, 0.35)
	return 0.05
end

-- Something huge takes off or lands.
function play.fly(game, e)
	local view = Units.views[e.unit.id]
	local x, y, h, lift = view.x, view.y, view.height, view.lift
	local toH, toLift = Units.map.tiles[e.x][e.y].height, e.up and Units.LIFT or 0
	game:LookAt(e.x, e.y)
	sound("RAID_WARNING")
	Units:UpdatePlate(view)
	game:Tween(1.1, function(t)
		view.x, view.y, view.height, view.lift = x + (e.x - x) * t, y + (e.y - y) * t, h + (toH - h) * t, lift + (toLift - lift) * t
		Units:Place(view)
	end)
	return 1.3
end

-- A charge straight across the board.
function play.rush(game, e)
	local view = Units.views[e.unit.id]
	local from, to = Units.map.tiles[e.fromX][e.fromY].height, Units.map.tiles[e.x][e.y].height
	Units:Face(view, e.x, e.y)
	Units:Play(view, ANIM.run)
	game:LookAt(e.x, e.y)
	local seconds = 0.2 + 0.07 * Rules.Distance(e.fromX, e.fromY, e.x, e.y)
	game:Tween(seconds, function(t)
		view.x, view.y, view.height = e.fromX + (e.x - e.fromX) * t, e.fromY + (e.y - e.fromY) * t, from + (to - from) * t
		Units:Place(view)
	end, function() Units:Play(view, ANIM.stand) end)
	return seconds + 0.2
end

function play.erupt(game, e)
	local first = e.tiles[math.ceil(#e.tiles / 2)]
	if first then game:LookAt(first.x, first.y) end
	for i, spot in ipairs(e.tiles) do if i % 2 == 1 then game:Flash(spot.x, spot.y, BOLTS[e.bolt] or { 0.75, 0.62, 0.45 }, 150, 0.9) end end
	sound("RAID_WARNING")
	return 0.9
end

-- Reinforcements come over the edge of the map: show where.
function play.wave(game, e)
	game:LookAt(e.x, e.y, true)
	game:Flash(e.x, e.y, { 1, 0.3, 0.2 }, 260, 1.1)
	sound("RAID_WARNING")
	return 1
end

function play.alert(game, e)
	local view = Units.views[e.unit.id]
	game:LookAt(e.x, e.y)
	game:Float(view, "!", 1, 0.3, 0.2, true)
	Units:PlayOnce(view, ANIM.roar, 1.2)
	sound("RAID_WARNING")
	return 0.9
end

function play.step(game, e)
	local view = Units.views[e.unit.id]
	local a, b = Units.map.tiles[e.fromX][e.fromY].height, Units.map.tiles[e.x][e.y].height
	if not e.visible then
		view.x, view.y, view.height, view.visible = e.x, e.y, b, false
		Units:Place(view)
		return
	end
	view.visible = true
	game:LookAt(e.x, e.y)
	view.x, view.y = e.fromX, e.fromY
	Units:Face(view, e.x, e.y)
	if view.animation ~= ANIM.run then Units:Play(view, ANIM.run) end
	view.restIn = nil
	view.nearLevel = math.max(Board:Level(e.fromX, e.fromY), Board:Level(e.x, e.y))
	local seconds = 0.26 * Rules.Distance(e.fromX, e.fromY, e.x, e.y)
	game:Tween(seconds, function(t)
		view.x, view.y = e.fromX + (e.x - e.fromX) * t, e.fromY + (e.y - e.fromY) * t
		view.height = a + (b - a) * (a == b and t or math.max(0, math.min(1, t * 3 - 1)))
		Units:Place(view)
	end, function()
		view.nearLevel = nil
		view.visible = e.after
		Units:Place(view)
	end)
	return seconds
end

function play.stop(_, e)
	local view = Units.views[e.unit.id]
	if not view.dead and view.animation == ANIM.run then Units:Play(view, ANIM.stand) end
end

function play.attack(game, e)
	local view = Units.views[e.unit.id]
	Units:Face(view, e.tx, e.ty)
	game:LookAt(e.tx, e.ty)
	if e.target then
		local target = Units.views[e.target.id]
		if e.reaction then game:Float(view, "Reaction!", 0.5, 0.8, 1) end
		if not e.target.dead then Units:Face(target, e.x, e.y) end
	end
	Units:PlayOnce(view, ANIM[e.ability.anim] or ANIM.unarmed, 1.1)
	if not e.ability.bolt then return 0.5 end
	game.pending = { at = 0.4, event = e }
	return 0.4 + 0.1 + 0.045 * Rules.Distance(e.x, e.y, e.tx, e.ty)
end

function play.summon(game, e)
	local view = Units:Add(e.unit)
	Units:Place(view)
	if not e.unit.visible then return end
	game:LookAt(e.x, e.y)
	game:Flash(e.x, e.y, { 0.7, 0.5, 1 }, 200, 0.7)
	HUD:UpdateSquad(game.battle, game.selected)
	return 0.6
end

-- One link of a chain, from target to target.
function play.arc(game, e)
	game:Shoot(e, 0.22)
	return 0.24
end

function play.flash(game, e)
	game:Flash(e.x, e.y, BOLTS[e.ability.bolt] or BOLTS.holy, 130, 0.5)
	return 0.15
end

function play.cast(game, e)
	local view = Units.views[e.unit.id]
	Units:Face(view, e.tx, e.ty)
	Units:PlayOnce(view, ANIM[e.ability.anim] or ANIM.cast, 1.2)
	if e.visible and e.ability.bolt then
		game:Flash(e.tx, e.ty, BOLTS[e.ability.bolt] or BOLTS.holy, 130, 0.7)
	end
	return 0.6
end

play["self"] = function(game, e)
	local view = Units.views[e.unit.id]
	game:Float(view, e.text, 0.5, 0.85, 1)
	if e.ability.anim then Units:PlayOnce(view, ANIM[e.ability.anim], 1.4) end
	Units:UpdatePlate(view)
	return 0.5
end

function play.status(game, e)
	local view = Units.views[e.unit.id]
	if view.rest and not e.unit.status.bound and not view.dead then view.rest = nil Units:Play(view, ANIM.stand) end
	if view.visible then game:Float(view, e.text, 1, 0.8, 0.3) end
	Units:UpdatePlate(view)
	return 0.3
end

function play.miss(game, e)
	game:Float(Units.views[e.unit.id], "Miss", 0.85, 0.85, 0.85)
	return 0.6
end

function play.damage(game, e)
	local view = Units.views[e.unit.id]
	view.hp, view.absorb = e.hp, e.absorb
	Units:UpdatePlate(view)
	HUD:UpdateSquad(game.battle, game.selected)
	if not view.visible then return end
	if e.absorbed > 0 then game:Float(view, "(" .. e.absorbed .. " absorbed)", 1, 1, 0.7) end
	if e.amount > 0 then
		game:Float(view, "-" .. e.amount .. (e.crit and " Crit!" or ""), 1, e.crit and 0.75 or 0.25, 0.1, e.crit)
	end
	if e.hp > 0 then Units:PlayOnce(view, ANIM.wound, 0.7) end
	return 0.55
end

function play.heal(game, e)
	local view = Units.views[e.unit.id]
	view.hp = e.hp
	Units:UpdatePlate(view)
	game:Float(view, "+" .. e.amount, 0.35, 1, 0.35)
	return 0.5
end

function play.shield(game, e)
	local view = Units.views[e.unit.id]
	view.absorb = e.absorb
	Units:UpdatePlate(view)
	game:Flash(math.floor(view.x + .5), math.floor(view.y + .5), BOLTS.holy, 120)
	return 0.4
end

function play.death(_, e)
	local view = Units.views[e.unit.id]
	view.dead = true
	Units:Play(view, ANIM.death)
	view.restIn = 2
	Units:Place(view)
	if not view.visible then return end
	return 0.9
end

function play.object(game, e)
	if e.hit then
		game:Flash(e.x, e.y, { 0.8, 0.7, 0.5 }, 60, 0.25)
		Board:SetWear(e.x, e.y, e.wear)
		return 0.1
	end
	Board:SetObject(e.x, e.y, e.built)
	game:Flash(e.x, e.y, { 0.9, 0.75, 0.5 }, 110, 0.4)
	game:UpdateFading()
	return 0.15
end

function play.explosion(game, e)
	game:Flash(e.x, e.y, { 1, 0.5, 0.12 }, 340, 0.6)
	game:Flash(e.x, e.y, { 1, 0.9, 0.6 }, 190, 0.35)
	return 0.3
end

function play.fire(_, e) Board:SetFire(e.x, e.y, e.on) end
function play.trap(_, e) Board:SetTrap(e.x, e.y, e.on) return 0.2 end

function play.blink(game, e)
	local view = Units.views[e.unit.id]
	game:Flash(e.x, e.y, { 0.6, 0.5, 1 }, 150)
	view.x, view.y, view.height = e.tx, e.ty, Units.map.tiles[e.tx][e.ty].height
	game:Flash(e.tx, e.ty, { 0.6, 0.5, 1 }, 150)
	Units:Place(view)
	return 0.5
end

function play.over(game, e)
	if e.result == "victory" then
		for _, view in pairs(Units.views) do
			if view.unit.side == "player" and not view.dead then Units:PlayOnce(view, ANIM.cheer, 3) end
		end
		sound("IG_QUEST_LIST_COMPLETE")
	end
	return 1.5
end

function Game:UpdateFading()
	local shown = {}
	for _, view in pairs(Units.views) do
		if view.visible and not view.dead then shown[#shown + 1] = { x = math.floor(view.x + .5), y = math.floor(view.y + .5) } end
	end
	Board:Reveal(shown)
end

-- Called whenever the queue runs dry.
function Game:Settle()
	local battle = self.battle
	battle.events, self.index = {}, 1
	self:UpdateFading()
	HUD:SetSupport(battle)
	if battle.over then
		self:Refresh()
		if not self.reported then
			self.reported = true
			self.report = self.campaignBattle and self.campaign:Finish(battle) or nil
			self:Credit()
			local record = ZC.db.record
			record[battle.over] = (record[battle.over] or 0) + 1
		end
		HUD:ShowResult(battle, self.report)
		return
	end
	if battle.side == "enemy" then
		battle:StepEnemy()
		if #battle.events == 0 then self.settled = false end
		return
	end
	local unit = self.selected
	if not unit or unit.dead or unit.ap <= 0 then
		if not self:SelectNext() then
			battle:EndSide()
			return
		end
	end
	self.hover = nil
	self.hoverX = nil
	self:Refresh()
	self:MarkCover()
end

function Game:Update(elapsed)
	elapsed = math.min(elapsed, 0.1)
	Wardrobe:Update(elapsed)
	if Wardrobe.changed then
		Wardrobe.changed = nil
		if self.mode == "camp" then Screens:Refresh() elseif self.campaignBattle then Units:Redress() end
	end
	if self.mode == "camp" then Screens:Update(elapsed) return end
	if not self.battle then return end
	if self.recheck then
		self.recheck = self.recheck - elapsed
		if self.recheck <= 0 then
			self.recheck = nil
			Camera:Calibrate(Units.probe)
			Camera:Fit()
			self:Reproject()
		end
	end
	self:Glide(elapsed)
	Board:Animate(elapsed)
	Units:Animate(elapsed)
	self:AnimateFloats(elapsed)
	for i = #self.tweens, 1, -1 do
		local tween = self.tweens[i]
		tween.time = tween.time + elapsed
		tween.step(math.min(1, tween.time / tween.length))
		if tween.time >= tween.length then
			table.remove(self.tweens, i)
			if tween.done then tween.done() end
		end
	end
	if self.pending then
		self.pending.at = self.pending.at - elapsed
		if self.pending.at <= 0 then
			local event = self.pending.event
			self.pending = nil
			self:Shoot(event, 0.1 + 0.045 * Rules.Distance(event.x, event.y, event.tx, event.ty))
		end
	end
	self.wait = self.wait - elapsed
	local played = false
	while self.wait <= 0 and self.index <= #self.battle.events do
		if not played then
			Board:SetCursor()
			Board:ClearMarks()
			Board:ClearRings()
			self:MarkCover()
			HUD:UpdateActions(self.battle, self.selected, nil, true)
			played = true
		end
		local event = self.battle.events[self.index]
		self.index = self.index + 1
		self.settled = false
		self.wait = play[event.type](self, event) or 0
	end
	if not self.settled and not self:Busy() then
		self.settled = true
		self:Settle()
	end
	self:Drag()
	if not (self.press and self.press.dragged) then self:UpdateHover() end
end

---------------------------------------------------------------- startup
function ZeppelinCommand_Toggle() Game:Toggle() end

SLASH_ZEPPELINCOMMAND1 = "/zc"
SLASH_ZEPPELINCOMMAND2 = "/zeppelin"
SlashCmdList.ZEPPELINCOMMAND = function(input)
	local command, value = (input or ""):lower():match("^(%S*)%s*(.-)$")
	if command == "" then
		Game:Toggle()
	elseif command == "skirmish" then
		Game:Open()
		if Game.campaign and Game.campaign.data.mission then
			say("finish the current battle first.")
		elseif Game.mode and not Screens.flight then
			Game:NewBattle(value ~= "" and value or nil)
		end
	elseif command == "camp" then
		if Game.mode == "battle" and not Game.campaignBattle then Game:ShowCamp() end
		Game:Open()
	elseif command == "scale" and tonumber(value) then
		ZC.db.scale = math.max(0.5, math.min(1.6, tonumber(value)))
		if Game.window then
			Game.window:SetScale(ZC.db.scale)
			if Game.battle then Game.recheck = 0.1 end
			Screens.recheck = 0.1
		end
	elseif command == "tokens" then
		ZC.db.tokens = not ZC.db.tokens
		say("portrait tokens " .. (ZC.db.tokens and "on" or "off") .. ".")
		if Game.battle or Units.peaceful then Units:Layout() end
	elseif command == "sound" then
		ZC.db.mute = not ZC.db.mute
		say("sound " .. (ZC.db.mute and "off" or "on") .. ".")
	elseif command == "debug" then
		say("camera " .. Camera.status)
		print(("map art %s, guild members read %d, guildies' gear remembered %d"):format(tostring(Screens.atlas), #Guild.members, Wardrobe:Count()))
		for name, body in pairs(Wardrobe.bodies) do
			print(("%s: %s, sex %s, dressed %s"):format(name, body.kind, tostring(body.person.sex), tostring(body.finished)))
		end
		print(Camera.raw or "no projection data")
		local scene = Units.probe
		if scene and scene.GetLightType then
			print(("light type %s, visible %s, ambient %.2f, diffuse %.2f, side %d"):format(tostring(scene:GetLightType()),
				tostring(scene:IsLightVisible()), (scene:GetLightAmbientColor()), (scene:GetLightDiffuseColor()), Camera.side))
		end
		print("client " .. table.concat({ GetBuildInfo() }, " "))
		for _, view in pairs(Units.views or {}) do
			print(("%s: display %s, accepted %s, loaded %s"):format(
				view.unit.name, tostring(view.unit.display), tostring(view.accepted), tostring(view.loaded)))
		end
	else
		say("/zc opens the game. Also: skirmish (a one-off fight; try skirmish ogres, rescue, hakkar, onyxia, thaurissan or gordok; a zone and a place from 1 to 5: skirmish feralas 3; add affixes: skirmish ogres bursting quaking), camp (back from a skirmish), scale 0.9, tokens, sound, debug.")
	end
end

local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("PLAYER_REGEN_DISABLED")
events:RegisterEvent("PLAYER_LOGOUT")
events:RegisterEvent("GUILD_ROSTER_UPDATE")
events:SetScript("OnEvent", function(_, event, name)
	if event == "ADDON_LOADED" and name == ADDON then
		ZeppelinCommandDB = ZeppelinCommandDB or {}
		ZC.db = ZeppelinCommandDB
		ZC.db.record, ZC.db.clears = ZC.db.record or {}, ZC.db.clears or {}
		ZeppelinCommandCharDB = ZeppelinCommandCharDB or {}
		ZC.char = ZeppelinCommandCharDB
	elseif event == "PLAYER_LOGOUT" then
		Game:Pack()
	elseif event == "GUILD_ROSTER_UPDATE" then
		-- Guild news can arrive in bursts; only read it while the list is on screen.
		if Game.mode == "camp" and Game.window:IsShown() and Screens.page ~= "map" and not InCombatLockdown() then
			Guild:Scan()
			Screens:Refresh()
		end
	elseif event == "PLAYER_REGEN_DISABLED" and Game.window and Game.window:IsShown() then
		Game.window:Hide()
		say("you're in combat, so the battle is paused. /zc picks it up again.")
	end
end)
