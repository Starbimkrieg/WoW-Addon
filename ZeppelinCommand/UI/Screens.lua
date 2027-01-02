-- Between battles: the world map, roster, recruiting and memorial.
local _, ZC = ...
local Data, Campaign, Guild, HUD, Champion = ZC.Data, ZC.Campaign, ZC.Guild, ZC.HUD, ZC.Champion
local Screens = { page = "map", squad = {}, offset = 0 }
ZC.Screens = Screens

local GOLD, WHITE, GREY = { 1, 0.82, 0 }, { 1, 1, 1 }, { 0.6, 0.6, 0.6 }
local COLORS = { good = { 0.5, 1, 0.5 }, bad = { 1, 0.4, 0.35 }, warn = { 1, 0.75, 0.3 } }
Screens.MOODS = { good = { 0.5, 1, 0.5 }, bad = { 1, 0.45, 0.4 }, mixed = { 1, 0.82, 0.4 } }
local AZEROTH = 947
local MAP_W, MAP_H = 822, 548
local ROWS = 12
local RACE_NAMES = { NightElf = "Night Elf", Scourge = "Undead" }

local function classColor(class)
	local color = RAID_CLASS_COLORS and RAID_CLASS_COLORS[class:upper()]
	if color then return color.r, color.g, color.b end
	return 1, 1, 1
end

local function describe(person)
	local race = person.race and (RACE_NAMES[person.race] or person.race) .. " " or ""
	return race .. Data.fighters[person.class].title
end

---------------------------------------------------------------- frame
function Screens:Create(window, game)
	self.game = game
	local root = CreateFrame("Frame", nil, window)
	root:SetAllPoints(ZC.Board.frame)
	root:SetFrameLevel(window:GetFrameLevel() + 300)
	root:EnableMouse(true)
	self.root = root
	local back = root:CreateTexture(nil, "BACKGROUND")
	back:SetTexture(ZC.MEDIA .. "backdrop")
	back:SetAllPoints()
	self.back = back

	self.day = HUD.Text(root, "GameFontNormalLarge", GOLD)
	self.day:SetPoint("TOPLEFT", 16, -14)
	self.gold = HUD.Text(root, "GameFontNormalLarge", WHITE)
	self.gold:SetPoint("TOPLEFT", 120, -14)
	local dread = CreateFrame("StatusBar", nil, root)
	dread:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
	dread:SetStatusBarColor(0.7, 0.12, 0.1)
	dread:SetMinMaxValues(0, Campaign.DREAD_MAX)
	dread:SetSize(200, 16)
	dread:SetPoint("TOPLEFT", 260, -15)
	dread:SetFrameLevel(root:GetFrameLevel() + 10)
	dread.back = dread:CreateTexture(nil, "BACKGROUND")
	dread.back:SetColorTexture(0, 0, 0, 0.7)
	dread.back:SetAllPoints()
	dread.label = HUD.Text(dread, "GameFontHighlightSmall", nil, "CENTER")
	dread.label:SetPoint("CENTER")
	dread:EnableMouse(true)
	dread:SetScript("OnEnter", function()
		GameTooltip:SetOwner(dread, "ANCHOR_BOTTOM")
		GameTooltip:AddLine("Dread", 1, 0.4, 0.35)
		GameTooltip:AddLine("Rises when a threat is ignored or a squad is lost. Falls with each victory. At 100 the campaign is over.", 1, 1, 1, true)
		GameTooltip:Show()
	end)
	dread:SetScript("OnLeave", function() GameTooltip:Hide() end)
	self.dread = dread
	local hunt = CreateFrame("StatusBar", nil, root)
	hunt:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
	hunt:SetStatusBarColor(0.45, 0.2, 0.7)
	hunt:SetSize(200, 16)
	hunt:SetPoint("LEFT", dread, "RIGHT", 16, 0)
	hunt:SetFrameLevel(root:GetFrameLevel() + 10)
	hunt.back = hunt:CreateTexture(nil, "BACKGROUND")
	hunt.back:SetColorTexture(0, 0, 0, 0.7)
	hunt.back:SetAllPoints()
	hunt.label = HUD.Text(hunt, "GameFontHighlightSmall", nil, "CENTER")
	hunt.label:SetPoint("CENTER")
	hunt:EnableMouse(true)
	hunt:SetScript("OnEnter", function()
		local boss = Data.bosses[self.campaign.data.boss]
		GameTooltip:SetOwner(hunt, "ANCHOR_BOTTOM")
		GameTooltip:AddLine(boss.name, 0.8, 0.6, 1)
		GameTooltip:AddLine(self.campaign.data.lair and "The lair is on the world map. Beat the boss to win the campaign." or boss.hunt, 1, 1, 1, true)
		GameTooltip:Show()
	end)
	hunt:SetScript("OnLeave", function() GameTooltip:Hide() end)
	self.hunt = hunt

	self.tabs, self.pages = {}, {}
	local x = -16
	for _, entry in ipairs({ { "recruit", "Recruit" }, { "map", "World Map" }, { "hall", "Guild Hall" } }) do
		local tab = HUD.Button(root, entry[2], 124, function() self:Open(entry[1]) end)
		tab:SetPoint("TOPRIGHT", x, -10)
		tab:SetFrameLevel(root:GetFrameLevel() + 10) -- the hall fills the whole page beneath
		x = x - 128
		self.tabs[entry[1]] = tab
	end

	self:CreateMap(root)
	self:CreateList(root)
	self:CreateChampions(root)
	self:CreateHall(root)
	self:CreateOver(root)
	root:Hide()
end

function Screens:Open(page, pick, sub)
	if self.flight then return end
	if page ~= "hall" then self:LeaveHall() end
	self.page, self.offset, self.pick, self.sub, self.subOffset = page, 0, pick, sub, 0
	self.classes:Hide()
	self.fresh = nil
	if page == "recruit" or page == "roster" then Guild:Request() Guild:Scan() end
	self:Refresh()
end

