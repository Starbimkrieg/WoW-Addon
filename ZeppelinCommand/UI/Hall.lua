-- The home screen: the crew at ease in a guild hall that fills up as it is built, and what to build next.
-- Also the choices made on the world map before a flight: totem, blessing and Soulstone.
local _, ZC = ...
local Data, Campaign, HUD, Screens = ZC.Data, ZC.Campaign, ZC.HUD, ZC.Screens
local Board, Camera, Units = ZC.Board, ZC.Camera, ZC.Units

local GOLD, GREY = { 1, 0.82, 0 }, { 0.6, 0.6, 0.6 }
local PANEL = 440
local WIDE, DEEP = 10, 9
local ANIM = Units.ANIM

-- What stands where once it is built: { x, y, prop, level needed }.
local FURNITURE = {
	infirmary = { { 1, 8, "bed", 1 }, { 2, 8, "bed", 1 }, { 3, 8, "bed", 2 } },
	treasury = { { 9, 8, "chest", 1 }, { 8, 8, "chest", 2 } },
	lodge = { { 9, 1, "crate", 1 }, { 8, 1, "crate", 2 } },
	forge = { { 9, 4, "anvil", 1 } },
	tavern = { { 9, 6, "barrel", 1 }, { 9, 7, "barrel", 2 } },
	dock = { { 9, 2, "keg", 1 } },
	scrying = { { 1, 6, "orb", 1 } },
	blessings = { { 7, 8, "soulwell", 1 } },
	warroom = { { 7, 2, "wartable", 1 } },
}
-- Places for the crew: { x, y, look at x, y, pose }. The first is yours.
local SPOTS = {
	{ 4, 3, 2, 1 }, { 5, 6, 5, 5, "sit" }, { 6, 4, 5, 5, "sit" }, { 3, 5, 5, 5, "sit" }, { 7, 6, 7, 5 }, { 7, 4, 7, 5 },
	{ 2, 3, 3, 2 }, { 3, 2, 2, 3 }, { 6, 1, 7, 2 }, { 8, 5, 9, 5 }, { 3, 7, 5, 5 }, { 1, 4, 3, 5, "sit" },
}
local BEDSIDE = { { 2, 7 }, { 1, 7 }, { 4, 7 }, { 4, 8 }, { 6, 7 }, { 1, 5 }, { 2, 6 }, { 2, 5 }, { 1, 3 }, { 1, 2 }, { 2, 1 }, { 5, 1 } }
local CHATTER = { ANIM.talk, ANIM.talk, ANIM.laugh, ANIM.flex, ANIM.point }

---------------------------------------------------------------- the room
function Screens:HallMap()
	local campaign = self.campaign
	local map = { width = WIDE, height = DEEP, tiles = {} }
	for x = 1, WIDE do
		map.tiles[x] = {}
		for y = 1, DEEP do
			local tile = { height = 0, ground = "planks" }
			if x == WIDE or y == DEEP then
				local banner = y == DEEP and (x == 4 or x == 9)
				tile.object = { kind = banner and "banner_" .. campaign.data.faction:lower() or "wall" }
			end
			map.tiles[x][y] = tile
		end
	end
	map.tiles[5][5].ground, map.tiles[5][5].fire = "stone", 1
	for id, props in pairs(FURNITURE) do
		for _, prop in ipairs(props) do
			if campaign:Level(id) >= prop[4] then map.tiles[prop[1]][prop[2]].object = { kind = prop[3] } end
		end
	end
	return map
end

