-- The screens where fighters grow: talent trees, gear, and the workshop.
local _, ZC = ...
local Data, Campaign, Champion, HUD, Screens = ZC.Data, ZC.Campaign, ZC.Champion, ZC.HUD, ZC.Screens

local GOLD, GREY = { 1, 0.82, 0 }, { 0.6, 0.6, 0.6 }
local ICONS = "Interface\\Icons\\"
local QUALITY = { { 0.12, 1, 0 }, { 0.25, 0.55, 1 }, { 0.72, 0.35, 1 }, { 1, 0.5, 0 } }
local SLOT_NAMES = { weapon = "Weapon", chest = "Chest", trinket = "Trinket" }
local STASH_ROWS = 7
local max = math.max
local HILITE = "Interface\\QuestFrame\\UI-QuestTitleHighlight"

local function itemIcon(key)
	local item, icon = Data.items[key].item, nil
	if C_Item and C_Item.GetItemIconByID then
		local ok, found = pcall(C_Item.GetItemIconByID, item)
		icon = ok and found
	elseif GetItemIcon then icon = GetItemIcon(item) end
	return icon or ICONS .. "INV_Misc_QuestionMark"
end

Screens.Icons = ICONS

local function upgrades(item)
	local parts = {}
	for _, key in ipairs({ "upgrade", "coating" }) do
		local recipe = item[key] and Champion.Recipe[item[key]]
		if recipe then parts[#parts + 1] = recipe.name .. (recipe.once and " (next mission)" or "") end
	end
	return #parts > 0 and "|cff66ff66" .. table.concat(parts, ", ") .. "|r" or nil
end

local function iconRow(parent, width, height, onClick)
	local row = CreateFrame("Button", nil, parent)
	row:SetSize(width, height)
	row.back = row:CreateTexture(nil, "BACKGROUND")
	row.back:SetAllPoints()
	row.icon = row:CreateTexture(nil, "ARTWORK")
	row.icon:SetSize(height - 8, height - 8)
	row.icon:SetPoint("LEFT", 5, 0)
	row.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	row.name = HUD.Text(row, "GameFontNormal")
	row.name:SetPoint("TOPLEFT", height + 6, -7)
	row.text = HUD.Text(row, "GameFontHighlightSmall")
	row.text:SetPoint("TOPLEFT", height + 6, -24)
	row.side = HUD.Text(row, "GameFontHighlightSmall", nil, "RIGHT")
	row.side:SetPoint("RIGHT", -12, 0)
	row:SetHighlightTexture(HILITE, "ADD")
	row:SetScript("OnClick", function() onClick(row) end)
	return row
end

Screens.IconRow = iconRow

local function shade(row, picked, alpha)
	row.back:SetColorTexture(picked and 0.3 or 0.1, picked and 0.25 or 0.1, 0.1, picked and 0.8 or 0.5)
	row:SetAlpha(alpha or 1)
end

function Screens:CreateChampions(root)
	self:CreateTalents()
	self:CreateGear()
	self:CreateStory()
	self:CreateWorkshop(root)
	local card = self.card
	card.talents = HUD.Button(card, "Talents", 118, function() self:OpenSub("talents") end)
	card.talents:SetPoint("BOTTOMLEFT", 18, 16)
	card.talents:SetHeight(34)
	card.gear = HUD.Button(card, "Gear", 118, function() self:OpenSub("gear") end)
	card.gear:SetPoint("BOTTOM", 0, 16)
	card.gear:SetHeight(34)
	card.story = HUD.Button(card, "Story", 118, function() self:OpenSub("story") end)
	card.story:SetPoint("BOTTOMRIGHT", -18, 16)
	card.story:SetHeight(34)
end

-- Pressing the same button again goes back to the crew list.
function Screens:OpenSub(sub)
	self.sub = self.sub ~= sub and sub or nil
	self.hoverTalent, self.subOffset = nil, 0
	self:Refresh()
end

function Screens:CreateSub(title)
	local panel = HUD.Panel(self.listPage, 720, 632, 0.88)
	panel:SetPoint("TOPLEFT", 14, -48)
	panel.title = HUD.Text(panel, "GameFontNormal", GOLD)
	panel.title:SetPoint("TOPLEFT", 16, -15)
	panel.title:SetText(title)
	panel.back = HUD.Button(panel, "Back to the crew", 140, function() self:OpenSub(nil) end)
	panel.back:SetPoint("TOPRIGHT", -14, -10)
	panel:Hide()
	return panel
end

---------------------------------------------------------------- talents
local COLUMN = 232
local PLACES = { { { -52, -96 }, { 52, -96 } }, { { -52, -206 }, { 52, -206 } }, { { 0, -322 } } }

function Screens:CreateTalents()
	local panel = self:CreateSub("Talents")
	self.talentPanel = panel
	panel.trees = {}
	for t = 1, 3 do
		local tree = { nodes = {} }
		local middle = 12 + COLUMN * (t - 0.5)
		local back = panel:CreateTexture(nil, "BACKGROUND", nil, 1)
		back:SetColorTexture(1, 1, 1, 0.04)
		back:SetSize(COLUMN - 10, 400)
		back:SetPoint("TOP", panel, "TOPLEFT", middle, -46)
		tree.name = HUD.Text(panel, "GameFontNormal", GOLD, "CENTER")
		tree.name:SetPoint("TOP", panel, "TOPLEFT", middle, -56)
		for row, places in ipairs(PLACES) do
			for _, place in ipairs(places) do
				local size = row == 3 and 60 or 46
				local node = CreateFrame("Button", nil, panel)
				node:SetSize(size, size)
				node:SetPoint("TOP", panel, "TOPLEFT", middle + place[1], place[2])
				node.edge = node:CreateTexture(nil, "BACKGROUND")
				node.edge:SetPoint("TOPLEFT", -3, 3)
				node.edge:SetPoint("BOTTOMRIGHT", 3, -3)
				node.icon = node:CreateTexture(nil, "ARTWORK")
				node.icon:SetAllPoints()
				node.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
				node.label = HUD.Text(node, "GameFontHighlightSmall", nil, "CENTER")
				node.label:SetPoint("TOP", node, "BOTTOM", 0, -6)
				node.label:SetWidth(100)
				node:SetScript("OnEnter", function() self.hoverTalent = node.talent self:ShowTalent() end)
				node:SetScript("OnLeave", function() self.hoverTalent = nil self:ShowTalent() end)
				node:SetScript("OnClick", function()
					if node.talent and self.pick then
						self.campaign:Learn(self.pick, node.talent.id)
						self:Refresh()
					end
				end)
				tree.nodes[#tree.nodes + 1] = node
			end
		end
		panel.trees[t] = tree
	end
	panel.head = HUD.Text(panel, "GameFontNormal", nil, "CENTER")
	panel.head:SetPoint("TOP", 0, -466)
	panel.text = HUD.Text(panel, "GameFontHighlight", nil, "CENTER")
	panel.text:SetPoint("TOP", 0, -490)
	panel.text:SetWidth(600)
	panel.need = HUD.Text(panel, "GameFontHighlightSmall", { 1, 0.6, 0.4 }, "CENTER")
	panel.need:SetPoint("TOP", 0, -560)
	panel.progress = HUD.Text(panel, "GameFontHighlightSmall", nil, "CENTER")
	panel.progress:SetPoint("BOTTOM", 0, 34)
	panel.legend = HUD.Text(panel, "GameFontHighlightSmall", GREY, "CENTER")
	panel.legend:SetPoint("BOTTOM", 0, 14)
	panel.legend:SetText("|cffffd100Gold|r: learned     |cff55ee55Green|r: you can learn it now     Grey: locked")
	panel.next = HUD.Button(panel, "", 190, function()
		self.pick, self.hoverTalent = self.campaign:NextToTrain(self.pick) or self.pick, nil
		self:Refresh()
	end)
	panel.next:SetPoint("TOPRIGHT", -162, -10)
	panel.none = HUD.Text(panel, "GameFontHighlight", GREY, "CENTER")
	panel.none:SetPoint("CENTER")
	panel.none:SetWidth(460)
end

function Screens:RefreshTalents()
	local panel, fighter, campaign = self.talentPanel, self.pick, self.campaign
	local trees = Data.talents[fighter.class]
	local points = campaign:Points(fighter)
	panel.title:SetText(trees and ("%s:  %s%d talent %s to spend|r"):format(fighter.name, points > 0 and "|cff66ff66" or "|cffaaaaaa", points, points == 1 and "point" or "points") or "Talents of " .. fighter.name)
	panel.none:SetText(trees and "" or ("The %s trees aren't ready yet. The points %s earns are kept for later."):format(
		Data.fighters[fighter.class].title:lower(), fighter.name))
	local level = Campaign.LevelFor(fighter.xp)
	local needed = Campaign.LEVELS[level + 1]
	panel.progress:SetText(needed and ("Level %d.  Level %d comes in %d more experience: +1 health, +3 aim, 1 talent point."):format(level, level + 1, needed - fighter.xp)
		or ("Level %d, the highest there is."):format(level))
	local other = campaign:NextToTrain(fighter)
	panel.next:SetShown(other ~= nil)
	panel.next:SetText(other and ("Next: %s (+%d)"):format(other.name, campaign:Points(other)) or "")
	for t, tree in ipairs(panel.trees) do
		local def = trees and trees[t]
		local count = 0
		for _, talent in ipairs(def or {}) do if fighter.talents[talent.id] then count = count + 1 end end
		tree.name:SetText(def and def.name .. (count > 0 and ("  |cffffffff%d|r"):format(count) or "") or "")
		for i, node in ipairs(tree.nodes) do
			local talent = def and def[i]
			node.talent = talent
			node:SetShown(talent ~= nil)
			if talent then
				local known, able = fighter.talents[talent.id], campaign:CanLearn(fighter, talent.id)
				node.icon:SetTexture(ICONS .. talent.icon)
				node.icon:SetDesaturated(not known and not able)
				node.icon:SetAlpha((known or able) and 1 or 0.5)
				node.label:SetText(talent.name)
				if known then node.edge:SetColorTexture(1, 0.82, 0) elseif able then node.edge:SetColorTexture(0.2, 0.9, 0.2) else node.edge:SetColorTexture(0.3, 0.3, 0.3) end
				node.label:SetTextColor(unpack(known and GOLD or able and { 0.5, 1, 0.5 } or GREY))
			end
		end
	end
	self:ShowTalent()
end

function Screens:ShowTalent()
	local panel, talent = self.talentPanel, self.hoverTalent
	panel.head:SetText(talent and talent.name or "")
	panel.text:SetText(talent and (talent.grant and "New ability. " or "") .. talent.text
		or Data.talents[self.pick.class] and "Point at a talent to read it, click to learn it. The ability at the foot of each tree needs 3 points above it." or "")
	local able, why = true, nil
	if talent then able, why = self.campaign:CanLearn(self.pick, talent.id) end
	panel.need:SetText(not able and why or "")
end

---------------------------------------------------------------- gear
function Screens:CreateGear()
	local panel = self:CreateSub("Gear")
	self.gearPanel = panel
	panel.slots = {}
	for i, slot in ipairs(Champion.SLOTS) do
		local row = iconRow(panel, 692, 46, function()
			self.campaign:Unequip(self.pick, slot)
			self:Dressed()
		end)
		row:SetPoint("TOPLEFT", 14, -44 - (i - 1) * 50)
		panel.slots[i] = row
	end
	panel.upgrade = HUD.Button(panel.slots[1], "Upgrade", 100, function()
		local item = self.pick.gear.weapon
		self:Open("workshop")
		self.workItem = item
		for _, recipe in ipairs(Data.recipes) do
			if self.campaign:Knows(recipe) and Champion.Fits(recipe, item) then self.recipe = recipe break end
		end
		self:Refresh()
	end)
	panel.upgrade:SetPoint("RIGHT", -10, 0)
	panel.slots[1].side:ClearAllPoints()
	panel.slots[1].side:SetPoint("RIGHT", -122, 0)
	panel.holdTitle = HUD.Text(panel, "GameFontNormal", GOLD)
	panel.holdTitle:SetPoint("TOPLEFT", 16, -206)
	panel.rows = {}
	for i = 1, STASH_ROWS do
		local row = iconRow(panel, 606, 46, function(this)
			if this.item and self.campaign:Equip(self.pick, this.item) then self:Dressed() end
		end)
		row:SetPoint("TOPLEFT", 14, -230 - (i - 1) * 50)
		row.sell = HUD.Button(row, "Sell", 78, function()
			self.campaign:Sell(row.item)
			self:Refresh()
		end)
		row.sell:SetPoint("LEFT", row, "RIGHT", 6, 0)
		panel.rows[i] = row
	end
	panel.empty = HUD.Text(panel, "GameFontHighlight", GREY, "CENTER")
	panel.empty:SetPoint("TOP", 0, -290)
	panel.empty:SetWidth(460)
	panel.more = HUD.Text(panel, "GameFontHighlightSmall", GREY, "CENTER")
	panel.more:SetPoint("BOTTOM", 0, 12)
	panel:EnableMouseWheel(true)
	panel:SetScript("OnMouseWheel", function(_, delta)
		self.subOffset = math.max(0, math.min(#self.campaign.data.stash - STASH_ROWS, self.subOffset - delta))
		self:Refresh()
	end)
end

-- New gear shows on the model at once.
function Screens:Dressed()
	ZC.Wardrobe:Changed(self.pick)
	self:Refresh()
end

local function fillItem(row, item)
	local def = Data.items[item.key]
	row.item = item
	row.icon:SetTexture(itemIcon(item.key))
	row.name:SetText(def.name)
	row.name:SetTextColor(unpack(QUALITY[def.tier]))
	local extra = upgrades(item)
	row.text:SetText(Champion.Describe(def.stats) .. (extra and "   " .. extra or ""))
end

function Screens:RefreshGear()
	local panel, fighter, stash = self.gearPanel, self.pick, {}
	panel.title:SetText("Gear of " .. fighter.name)
	panel.upgrade:SetShown(fighter.gear.weapon ~= nil)
	for i, slot in ipairs(Champion.SLOTS) do
		local row, item = panel.slots[i], fighter.gear[slot]
		shade(row, item ~= nil)
		if item then
			fillItem(row, item)
			row.side:SetText(SLOT_NAMES[slot] .. ", click to take off")
		else
			row.item = nil
			row.icon:SetTexture("Interface\\PaperDoll\\UI-Backpack-EmptySlot")
			row.name:SetText(SLOT_NAMES[slot])
			row.name:SetTextColor(unpack(GREY))
			row.text:SetText("Empty")
			row.side:SetText("")
		end
	end
	for _, item in ipairs(self.campaign.data.stash) do stash[#stash + 1] = item end
	local function rank(item) return (Champion.CanWear(fighter.class, item) and 100 or 0) + Data.items[item.key].tier end
	table.sort(stash, function(a, b)
		if rank(a) ~= rank(b) then return rank(a) > rank(b) end
		return a.id < b.id
	end)
	self.subOffset = math.max(0, math.min(self.subOffset, #stash - STASH_ROWS))
	panel.holdTitle:SetText(("In the zeppelin's hold  (%d)"):format(#stash))
	for i, row in ipairs(panel.rows) do
		local item = stash[i + self.subOffset]
		row:SetShown(item ~= nil)
		if item then
			local wears = Champion.CanWear(fighter.class, item)
			fillItem(row, item)
			shade(row, false, wears and 1 or 0.55)
			row.side:SetText(SLOT_NAMES[Data.items[item.key].slot] .. (wears and "" or ", not for a " .. Data.fighters[fighter.class].title:lower()))
			row.sell:SetText(("Sell %dg"):format(Champion.SELL[Data.items[item.key].tier]))
		end
	end
	panel.empty:SetText(#stash == 0 and "Nothing in the hold. Won missions bring back gear, and dangerous ones bring back better gear." or "")
	panel.more:SetText(#stash > STASH_ROWS and "Scroll for more" or "")
end

---------------------------------------------------------------- story
function Screens:CreateStory()
	local panel = self:CreateSub("Story")
	self.storyPanel = panel
	panel.rows = {}
	for i = 1, Campaign.TRAITS_MAX + 2 do
		local row = iconRow(panel, 692, 46, function() end)
		row:SetPoint("TOPLEFT", 14, -44 - (i - 1) * 50)
		panel.rows[i] = row
	end
	panel.taleTitle = HUD.Text(panel, "GameFontNormal", GOLD)
	panel.taleTitle:SetText("What happened")
	panel.tale = HUD.Text(panel, "GameFontHighlight")
	panel.tale:SetWidth(680)
	if panel.tale.SetSpacing then panel.tale:SetSpacing(5) end
	panel.hint = HUD.Text(panel, "GameFontHighlightSmall", GREY, "CENTER")
	panel.hint:SetPoint("BOTTOM", 0, 14)
	panel.hint:SetWidth(680)
	panel.hint:SetText("Close calls, fire, lost friends and great deeds all leave their mark, good or bad.")
end

function Screens:RefreshStory()
	local panel, fighter = self.storyPanel, self.pick
	local traits = fighter.traits or {}
	panel.title:SetText("The story of " .. Campaign.Called(fighter))
	panel.back:SetText(self.page == "memorial" and "Back to the fallen" or "Back to the crew")
	for i, row in ipairs(panel.rows) do
		local trait = traits[i]
		row:SetShown(trait ~= nil)
		if trait then
			local name, text, def = Champion.Trait(trait)
			shade(row, false)
			row.icon:SetTexture(ICONS .. def.icon)
			row.name:SetText(name)
			row.name:SetTextColor(unpack(Screens.MOODS[def.mood]))
			row.text:SetText(text)
		end
	end
	local top = -56 - #traits * 50
	panel.taleTitle:ClearAllPoints()
	panel.taleTitle:SetPoint("TOPLEFT", 16, top)
	panel.tale:ClearAllPoints()
	panel.tale:SetPoint("TOPLEFT", 16, top - 22)
	local lines, tale = {}, fighter.tale or {}
	for i = max(1, #tale - 11), #tale do
		lines[#lines + 1] = ("|cff999999Day %d%s|r   %s"):format(tale[i].day, tale[i].where and ", " .. tale[i].where or "", tale[i].text)
	end
	panel.tale:SetText(#lines > 0 and table.concat(lines, "\n") or "Nothing worth telling yet. Battles will see to that.")
end

---------------------------------------------------------------- workshop
function Screens:CreateWorkshop(root)
	local page = CreateFrame("Frame", nil, root)
	page:SetAllPoints()
	self.workPage = page
	local list = HUD.Panel(page, 640, 632, 0.88)
	list:SetPoint("TOPLEFT", 14, -48)
	local title = HUD.Text(list, "GameFontNormal", GOLD)
	title:SetPoint("TOPLEFT", 16, -15)
	title:SetText("Weapon upgrades your guild can make")
	self.recipeRows = {}
	for i = 1, 11 do
		local row = iconRow(list, 612, 48, function(this)
			self.recipe, self.workItem = this.recipe, nil
			self:Refresh()
		end)
		row:SetPoint("TOPLEFT", 14, -42 - (i - 1) * 52)
		self.recipeRows[i] = row
	end
	self.recipeOffset = 0
	list:EnableMouseWheel(true)
	list:SetScript("OnMouseWheel", function(_, delta)
		self.recipeOffset = math.max(0, math.min(#Data.recipes - #self.recipeRows, self.recipeOffset - delta * 2))
		self:Refresh()
	end)
	local more = HUD.Text(list, "GameFontHighlightSmall", GREY, "RIGHT")
	more:SetPoint("TOPRIGHT", -16, -16)
	more:SetText("Scroll for more")

	local bench = HUD.Panel(page, 480, 632, 0.9)
	bench:SetPoint("TOPRIGHT", -12, -48)
	bench.title = HUD.Text(bench, "GameFontNormalLarge", GOLD, "CENTER")
	bench.title:SetPoint("TOP", 0, -16)
	bench.text = HUD.Text(bench, "GameFontHighlightSmall", nil, "CENTER")
	bench.text:SetPoint("TOP", 0, -42)
	bench.text:SetWidth(440)
	bench.rows = {}
	for i = 1, 9 do
		local row = iconRow(bench, 452, 48, function(this) self.workItem = this.item self:Refresh() end)
		row:SetPoint("TOPLEFT", 14, -88 - (i - 1) * 52)
		bench.rows[i] = row
	end
	bench.empty = HUD.Text(bench, "GameFontHighlight", GREY, "CENTER")
	bench.empty:SetPoint("CENTER")
	bench.empty:SetWidth(380)
	bench:EnableMouseWheel(true)
	bench:SetScript("OnMouseWheel", function(_, delta) self.offset = math.max(0, self.offset - delta) self:Refresh() end)
	bench.why = HUD.Text(bench, "GameFontHighlightSmall", { 1, 0.6, 0.4 }, "CENTER")
	bench.why:SetPoint("BOTTOM", 0, 54)
	bench.craft = HUD.Button(bench, "Craft", 240, function()
		if self.workItem then self.campaign:Craft(self.recipe, self.workItem) end
		self:Refresh()
	end)
	bench.craft:SetPoint("BOTTOM", 0, 14)
	bench.craft:SetHeight(34)
	self.bench = bench
	page:Hide()
end

function Screens:RefreshWorkshop()
	local campaign, bench = self.campaign, self.bench
	if not (self.recipe and campaign:Knows(self.recipe)) then self.recipe = Data.recipes[1] end
	local recipe = self.recipe
	-- What you can make comes first.
	local order = {}
	for _, pass in ipairs({ true, false }) do
		for _, r in ipairs(Data.recipes) do if campaign:Knows(r) == pass then order[#order + 1] = r end end
	end
	for i, row in ipairs(self.recipeRows) do
		local r = order[i + self.recipeOffset]
		row.recipe = r
		local known = campaign:Knows(r)
		shade(row, r == recipe, known and 1 or 0.55)
		row:SetEnabled(known)
		row.icon:SetTexture(ICONS .. (known and r.icon or "INV_Scroll_03"))
		row.icon:SetDesaturated(not known)
		row.name:SetText(known and r.name or r.name .. "  (not found yet)")
		row.name:SetTextColor(unpack(known and GOLD or GREY))
		row.text:SetText(Champion.Describe(r.stats) .. (known and "" or (". Carried by %s."):format(Data.foes[r.foes].plural)))
		row.side:SetText(known and ("%s\n%s, %d gold"):format(r.craft, r.once and "one mission" or "permanent", campaign:Price(r)) or r.craft)
	end

	bench.title:SetText(recipe.name)
	bench.text:SetText(Champion.Describe(recipe.stats) .. ".\n" .. (recipe.once and "Lasts for the next mission its bearer flies, alongside a permanent upgrade."
		or "Permanent. Each weapon holds one, and a new one replaces the old."))
	local weapons = campaign:Weapons(recipe)
	self.offset = math.max(0, math.min(self.offset, #weapons - #bench.rows))
	local found = false
	for _, entry in ipairs(weapons) do found = found or entry.item == self.workItem end
	if not found then self.workItem = weapons[1] and weapons[1].item end
	for i, row in ipairs(bench.rows) do
		local entry = weapons[i + self.offset]
		row:SetShown(entry ~= nil)
		if entry then
			fillItem(row, entry.item)
			shade(row, entry.item == self.workItem)
			row.text:SetText(upgrades(entry.item) or "No upgrades")
			row.side:SetText(entry.fighter and entry.fighter.name or "In the hold")
		end
	end
	bench.empty:SetText(#weapons == 0 and "No weapon this fits yet. Win missions to find some." or "")
	local able, why = false, nil
	if self.workItem then able, why = campaign:CanCraft(recipe, self.workItem) end
	bench.craft:SetEnabled(able and true or false)
	bench.craft:SetText(("Craft for %d gold"):format(campaign:Price(recipe)))
	bench.why:SetText(why or "")
end