function Screens:Show()
	self.campaign = self.game.campaign
	if self.preview then self.preview.shown = nil end -- the board may have used the same bodies
	self.root:Show()
	self.squad = {}
	self.threat = nil
	self:Open("hall")
end

function Screens:Hide()
	self:LeaveHall()
	self.root:Hide()
end

function Screens:Refresh()
	local data = self.campaign.data
	self.day:SetText("Day " .. data.day)
	self.game.title:SetText("Zeppelin Command" .. (data.difficulty ~= "normal" and "  -  " .. self.campaign:Rules().name or ""))
	self.gold:SetText(data.gold .. " |cffffd100gold|r")
	self.dread:SetValue(data.dread)
	self.dread.label:SetText("Dread " .. data.dread .. " / " .. Campaign.DREAD_MAX)
	local boss = Data.bosses[data.boss]
	self.hunt:SetMinMaxValues(0, boss.clues)
	self.hunt:SetValue(data.clues)
	self.hunt.label:SetText(data.lair and boss.short .. ": lair found" or ("%s: %d / %d clues"):format(boss.short, data.clues, boss.clues))
	for page, tab in pairs(self.tabs) do tab:SetEnabled(page ~= self.page and not self.flight) end
	self.mapPage:SetShown(self.page == "map")
	self.hallPage:SetShown(self.page == "hall")
	self.listPage:SetShown(self.page ~= "map" and self.page ~= "workshop" and self.page ~= "hall")
	self.workPage:SetShown(self.page == "workshop")
	local points = 0
	for _, fighter in ipairs(data.roster) do points = points + self.campaign:Points(fighter) end
	self.tabs.hall:SetText(points > 0 and ("Guild Hall (+%d)"):format(points) or "Guild Hall")
	self.points = points
	if self.page == "hall" then self:RefreshHall() elseif self.page == "map" then self:RefreshMap() elseif self.page == "workshop" then self:RefreshWorkshop() else self:RefreshList() end
	self.over:SetShown(data.over ~= nil or self.fresh ~= nil)
	if data.over or self.fresh then self:RefreshOver() end
end

---------------------------------------------------------------- world map
function Screens:CreateMap(root)
	local page = CreateFrame("Frame", nil, root)
	page:SetAllPoints()
	self.mapPage = page

	local map = CreateFrame("Frame", nil, page)
	map:SetPoint("TOPLEFT", 14, -46)
	map:SetSize(MAP_W, MAP_H)
	map:SetClipsChildren(true)
	self.map = map
	self:DrawAtlas(map)
	self.pins = {}
	local ship = CreateFrame("Frame", nil, map)
	ship:SetSize(54, 54)
	ship:SetFrameLevel(map:GetFrameLevel() + 20)
	ship.art = ship:CreateTexture(nil, "ARTWORK")
	ship.art:SetTexture(ZC.MEDIA .. "zeppelin")
	ship.art:SetAllPoints()
	self.ship = ship

	self.news = {}
	for i = 1, 5 do
		local line = HUD.Text(page, "GameFontHighlightSmall")
		line:SetPoint("TOPLEFT", 18, -46 - MAP_H - 8 - (i - 1) * 16)
		line:SetWidth(MAP_W - 10)
		if line.SetWordWrap then line:SetWordWrap(false) end
		line:SetAlpha(1.1 - i * 0.15)
		self.news[i] = line
	end

	local side = HUD.Panel(page, 300, 634, 0.9)
	side:SetPoint("TOPRIGHT", -12, -46)
	side.title = HUD.Text(side, "GameFontNormal", GOLD)
	side.title:SetPoint("TOPLEFT", 14, -14)
	side.title:SetWidth(272)
	side.zone = HUD.Text(side, "GameFontHighlight")
	side.zone:SetPoint("TOPLEFT", 14, -34)
	side.affixes = {}
	for i = 1, 4 do
		local icon = CreateFrame("Button", nil, side)
		icon:SetSize(24, 24)
		icon:SetPoint("TOPRIGHT", -12 - (i - 1) * 27, -28)
		icon.art = icon:CreateTexture(nil, "ARTWORK")
		icon.art:SetAllPoints()
		icon.art:SetTexCoord(0.07, 0.93, 0.07, 0.93)
		icon:SetScript("OnEnter", function()
			GameTooltip:SetOwner(icon, "ANCHOR_LEFT")
			GameTooltip:AddLine(icon.affix.name, 1, 0.5, 1)
			GameTooltip:AddLine(icon.affix.text, 1, 1, 1, true)
			GameTooltip:AddLine(("Each affix adds %d%% gold, 1 experience and better loot."):format(Campaign.AFFIX_GOLD), 0.6, 0.9, 0.6, true)
			GameTooltip:Show()
		end)
		icon:SetScript("OnLeave", function() GameTooltip:Hide() end)
		side.affixes[i] = icon
	end
	side.facts = HUD.Text(side, "GameFontHighlightSmall")
	side.facts:SetPoint("TOPLEFT", 14, -56)
	side.facts:SetWidth(272)
	side.squadTitle = HUD.Text(side, "GameFontNormalSmall", GOLD)
	side.squadTitle:SetPoint("TOPLEFT", 14, -158)
	side.rows = {}
	for i = 1, Campaign.ROSTER_MAX do
		local row = CreateFrame("Button", nil, side)
		row:SetSize(276, 25)
		row:SetPoint("TOPLEFT", 12, -174 - (i - 1) * 27)
		row.back = row:CreateTexture(nil, "BACKGROUND")
		row.back:SetAllPoints()
		row.name = HUD.Text(row, "GameFontNormalSmall")
		row.name:SetPoint("LEFT", 26, 0)
		row.info = HUD.Text(row, "GameFontHighlightSmall", nil, "RIGHT")
		row.info:SetPoint("RIGHT", -6, 0)
		row.mark = row:CreateTexture(nil, "ARTWORK")
		row.mark:SetTexture(ZC.MEDIA .. "dot")
		row.mark:SetSize(12, 12)
		row.mark:SetPoint("LEFT", 7, 0)
		row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
		if row.RegisterForClicks then row:RegisterForClicks("LeftButtonUp", "RightButtonUp") end
		row:SetScript("OnClick", function(_, button)
			if button == "RightButton" and not self.flight then self:Open("roster", row.fighter, "gear") else self:ToggleSquad(row.fighter) end
		end)
		row:SetScript("OnEnter", function()
			if not row.fighter then return end
			GameTooltip:SetOwner(row, "ANCHOR_LEFT")
			GameTooltip:AddLine(Campaign.Called(row.fighter), classColor(row.fighter.class))
			self:TraitLines(row.fighter)
			GameTooltip:Show()
		end)
		row:SetScript("OnLeave", function() GameTooltip:Hide() end)
		side.rows[i] = row
	end
	side.launch = HUD.Button(side, "Launch", 150, function() self:Launch() end)
	side.launch:SetPoint("BOTTOMLEFT", 12, 12)
	side.launch:SetHeight(34)
	side.wait = HUD.Button(side, "Wait a day", 110, function() self:Wait() end)
	side.wait:SetPoint("BOTTOMRIGHT", -12, 12)
	side.wait:SetHeight(34)
	side.why = HUD.Text(side, "GameFontHighlightSmall", { 1, 0.6, 0.4 })
	side.why:SetPoint("BOTTOMLEFT", 14, 52)
	self.side = side
	self:CreateChoices(side)