-- Everyone gets a place; the wounded lie down near the beds.
function Screens:HallCrew()
	local units, hurt, free = {}, 0, 2
	for i, fighter in ipairs(self.campaign.data.roster) do
		local spot, pose
		if fighter.recovering > 0 then
			hurt = hurt + 1
			spot, pose = { BEDSIDE[hurt][1], BEDSIDE[hurt][2], 5, 5 }, "sleep"
		elseif fighter.isPlayer then
			spot = SPOTS[1]
		else
			spot = SPOTS[free]
			free = free + 1
		end
		if not spot then spot = BEDSIDE[#BEDSIDE - hurt] end
		pose = pose or spot[5]
		units[i] = { id = i, side = "player", class = Data.fighters[fighter.class].class, name = fighter.name, fighter = fighter.id, isPlayer = fighter.isPlayer,
			display = self.game:Look(fighter), x = spot[1], y = spot[2], hp = 1, maxHp = 1, absorb = 0, visible = true, status = {},
			pose = pose, person = fighter, yaw = math.atan2((spot[4] or 1) - spot[2], (spot[3] or 1) - spot[1]) }
	end
	return units
end

function Screens:AimHall()
	Camera.zoom = 1
	Camera:Calibrate(Units.probe)
	Camera:Fit()
	Camera.distance = Camera.distance * 1.17
	-- Slide the room to the left of the panel, and down into the free space.
	local aside, down = PANEL / 2 * Camera.distance / Camera.kx, 34 * Camera.distance / Camera.ky
	local slide = { x = Camera.right[1] * aside + Camera.forwardX * down, y = Camera.right[2] * aside + Camera.forwardY * down }
	Camera.focus.x, Camera.focus.y = Camera.focus.x + slide.x, Camera.focus.y + slide.y
	Camera.home, Camera.slide = { x = Camera.focus.x, y = Camera.focus.y }, slide
	Camera:Update()
end

function Screens:EnterHall()
	local campaign = self.campaign
	local parts = { campaign.data.totem or "" }
	for _, building in ipairs(Data.hall) do parts[#parts + 1] = building.id .. campaign:Level(building.id) end
	for _, fighter in ipairs(campaign.data.roster) do parts[#parts + 1] = fighter.id .. (fighter.recovering > 0 and "hurt" or "") end
	local key = table.concat(parts, " ")
	if self.hallKey == key then Units:Redress() return end
	self.hallKey = key
	if self.preview then self.preview.shown = nil end -- it shows the same bodies
	self.back:Hide()
	Board.frame:Show()
	local map = self:HallMap()
	Camera.turn, Camera.zoom = 0, 1
	Camera:Init(Board.frame, map)
	Units:Init()
	self:AimHall()
	self.recheck = 0.3
	Board:Load({ map = map, biome = "forest" })
	local keep = {}
	for _, fighter in ipairs(campaign.data.roster) do keep[fighter.name] = true end
	ZC.Wardrobe:Trim(keep)
	Units:Load({ map = map, units = self:HallCrew(), peaceful = true })
	-- The totem circle: every totem the guild has, the chosen one the tallest.
	local totems, chosen = campaign:Totems(), campaign:Totem()
	for i, totem in ipairs(totems) do
		Units:AddProp({ display = totem.display, x = 5.3 + (i - (#totems + 1) / 2) * 0.62, y = 8 + (totem == chosen and -0.25 or 0.1), tall = totem == chosen and 2.1 or 1.3,
			yaw = -math.pi / 2, art = "totem" })
	end
	for _, view in pairs(Units.views) do
		view.yaw, view.rest = view.unit.yaw, ANIM[view.unit.pose] or ANIM.stand
		Units:Play(view, view.rest)
		Units:Place(view)
	end
	self.chatter = 2
	self:PlaceNames()
end

function Screens:LeaveHall()
	if not self.hallKey then return end
	self.hallKey, self.recheck, self.pointed = nil, nil, nil
	self.game.press, Camera.slide = nil, nil
	Units:Clear()
	Units.peaceful = nil
	Board:SetCursor()
	Board.frame:Hide()
	self.back:Show()
	GameTooltip:Hide()
end

function Screens:PlaceNames()
	local i = 0
	for _, view in pairs(Units.views) do
		i = i + 1
		local label = self.names[i]
		local fighter = view.unit.person
		local head = Board.Point(view.x, view.y, view.height, view.unit.pose == "sleep" and 0.9 or view.unit.pose == "sit" and 1.7 or 2.4)
		label:ClearAllPoints()
		label:SetPoint("BOTTOM", self.hallPage, "BOTTOMLEFT", head[1], head[2])
		local points = self.campaign:Points(fighter)
		label:SetText(fighter.name .. (fighter.recovering > 0 and ("\n|cffff8866hurt, %dd|r"):format(fighter.recovering)
			or points > 0 and ("\n|cff66ff66+%d %s|r"):format(points, points == 1 and "point" or "points") or ""))
		label:SetTextColor(unpack(Units:Color(view.unit)))
		-- Nobody's name hangs outside the room's part of the window.
		local w, h = self.hallPage:GetSize()
		label:SetShown(head[1] > 30 and head[1] < w - PANEL - 20 and head[2] > 20 and head[2] < h - 50)
	end
	for extra = i + 1, #self.names do self.names[extra]:Hide() end
end

---------------------------------------------------------------- the page
function Screens:CreateHall(root)
	local page = CreateFrame("Frame", nil, root)
	page:EnableMouse(true)
	page:SetAllPoints()
	page:SetFrameLevel(root:GetFrameLevel() + 1)
	self.hallPage = page
	page:EnableMouseWheel(true)
	page:SetScript("OnMouseWheel", function(_, delta) self.game:Zoom(delta) end)
	page:SetScript("OnMouseDown", function(_, which) self.game:MouseDown(which) end)
	page:SetScript("OnMouseUp", function(_, which)
		local press = self.game.press
		self.game.press = nil
		if press and not press.dragged and which == "LeftButton" and self.pointed then self:Open("roster", self.pointed) end
	end)
	self.names = {}
	for i = 1, Campaign.ROSTER_MAX do self.names[i] = HUD.Text(page, "GameFontNormalSmall", nil, "CENTER") end

	local panel = HUD.Panel(page, PANEL, 632, 0.9)
	panel:SetPoint("TOPRIGHT", -12, -48)
	panel.title = HUD.Text(panel, "GameFontNormal", GOLD)
	panel.title:SetPoint("TOPLEFT", 16, -14)
	panel.title:SetText("Build up the guild hall")
	panel.rows = {}
	for i, building in ipairs(Data.hall) do
		local row = Screens.IconRow(panel, PANEL - 24, 51, function() end)
		row:SetPoint("TOPLEFT", 12, -36 - (i - 1) * 53.5)
		row.building = building
		row.name:ClearAllPoints()
		row.name:SetPoint("TOPLEFT", 56, -6)
		row.text:ClearAllPoints()
		row.text:SetPoint("TOPLEFT", 56, -21)
		row.text:SetWidth(262)
		row.icon:SetTexture(Screens.Icons .. building.icon)
		row.buy = HUD.Button(row, "", 82, function()
			self.campaign:Build(building.id)
			self:Refresh()
		end)
		row.buy:SetPoint("RIGHT", -8, 0)
		row.side:SetTextColor(0.5, 1, 0.5)
		panel.rows[i] = row
	end
	self.hallPanel = panel

	local x = 16
	page.doors = {}
	for _, door in ipairs({ { "roster", "Crew", 130 }, { "workshop", "Workshop", 110 }, { "memorial", "Memorial", 110 } }) do
		local button = HUD.Button(page, door[2], door[3], function() self:Open(door[1]) end)
		button:SetPoint("BOTTOMLEFT", x, 16)
		button:SetHeight(32)
		x = x + door[3] + 8
		page.doors[door[1]] = button
	end
	page.hint = HUD.Text(page, "GameFontHighlightSmall", GREY)
	page.hint:SetPoint("BOTTOMLEFT", 20, 54)
	page.hint:SetText("Click a fighter for talents and gear. Drag to move, wheel to zoom.")
	page:Hide()
end

function Screens:RefreshHall()
	local campaign = self.campaign
	for _, row in ipairs(self.hallPanel.rows) do
		local building = row.building
		local level, cost, text = campaign:Level(building.id), campaign:NextLevel(building.id)
		row.name:SetText(building.name .. (#building.levels > 1 and ("  |cffaaaaaa%d / %d|r"):format(level, #building.levels) or ""))
		row.text:SetText(text or building.levels[level][2])
		row.text:SetTextColor(unpack(cost and { 1, 1, 1 } or { 0.6, 0.9, 0.6 }))
		row.back:SetColorTexture(0.1, level > 0 and 0.2 or 0.1, 0.1, 0.5)
		row.icon:SetDesaturated(level == 0)
		row.buy:SetShown(cost ~= nil)
		row.buy:SetText((cost or 0) .. " gold")
		row.side:SetText(cost and "" or "Built")
		row.buy:SetEnabled(campaign:CanBuild(building.id) and true or false)
	end
	self.hallPage.doors.roster:SetText(self.points > 0 and ("Crew (+%d)"):format(self.points) or "Crew")
	self:EnterHall()
	self:PlaceNames()
end

function Screens:UpdateHall(elapsed)
	if not self.hallKey then return end
	if self.recheck then
		self.recheck = self.recheck - elapsed
		if self.recheck <= 0 then
			self.recheck = nil
			self:AimHall()
			Board:Layout()
			Units:Layout()
			self:PlaceNames()
		end
	end
	self.game:Drag()
	Board:Animate(elapsed)
	Units:Animate(elapsed)
	-- Somebody says something now and then.
	self.chatter = self.chatter - elapsed
	if self.chatter <= 0 then
		self.chatter = 3 + math.random() * 4
		local standing = {}
		for _, view in pairs(Units.views) do if not view.unit.pose and view.loaded then standing[#standing + 1] = view end end
		if #standing > 0 then Units:PlayOnce(standing[math.random(#standing)], CHATTER[math.random(#CHATTER)], 2.2) end
	end
	-- The fighter under the mouse.
	local unit
	if self.hallPage:IsMouseOver() and not self.hallPanel:IsMouseOver() then
		local px, py = self.game:Cursor()
		unit = Units:Pick(px, py)
		if not unit then
			local x, y = Board:Pick(px, py)
			for _, view in pairs(Units.views) do if view.x == x and view.y == y then unit = view.unit end end
		end
	end
	local fighter = unit and unit.person
	if fighter == self.pointed then return end
	self.pointed = fighter
	if not fighter then Board:SetCursor() GameTooltip:Hide() return end
	Board:SetCursor(unit.x, unit.y, 1, 0.82, 0.2)
	local hp, aim, level = Campaign.Strength(fighter)
	GameTooltip:SetOwner(self.hallPage, "ANCHOR_CURSOR")
	GameTooltip:AddLine(Campaign.Called(fighter), unpack(Units:Color(unit)))
	GameTooltip:AddLine(("Level %d %s"):format(level, Data.fighters[fighter.class].title), 1, 1, 1)
	GameTooltip:AddLine(("Health %d, aim %d"):format(hp, aim), 1, 1, 1)
	GameTooltip:AddLine(("%d missions, %d kills"):format(fighter.missions, fighter.kills), 0.7, 0.7, 0.7)
	if fighter.traits and #fighter.traits > 0 then self:TraitLines(fighter) end
	if fighter.recovering > 0 then GameTooltip:AddLine(("Recovers in %d days"):format(fighter.recovering), 1, 0.5, 0.4) end
	GameTooltip:Show()
end

---------------------------------------------------------------- totem, blessing and Soulstone
local function classColor(class)
	local color = RAID_CLASS_COLORS and RAID_CLASS_COLORS[class:upper()]
	return color and { color.r, color.g, color.b } or { 1, 1, 1 }
end

local CHOICES = {
	{ id = "totem", title = "Totem", icon = "Spell_Nature_StoneSkinTotem", locked = "Build the Totem Circle to bring a totem.",
		open = function(c) return c:Level("totems") > 0 end,
		now = function(c) local t = c:Totem() return t and { name = t.name:match("^%a+"), icon = t.icon } end,
		list = function(c)
			local out = {}
			for _, t in ipairs(c:Totems()) do out[#out + 1] = { name = t.name, text = t.text, icon = t.icon, value = t.id } end
			return out
		end },
	{ id = "blessing", title = "Blessing", icon = "Spell_Holy_PrayerOfFortitude", locked = "Build the Hall of Blessings for a class blessing.",
		open = function(c) return c:Level("blessings") > 0 end,
		now = function(c, squad) return c:Blessing(squad) end,
		list = function(c, squad)
			local out = {}
			for _, b in ipairs(c:Blessings(squad)) do out[#out + 1] = { name = b.name, text = b.text, icon = b.icon, value = b.class, color = classColor(b.class) } end
			return out
		end },
	-- Only there while the warlock's blessing is the one chosen.
	{ id = "soulstone", title = "Soulstone", icon = "Spell_Shadow_SoulGem", locked = "",
		open = function() return true end,
		now = function(c, squad)
			local f = c:Soulstone(squad)
			return f and { name = f.name }
		end,
		list = function(c, squad)
			local out = {}
			if not c:Soulstone(squad) then return out end
			for _, id in ipairs(squad) do
				local f = c:Fighter(id)
				out[#out + 1] = { name = f.name, text = "Survives one deadly blow.", icon = "Spell_Shadow_SoulGem", value = id, color = classColor(f.class) }
			end
			return out
		end },
}

function Screens:CreateChoices(side)
	self.choices = {}
	for i, choice in ipairs(CHOICES) do
		local button = CreateFrame("Button", nil, side)
		button:SetSize(90, 40)
		button:SetPoint("TOPLEFT", 12 + (i - 1) * 93, -502)
		button.back = button:CreateTexture(nil, "BACKGROUND")
		button.back:SetAllPoints()
		button.back:SetColorTexture(0.1, 0.1, 0.1, 0.6)
		button.icon = button:CreateTexture(nil, "ARTWORK")
		button.icon:SetSize(28, 28)
		button.icon:SetPoint("LEFT", 4, 0)
		button.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
		button.title = HUD.Text(button, "GameFontNormalSmall", GOLD)
		button.title:SetPoint("TOPLEFT", 36, -6)
		button.title:SetText(choice.title)
		button.name = HUD.Text(button, "GameFontHighlightSmall")
		button.name:SetPoint("TOPLEFT", 36, -22)
		button.name:SetWidth(54)
		if button.name.SetWordWrap then button.name:SetWordWrap(false) end
		button:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
		button:SetScript("OnClick", function() self:OpenChoice(choice, button) end)
		button:SetScript("OnEnter", function()
			local campaign = self.campaign
			local picked = choice.open(campaign) and choice.now(campaign, self.squad)
			GameTooltip:SetOwner(button, "ANCHOR_TOP")
			GameTooltip:AddLine(choice.title, 1, 0.82, 0)
			if not choice.open(campaign) then GameTooltip:AddLine(choice.locked, 1, 0.6, 0.4, true)
			else
				if picked then GameTooltip:AddLine(picked.name, 1, 1, 1) end
				GameTooltip:AddLine(#choice.list(campaign, self.squad) > 0 and "Click to choose." or "Choose a squad first.", 0.6, 0.6, 0.6)
			end
			GameTooltip:Show()
		end)
		button:SetScript("OnLeave", function() GameTooltip:Hide() end)
		button.choice = choice
		self.choices[i] = button
	end

	-- One menu serves all three. A click anywhere else closes it.
	local shield = CreateFrame("Button", nil, side)
	shield:SetAllPoints(self.root)
	shield:SetFrameLevel(side:GetFrameLevel() + 40)
	shield:SetScript("OnClick", function() shield:Hide() end)
	local menu = HUD.Panel(shield, 300, 100, 0.98)
	menu:SetFrameLevel(shield:GetFrameLevel() + 2)
	menu:SetPoint("BOTTOMRIGHT", side, "BOTTOMRIGHT", 0, 136)
	menu.rows = {}
	for i = 1, 6 do
		local row = CreateFrame("Button", nil, menu)
		row:SetSize(284, 42)
		row:SetPoint("TOPLEFT", 8, -8 - (i - 1) * 44)
		row.back = row:CreateTexture(nil, "BACKGROUND")
		row.back:SetAllPoints()
		row.icon = row:CreateTexture(nil, "ARTWORK")
		row.icon:SetSize(32, 32)
		row.icon:SetPoint("LEFT", 5, 0)
		row.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
		row.name = HUD.Text(row, "GameFontNormalSmall")
		row.name:SetPoint("TOPLEFT", 44, -4)
		row.text = HUD.Text(row, "GameFontHighlightSmall")
		row.text:SetPoint("TOPLEFT", 44, -17)
		row.text:SetWidth(236)
		row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
		row:SetScript("OnClick", function()
			self.campaign.data[shield.choice.id] = row.entry.value
			shield:Hide()
			self:Refresh()
		end)
		menu.rows[i] = row
	end
	shield:Hide()
	self.choiceShield, self.choiceMenu = shield, menu
end

function Screens:OpenChoice(choice)
	GameTooltip:Hide()
	local list = choice.open(self.campaign) and not self.flight and choice.list(self.campaign, self.squad) or {}
	if #list == 0 then return end
	local menu, now = self.choiceMenu, choice.now(self.campaign, self.squad)
	self.choiceShield.choice = choice
	menu:SetHeight(14 + #list * 44)
	for i, row in ipairs(menu.rows) do
		local entry = list[i]
		row.entry = entry
		row:SetShown(entry ~= nil)
		if entry then
			local picked = now and entry.name:find(now.name, 1, true) == 1
			row.back:SetColorTexture(picked and 0.3 or 0.1, picked and 0.25 or 0.1, 0.1, 0.7)
			row.icon:SetTexture(Screens.Icons .. entry.icon)
			row.name:SetText(entry.name)
			row.name:SetTextColor(unpack(entry.color or GOLD))
			row.text:SetText(entry.text)
		end
	end
	self.choiceShield:Show()
end

function Screens:RefreshChoices()
	self.choiceShield:Hide()
	for _, button in ipairs(self.choices) do
		local choice = button.choice
		local open = choice.open(self.campaign)
		local now = open and choice.now(self.campaign, self.squad)
		button:SetShown(choice.id ~= "soulstone" or now ~= nil)
		button.icon:SetTexture(Screens.Icons .. (now and now.icon or choice.icon))
		button.icon:SetDesaturated(not now)
		button.name:SetText(not open and "Not built" or now and now.name or "None")
		button.name:SetTextColor(unpack(now and { 1, 1, 1 } or GREY))
		button:SetAlpha(open and 1 or 0.5)
	end
end