end

-- The client's own map of Azeroth, or parchment if it has none to offer.
function Screens:DrawAtlas(map)
	local drawn = false
	local ok, layers = pcall(function() return C_Map.GetMapArtLayers(AZEROTH) end)
	local ok2, files = pcall(function() return C_Map.GetMapArtLayerTextures(AZEROTH, 1) end)
	local layer = ok and type(layers) == "table" and layers[1]
	if layer and ok2 and type(files) == "table" and #files > 0 then
		local columns = math.ceil(layer.layerWidth / layer.tileWidth)
		local rows = math.ceil(layer.layerHeight / layer.tileHeight)
		if #files >= columns * rows then
			local sx, sy = MAP_W / layer.layerWidth, MAP_H / layer.layerHeight
			for i = 1, columns * rows do
				local tile = map:CreateTexture(nil, "BACKGROUND", nil, 0)
				tile:SetTexture(files[i])
				tile:SetSize(layer.tileWidth * sx, layer.tileHeight * sy)
				tile:SetPoint("TOPLEFT", ((i - 1) % columns) * layer.tileWidth * sx, -math.floor((i - 1) / columns) * layer.tileHeight * sy)
			end
			drawn = true
		end
	end
	if not drawn then
		local paper = map:CreateTexture(nil, "BACKGROUND", nil, 0)
		paper:SetTexture(ZC.MEDIA .. "parchment")
		paper:SetAllPoints()
	end
	local dim = map:CreateTexture(nil, "BACKGROUND", nil, 5)
	dim:SetColorTexture(0.05, 0.04, 0.02, 0.18)
	dim:SetAllPoints()
	self.atlas = drawn
end

-- Where a zone sits on the map, in UI units from its top left.
function Screens:Where(place)
	local x, y = place.x, place.y
	if self.atlas and C_Map.GetMapRectOnMap then
		local ok, left, right, top, bottom = pcall(C_Map.GetMapRectOnMap, place.mapID, AZEROTH)
		if ok and type(left) == "number" and right and top and bottom and right > left and bottom > top then
			x, y = (left + right) / 2, (top + bottom) / 2
		end
	end
	if place.shift then x, y = x + place.shift[1], y + place.shift[2] end
	return x * MAP_W, -y * MAP_H
end

function Screens:MakePin(i)
	local pin = CreateFrame("Button", nil, self.map)
	pin:SetSize(34, 34)
	pin:SetFrameLevel(self.map:GetFrameLevel() + 10)
	pin.glow = pin:CreateTexture(nil, "BACKGROUND")
	pin.glow:SetTexture(ZC.MEDIA .. "glow")
	pin.glow:SetBlendMode("ADD")
	pin.glow:SetPoint("CENTER")
	pin.glow:SetSize(92, 92)
	pin.icon = pin:CreateTexture(nil, "ARTWORK")
	pin.icon:SetTexture(ZC.MEDIA .. "threat")
	pin.icon:SetAllPoints()
	pin.label = HUD.Text(pin, "GameFontHighlightSmall", nil, "CENTER")
	pin.label:SetPoint("TOP", pin, "BOTTOM", 0, -1)
	pin:SetScript("OnClick", function()
		if self.flight then return end
		self.threat = pin.threat.id
		self:Refresh()
	end)
	self.pins[i] = pin
	return pin
end

local DANGER = { { 0.5, 0.9, 0.4 }, { 0.9, 0.9, 0.3 }, { 1, 0.65, 0.2 }, { 1, 0.35, 0.2 }, { 0.9, 0.15, 0.3 } }
local DANGER_NAMES = { "Low", "Moderate", "High", "Severe", "Dire" }

function Screens:RefreshMap()
	local campaign, data, side = self.campaign, self.campaign.data, self.side
	if not (self.threat and campaign:Threat(self.threat)) then
		self.threat = data.threats[1] and data.threats[1].id
	end
	for i, threat in ipairs(data.threats) do
		local pin = self.pins[i] or self:MakePin(i)
		pin.threat = threat
		local x, y = self:Where(Data.zones[threat.zone])
		pin:ClearAllPoints()
		pin:SetPoint("CENTER", self.map, "TOPLEFT", x, y)
		local color = threat.boss and { 0.75, 0.35, 1 } or DANGER[threat.danger]
		pin:SetSize(threat.boss and 44 or 34, threat.boss and 44 or 34)
		pin.icon:SetVertexColor(color[1], color[2], color[3])
		pin.glow:SetVertexColor(color[1], color[2], color[3], threat.id == self.threat and 0.95 or 0.25)
		pin.label:SetText(Data.zones[threat.zone].zone .. "\n" .. (threat.days and threat.days .. (threat.days == 1 and " day" or " days") or "final battle")
			.. (threat.affixes and "  |cffff88ff+" .. #threat.affixes .. "|r" or ""))
		pin:Show()
	end
	for i = #data.threats + 1, #self.pins do self.pins[i]:Hide() end
	if not self.flight then
		local x, y = self:Where(Data.home[data.faction])
		self.ship:ClearAllPoints()
		self.ship:SetPoint("CENTER", self.map, "TOPLEFT", x, y)
	end

	for i, line in ipairs(self.news) do
		local entry = data.news[i]
		line:SetText(entry and ("|cff999999Day %d|r  %s"):format(entry.day, entry.text) or "")
		line:SetTextColor(unpack(entry and COLORS[entry.color] or WHITE))
	end

	local threat = self.threat and campaign:Threat(self.threat)
	for i, icon in ipairs(side.affixes) do
		icon.affix = threat and threat.affixes and Data.Affix[threat.affixes[i]]
		icon:SetShown(icon.affix ~= nil)
		if icon.affix then icon.art:SetTexture("Interface\\Icons\\" .. icon.affix.icon) end
	end
	local facing = threat and Data.zones[threat.zone].foes
	if threat then
		local zone = Data.zones[threat.zone]
		local enemies, _, elites = campaign:Foes(threat)
		for _, id in ipairs(threat.affixes or {}) do if id == "teeming" then enemies = ZC.Battle.Teem(enemies) end end
		local lessons = {}
		for _, recipe in ipairs(Data.recipes) do
			if recipe.foes == zone.foes and not campaign:Knows(recipe) then lessons[#lessons + 1] = recipe.name end
		end
		side.title:SetText(threat.title)
		side.zone:SetText(Campaign.Place(threat) .. "|cffaaaaaa, " .. zone.zone .. "|r")
		local days = campaign:Travel(threat)
		local kind, captive = Data.missions[threat.kind or "clear"], threat.captive
		local lines = {
			"|cffffd100" .. kind.name .. ":|r " .. (threat.boss and Data.bosses[threat.boss].text
				or captive and ("Free %s, a level %d %s, before round %d, and they join you."):format(captive.name, Campaign.LevelFor(captive.xp),
					Data.fighters[captive.class].title:lower(), ZC.Battle.EXECUTION) or kind.text),
			threat.boss and "Foes: " .. Data.bosses[threat.boss].name .. " and " .. Data.bosses[threat.boss].followers .. (elites > 0 and (", %d of them elite"):format(elites) or "")
				or ("Foes: about %d %s %s%s"):format(enemies, zone.tribe == "Restless" and "restless" or zone.tribe, Data.foes[zone.foes].plural,
					elites > 0 and (", |cffff9933%d elite|r"):format(math.min(elites, enemies)) or ""),
			("Danger: %s    Flight: %d %s%s"):format(DANGER_NAMES[threat.danger], days, days == 1 and "day" or "days", threat.boss and "" or "    " .. threat.gold .. " gold"),
			threat.days and ("If ignored for %d more %s: Dread +%d"):format(threat.days, threat.days == 1 and "day" or "days", campaign:DreadFor(threat.danger)) or Data.bosses[threat.boss].wait,
			threat.boss and "" or #lessons > 0 and "Recipes: " .. table.concat(lessons, ", ") or "No recipes left to find here",
		}
		for i = #lines, 1, -1 do if lines[i] == "" then table.remove(lines, i) end end
		side.facts:SetText(table.concat(lines, "\n"))
	else
		side.title:SetText("All quiet")
		side.zone:SetText("")
		side.facts:SetText("No threats on the map. Wait a day, or recruit while it lasts.")
	end

	-- Forget squad members who died or are hurt.
	for i = #self.squad, 1, -1 do
		local fighter = campaign:Fighter(self.squad[i])
		if not fighter or fighter.recovering > 0 then table.remove(self.squad, i) end
	end
	side.squadTitle:SetText(("Squad %d / %d   (click to choose, right-click for gear)"):format(#self.squad, campaign:Seats()))
	for i, row in ipairs(side.rows) do
		local fighter = data.roster[i]
		row:SetShown(fighter ~= nil)
		row.fighter = fighter
		if fighter then
			local chosen = self:InSquad(fighter.id)
			local hp, _, level = Campaign.Strength(fighter)
			local feels = facing and Campaign.Feels(fighter, facing) or 0
			row.name:SetText(fighter.name .. (feels > 0 and "  |cff66ff66(keen)|r" or feels < 0 and "  |cffff7766(wary)|r" or ""))
			row.name:SetTextColor(classColor(fighter.class))
			row.info:SetText(fighter.recovering > 0 and ("|cffff8866hurt, %dd|r"):format(fighter.recovering)
				or (campaign:Points(fighter) > 0 and "|cff66ff66+" .. campaign:Points(fighter) .. "|r  " or "") .. ("%s  Lv %d  %d hp"):format(Data.fighters[fighter.class].title, level, hp))
			row.back:SetColorTexture(chosen and 0.15 or 0.1, chosen and 0.4 or 0.1, chosen and 0.18 or 0.1, chosen and 0.75 or 0.5)
			row.mark:SetVertexColor(chosen and 0.4 or 0.25, chosen and 1 or 0.25, chosen and 0.4 or 0.25)
			row:SetAlpha(fighter.recovering > 0 and 0.5 or 1)
		end
	end
	self:RefreshChoices()
	local able, why = campaign:CanLaunch(self.threat, self.squad)
	side.launch:SetEnabled(able and not self.flight)
	side.wait:SetEnabled(not self.flight and not data.over)
	if #data.roster < 4 and not self.flight then why = "Visit the Recruit tab to fill the squad." end
	side.why:SetText(why or "")
end

-- What a fighter's story does for them, as tooltip lines. Against the chosen threat, what matters most stands out.
function Screens:TraitLines(fighter)
	for _, trait in ipairs(fighter.traits or {}) do
		local name, text, def = Champion.Trait(trait)
		GameTooltip:AddLine(name .. ": " .. text, unpack(Screens.MOODS[def.mood]))
	end
	if #(fighter.traits or {}) == 0 then GameTooltip:AddLine("No story to tell yet.", 0.6, 0.6, 0.6) end
end

function Screens:InSquad(id)
	for i, member in ipairs(self.squad) do if member == id then return i end end
end

function Screens:ToggleSquad(fighter)
	if not fighter or self.flight then return end
	local index = self:InSquad(fighter.id)
	if index then
		table.remove(self.squad, index)
	elseif fighter.recovering <= 0 and #self.squad < self.campaign:Seats() then
		self.squad[#self.squad + 1] = fighter.id
	end
	self:Refresh()
end

function Screens:Wait()
	if self.flight then return end
	self.campaign:Advance(1)
	self:Refresh()
end

-- The zeppelin crosses the map, then the battle begins.
function Screens:Launch()
	if self.flight or not self.campaign:CanLaunch(self.threat, self.squad) then return end
	local threat = self.campaign:Threat(self.threat)
	local fx, fy = self:Where(Data.home[self.campaign.data.faction])
	local tx, ty = self:Where(Data.zones[threat.zone])
	self.flight = { time = 0, length = 1.2 + self.campaign:Travel(threat) * 0.5, fx = fx, fy = fy, tx = tx, ty = ty, threat = threat.id }
	self:Refresh()
end

function Screens:Update(elapsed)
	local flight = self.flight
	if flight then
		flight.time = flight.time + elapsed
		local t = math.min(1, flight.time / flight.length)
		local smooth = t * t * (3 - 2 * t)
		self.ship:ClearAllPoints()
		self.ship:SetPoint("CENTER", self.map, "TOPLEFT", flight.fx + (flight.tx - flight.fx) * smooth,
			flight.fy + (flight.ty - flight.fy) * smooth + math.sin(t * math.pi) * 26)
		if t >= 1 then
			self.flight = nil
			self.game:Deploy(flight.threat, self.squad)
		end
	end
	if self.page == "hall" then self:UpdateHall(elapsed) return end
	if self.preview and self.preview.waiting and self.page ~= "map" then self:CheckPreview(elapsed) end
end

---------------------------------------------------------------- roster, recruits, memorial
local CLASSES = { "warrior", "paladin", "hunter", "rogue", "priest", "shaman", "mage", "warlock", "druid" }

-- The class drop-down. A click anywhere else closes it.
function Screens:CreateClasses(list)
	local shield = CreateFrame("Button", nil, list)
	shield:SetAllPoints(self.root)
	shield:SetFrameLevel(list:GetFrameLevel() + 40)
	shield:SetScript("OnClick", function() shield:Hide() end)
	local menu = HUD.Panel(shield, 170, 16 + 24 * (#CLASSES + 1), 0.98)
	menu:SetPoint("TOPLEFT", list.filter, "BOTTOMLEFT", 0, -2)
	menu:SetFrameLevel(shield:GetFrameLevel() + 2)
	menu.rows = {}
	for i = 0, #CLASSES do
		local class = CLASSES[i]
		local row = CreateFrame("Button", nil, menu)
		row:SetSize(154, 24)
		row:SetPoint("TOPLEFT", 8, -8 - i * 24)
		row.name = HUD.Text(row, "GameFontNormal")
		row.name:SetPoint("LEFT", 8, 0)
		row.name:SetText(class and Data.fighters[class].title .. "s" or "All classes")
		if class then row.name:SetTextColor(classColor(class)) end
		row.count = HUD.Text(row, "GameFontHighlightSmall", GREY, "RIGHT")
		row.count:SetPoint("RIGHT", -8, 0)
		row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
		row:SetScript("OnClick", function()
			self.class, self.offset, self.pick = class, 0, nil
			shield:Hide()
			self:Refresh()
		end)
		menu.rows[i] = row
	end
	shield:Hide()
	self.classes, self.classMenu = shield, menu
end

function Screens:ToggleClasses()
	if self.classes:IsShown() then self.classes:Hide() return end
	local chosen = self.class
	for i = 0, #CLASSES do
		self.class = CLASSES[i]
		self.classMenu.rows[i].count:SetText(#self:People())
	end
	self.class = chosen
	self.classes:Show()
end

function Screens:CreateList(root)
	local page = CreateFrame("Frame", nil, root)
	page:SetAllPoints()
	self.listPage = page
	local list = HUD.Panel(page, 720, 632, 0.88)
	list:SetPoint("TOPLEFT", 14, -48)
	list:EnableMouseWheel(true)
	list:SetScript("OnMouseWheel", function(_, delta) self:Scroll(-delta) end)
	list.title = HUD.Text(list, "GameFontNormal", GOLD)
	list.title:SetPoint("TOPLEFT", 16, -15)
	list.source = HUD.Button(list, "Mercenaries", 130, function()
		self.hired = not self.hired
		self.offset, self.pick = 0, nil
		self:Refresh()
	end)
	list.source:SetPoint("TOPRIGHT", -14, -10)
	list.filter = HUD.Button(list, "All classes", 130, function() self:ToggleClasses() end)
	list.filter:SetPoint("TOPRIGHT", -150, -10)
	self:CreateClasses(list)
	list.rows = {}
	for i = 1, ROWS do
		local row = CreateFrame("Button", nil, list)
		row:SetSize(692, 42)
		row:SetPoint("TOPLEFT", 14, -44 - (i - 1) * 45)
		row.back = row:CreateTexture(nil, "BACKGROUND")
		row.back:SetAllPoints()
		row.name = HUD.Text(row, "GameFontNormal")
		row.name:SetPoint("LEFT", 12, 0)
		row.middle = HUD.Text(row, "GameFontHighlightSmall")
		row.middle:SetPoint("LEFT", 230, 0)
		row.info = HUD.Text(row, "GameFontHighlightSmall", nil, "RIGHT")
		row.info:SetPoint("RIGHT", -12, 0)
		row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
		row:SetScript("OnClick", function() self.pick = row.person self:Refresh() end)
		-- Crew with unspent talent points: a green edge, and a button that goes straight to the trees.
		row.edge = row:CreateTexture(nil, "ARTWORK")
		row.edge:SetPoint("LEFT")
		row.edge:SetSize(5, 42)
		row.edge:SetColorTexture(0.3, 1, 0.3)
		row.train = HUD.Button(row, "", 132, function()
			self.pick, self.sub = row.person, nil
			self:OpenSub("talents")
		end)
		row.train:SetPoint("RIGHT", -8, 0)
		list.rows[i] = row
	end
	list.empty = HUD.Text(list, "GameFontHighlight", GREY, "CENTER")
	list.empty:SetPoint("CENTER")
	list.empty:SetWidth(480)
	list.more = HUD.Text(list, "GameFontHighlightSmall", GREY, "CENTER")
	list.more:SetPoint("BOTTOM", 0, 14)
	self.list = list

	local card = HUD.Panel(page, 400, 632, 0.9)
	card:SetPoint("TOPRIGHT", -12, -48)
	card.name = HUD.Text(card, "GameFontNormalLarge", nil, "CENTER")
	card.name:SetPoint("TOP", 0, -16)
	card.line = HUD.Text(card, "GameFontHighlightSmall", GREY, "CENTER")
	card.line:SetPoint("TOP", 0, -38)
	card.stats = HUD.Text(card, "GameFontHighlightSmall", nil, "CENTER")
	card.stats:SetPoint("BOTTOM", 0, 138)
	card.stats:SetWidth(370)
	card.icons = {}
	for i = 1, 7 do
		local icon = CreateFrame("Button", nil, card)
		icon:SetSize(40, 40)
		icon.art = icon:CreateTexture(nil, "ARTWORK")
		icon.art:SetAllPoints()
		icon.art:SetTexCoord(0.07, 0.93, 0.07, 0.93)
		icon:SetScript("OnEnter", function() HUD:AbilityTooltip(icon) end)
		icon:SetScript("OnLeave", function() GameTooltip:Hide() end)
		card.icons[i] = icon
	end
	card.action = HUD.Button(card, "Hire", 200, function() self:Act() end)
	card.action:SetPoint("BOTTOM", 0, 16)
	card.action:SetHeight(34)
	card.why = HUD.Text(card, "GameFontHighlightSmall", { 1, 0.6, 0.4 }, "CENTER")
	card.why:SetPoint("BOTTOM", 0, 56)
	self.card = card
	self:CreatePreview(card)
end

-- The card's stage: a camera on a fighter standing at the origin.
local function stage(scene, actor, card)
	scene:SetParent(card)
	scene:ClearAllPoints()
	scene:SetPoint("TOPLEFT", card, "TOPLEFT", 20, -58)
	scene:SetPoint("BOTTOMRIGHT", card, "BOTTOMRIGHT", -20, 190)
	scene:SetFrameLevel(card:GetFrameLevel() + 2)
	scene:SetCameraFieldOfView(0.6)
	scene:SetCameraNearClip(0.1)
	scene:SetCameraFarClip(100)
	scene:SetCameraPosition(7.2, 0, 1.15)
	scene:SetCameraOrientationByAxisVectors(-1, 0, 0, 0, ZC.Camera.side, 0, 0, 0, 1)
	if scene.SetLightDirection then scene:SetLightDirection(-0.8, 0.35, -0.49) end
	actor:SetPosition(0, 0, 0)
	actor:SetYaw(0.35)
	actor:SetAlpha(1)
	scene:Show()
end

function Screens:CreatePreview(card)
	local scene = ZC.Units:NewScene()
	if not scene then return end
	local made, actor = pcall(scene.CreateActor, scene)
	if not (made and actor) then return end
	if actor.SetUseCenterForOrigin then actor:SetUseCenterForOrigin(false, false, false) end
	self.preview = { scene = scene, actor = actor, npc = { scene = scene, actor = actor } }
end

function Screens:CheckPreview(elapsed)
	local preview = self.preview
	preview.waiting = preview.waiting + elapsed
	if preview.waiting > 0.3 then
		preview.waiting = 0
		-- Start the idle once the model is there, and then leave it alone: every call starts it over.
		if preview.actor:IsLoaded() then
			preview.waiting = nil
			pcall(preview.actor.SetAnimation, preview.actor, 0)
		end
	end
end

-- Dressed as themselves if the wardrobe has a body for them, otherwise as an NPC of their class.
function Screens:ShowModel(person)
	local preview = self.preview
	if not preview then return end
	local keep = {}
	for _, fighter in ipairs(self.campaign.data.roster) do keep[fighter.name] = true end
	if person then keep[person.name] = true end
	ZC.Wardrobe:Trim(keep)
	local body = person and ZC.Wardrobe:Body(person)
	local display = person and not body and self.game:Look(person)
	local key = body and body.serial or display and "npc" .. display
	if preview.shown == key and key then return end
	preview.scene:Hide()
	preview.shown = key
	if not person then return end
	local source = body or preview.npc
	preview.scene, preview.actor, preview.waiting = source.scene, source.actor, 0
	if not body then pcall(source.actor.SetModelByCreatureDisplayID, source.actor, display) end
	stage(source.scene, source.actor, self.card)
	pcall(source.actor.SetAnimation, source.actor, 0)
end

function Screens:People()
	local data = self.campaign.data
	if self.page == "roster" then
		-- Whoever has talents to choose comes first.
		local people = {}
		for _, waiting in ipairs({ true, false }) do
			for _, fighter in ipairs(data.roster) do
				if (self.campaign:Points(fighter) > 0) == waiting then people[#people + 1] = fighter end
			end
		end
		return people
	end
	if self.page == "memorial" then return data.fallen end
	local source = (self.hired or #Guild.members == 0) and Data.Mercenaries(data.faction, data.day) or Guild.members
	local people = {}
	for _, person in ipairs(source) do
		if (not self.class or person.class == self.class) and not self.campaign:IsKnown(person.name) then people[#people + 1] = person end
	end
	return people
end

function Screens:Scroll(step)
	local most = math.max(0, #self:People() - ROWS)
	self.offset = math.max(0, math.min(most, self.offset + step * 3))
	self:Refresh()
end

function Screens:RefreshList()
	local data, list, card = self.campaign.data, self.list, self.card
	local people = self:People()
	local recruiting = self.page == "recruit"
	for _, fighter in ipairs(data.roster) do Guild:Complete(fighter) end
	local hired = self.hired or #Guild.members == 0
	list.source:SetShown(recruiting and #Guild.members > 0)
	list.source:SetText(hired and "Guildies" or "Mercenaries")
	list.filter:SetShown(recruiting)
	list.filter:SetText(self.class and Data.fighters[self.class].title .. "s  v" or "All classes  v")
	list.title:SetText(self.page == "roster" and ("Your crew  (%d / %d)%s"):format(#people, Campaign.ROSTER_MAX,
			self.points > 0 and ("     |cff66ff66%d talent %s to spend|r"):format(self.points, self.points == 1 and "point" or "points") or "")
		or self.page == "memorial" and ("The fallen  (%d)"):format(#people)
		or hired and "Mercenaries looking for work today" or ("Your guild  (%d available)"):format(#people))

	local found = false
	for _, person in ipairs(people) do if self.pick and person.name == self.pick.name then self.pick, found = person, true end end
	if not found then self.pick = people[1] end
	self.offset = math.max(0, math.min(self.offset, #people - ROWS))
	for i, row in ipairs(list.rows) do
		local person = people[i + self.offset]
		row:SetShown(person ~= nil)
		row.person = person
		if person then
			local crew = self.page == "roster"
			local points = crew and self.campaign:Points(person) or 0
			row.edge:SetShown(points > 0)
			row.train:SetShown(points > 0)
			row.train:SetText(("Spend %d %s"):format(points, points == 1 and "point" or "points"))
			row.name:ClearAllPoints()
			row.middle:ClearAllPoints()
			row.info:ClearAllPoints()
			if crew then
				row.name:SetPoint("TOPLEFT", 14, -6)
				row.middle:SetPoint("TOPLEFT", 14, -24)
			else
				row.name:SetPoint("LEFT", 12, 0)
				row.middle:SetPoint("LEFT", 230, 0)
			end
			row.info:SetPoint("RIGHT", crew and -152 or -12, 0)
			row.name:SetText(person.name)
			row.name:SetTextColor(classColor(person.class))
			row.middle:SetText(describe(person))
			local picked = person == self.pick
			row.back:SetColorTexture(picked and 0.3 or 0.1, picked and 0.25 or 0.1, 0.1, picked and 0.8 or 0.5)
			if recruiting then
				row.info:SetText(person.hired and "Mercenary" or ("Level %d%s"):format(person.level, person.online and "   |cff66ff66online|r" or ""))
			elseif self.page == "memorial" then
				row.name:SetText(Campaign.Called(person))
				row.info:SetText(("Day %d, %s, slain by %s"):format(person.died, person.where, person.killer))
			else
				local _, _, level = Campaign.Strength(person)
				local path = self.campaign:Path(person)
				row.middle:SetText(describe(person) .. (path ~= "" and "   |cffffd100" .. path .. "|r" or ""))
				row.name:SetText(Campaign.Called(person))
				if points > 0 and person ~= self.pick then row.back:SetColorTexture(0.1, 0.24, 0.1, 0.6) end
				row.info:SetText(("Level %d     %d missions     %d kills     %s"):format(level, person.missions, person.kills,
					person.recovering > 0 and ("|cffff8866hurt, %d days|r"):format(person.recovering) or "|cff88ff88ready|r"))
			end
		end
	end
	list.empty:SetText(#people > 0 and "" or self.page == "memorial" and "No one has been lost. Yet."
		or self.page == "roster" and "No crew. Visit the Recruit tab." or "No one to recruit here right now.")
	list.more:SetText(#people > ROWS and ("%d to %d of %d, scroll for more"):format(self.offset + 1, self.offset + ROWS, #people) or "")

	-- The card on the right.
	local person = self.pick
	self:ShowModel(person)
	card.action:SetShown(recruiting or self.page == "memorial")
	local growing = self.page == "roster" and person ~= nil
	local known = person ~= nil and not recruiting
	local sub = growing and self.sub or known and self.sub == "story" and "story" or nil
	card.talents:SetShown(growing)
	card.gear:SetShown(growing)
	card.story:SetShown(known)
	card.story:SetText(sub == "story" and "Back" or "Story")
	card.action:ClearAllPoints()
	card.action:SetPoint("BOTTOM", known and -61 or 0, 16)
	card.action:SetWidth(known and 234 or 200)
	if growing then
		local points = self.campaign:Points(person)
		card.talents:SetText(sub == "talents" and "Back" or points > 0 and ("Talents (+%d)"):format(points) or "Talents")
		card.gear:SetText(sub == "gear" and "Back" or "Gear")
	end
	list:SetShown(sub == nil)
	self.talentPanel:SetShown(sub == "talents")
	self.gearPanel:SetShown(sub == "gear")
	self.storyPanel:SetShown(sub == "story")
	card.why:SetText("")
	for _, icon in ipairs(card.icons) do icon:Hide() end
	if person then
		local def = Data.fighters[person.class]
		card.name:SetText(Campaign.Called(person))
		card.name:SetTextColor(classColor(person.class))
		card.line:SetText(describe(person))
		local hp, aim, level = Campaign.Strength({ class = person.class, xp = person.xp or 0 })
		if person.talents then hp, aim = Campaign.Strength(person) end
		local bonus = Champion.Bonus(person)
		local stats = ("Health %d     Aim %d     Move %d     Armor %d     Dodge %d     Crit %d"):format(hp, aim, def.move + (bonus.move or 0),
			def.armor + (bonus.armor or 0), def.dodge + (bonus.dodge or 0), def.crit + (bonus.crit or 0))
		if person.xp then
			local needed = Campaign.LEVELS[level + 1]
			stats = stats .. ("\nLevel %d     Experience %d%s"):format(level, person.xp, needed and " / " .. needed or "  (highest level)")
		end
		card.stats:SetText(stats)
		local abilities, kit = Champion.Kit(person.class, person)
		local shown = math.min(#card.icons, #abilities - 2)
		for i = 1, shown do
			local icon = card.icons[i]
			icon.ability = kit[abilities[i]]
			icon.art:SetTexture("Interface\\Icons\\" .. icon.ability.icon)
			icon:ClearAllPoints()
			icon:SetPoint("BOTTOM", (i - (shown + 1) / 2) * 48, 84)
			icon:Show()
		end
	else
		card.name:SetText("")
		card.line:SetText("")
		card.stats:SetText("")
	end
	if recruiting then
		card.action:SetText(("Hire for %d gold"):format(Campaign.HIRE_COST))
		local able, why = false, nil
		if person then able, why = self.campaign:CanHire(person) end
		card.action:SetEnabled(able and true or false)
		card.why:SetText(why or "")
	elseif self.page == "memorial" then
		card.action:SetEnabled(true)
		card.action:SetText("Abandon this campaign")
	end
	if sub == "talents" then self:RefreshTalents() elseif sub == "gear" then self:RefreshGear() elseif sub == "story" then self:RefreshStory() end
end

function Screens:Act()
	if self.page == "recruit" and self.pick then
		self.campaign:Hire(self.pick)
		self:Refresh()
	elseif self.page == "memorial" then
		self:Fresh()
	end
end

---------------------------------------------------------------- the end, and a new beginning
function Screens:CreateOver(root)
	local over = HUD.Panel(root, 560, 430, 0.97)
	over:SetPoint("CENTER")
	over:SetFrameLevel(root:GetFrameLevel() + 60)
	over.title = HUD.Text(over, "GameFontNormalHuge", { 1, 0.3, 0.25 }, "CENTER")
	over.title:SetPoint("TOP", 0, -22)
	over.body = HUD.Text(over, "GameFontHighlight", nil, "CENTER")
	over.body:SetPoint("TOP", 0, -60)
	over.body:SetWidth(500)
	over.rows = {}
	for i, difficulty in ipairs(Campaign.DIFFICULTIES) do
		local row = CreateFrame("Button", nil, over)
		row:SetSize(528, 60)
		row:SetPoint("TOPLEFT", 16, -170 - (i - 1) * 64)
		row.back = row:CreateTexture(nil, "BACKGROUND")
		row.back:SetAllPoints()
		row.name = HUD.Text(row, "GameFontNormal")
		row.name:SetPoint("TOPLEFT", 12, -7)
		row.side = HUD.Text(row, "GameFontHighlightSmall", nil, "RIGHT")
		row.side:SetPoint("TOPRIGHT", -12, -8)
		row.text = HUD.Text(row, "GameFontHighlightSmall")
		row.text:SetPoint("TOPLEFT", 12, -26)
		row.text:SetWidth(504)
		row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
		row:SetScript("OnClick", function()
			self.difficulty = difficulty.id
			self:Refresh()
		end)
		row.difficulty = difficulty
		over.rows[i] = row
	end
	over.again = HUD.Button(over, "", 200, function() self.game:NewCampaign(self.difficulty) end)
	over.again:SetHeight(32)
	over.cancel = HUD.Button(over, "Cancel", 120, function() self.fresh = nil self:Refresh() end)
	over.cancel:SetHeight(32)
	over.cancel:SetPoint("BOTTOM", 110, 18)
	self.over = over
end

-- Asks for a new campaign while the old one still runs.
function Screens:Fresh()
	self.fresh = true
	self:Refresh()
end

function Screens:RefreshOver()
	local data, over = self.campaign.data, self.over
	local t, won = data.tally, data.over == "won"
	if data.over then
		over.title:SetText(won and "Azeroth is saved" or "The campaign is lost")
		over.body:SetText(table.concat({
			won and Data.bosses[data.boss].victory or data.over == "dread" and "Dread has swallowed Azeroth. No one answers the horn." or "The crew is gone, and so is the gold.",
			"", (won and "It took you %d days on %s." or "You held out until day %d on %s."):format(data.day, self.campaign:Rules().name),
			("Threats beaten: %d     Lost: %d     Ignored: %d"):format(t.won, t.lost, t.ignored),
			("Enemies slain: %d     Fallen: %d"):format(t.kills, #data.fallen),
		}, "\n"))
	else
		over.title:SetText("A new campaign")
		over.body:SetText("Choose how hard it will be.\n\n|cffff8866Starting over erases the campaign you are playing now.|r")
	end
	over.title:SetTextColor(unpack((won or not data.over) and GOLD or { 1, 0.3, 0.25 }))
	over.cancel:SetShown(not data.over)
	over.again:ClearAllPoints()
	over.again:SetPoint("BOTTOM", data.over and 0 or -60, 18)
	if not (self.difficulty and self.game:Unlocked(self.difficulty)) then self.difficulty = data.difficulty end
	if not self.game:Unlocked(self.difficulty) then self.difficulty = "normal" end
	for _, row in ipairs(over.rows) do
		local entry = row.difficulty
		local open, picked, clears = self.game:Unlocked(entry.id), entry.id == self.difficulty, ZC.db.clears[entry.id] or 0
		row:SetEnabled(open)
		row:SetAlpha(open and 1 or 0.55)
		row.back:SetColorTexture(picked and 0.3 or 0.1, picked and 0.25 or 0.1, 0.1, picked and 0.8 or 0.5)
		row.name:SetText(entry.name)
		row.name:SetTextColor(unpack(picked and GOLD or open and WHITE or GREY))
		row.side:SetText(not open and ("|cffff8866Win a campaign on %s first|r"):format(Campaign.Difficulty[entry.needs].name)
			or clears > 0 and ("|cff66ff66Won %d %s|r"):format(clears, clears == 1 and "time" or "times") or "")
		row.text:SetText(entry.text)
	end
	over.again:SetText("Begin on " .. Campaign.Difficulty[self.difficulty].name)
end
