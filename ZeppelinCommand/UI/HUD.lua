-- Everything around the board: squad list, abilities, target panel, log and results.
local _, ZC = ...
local Data, Rules = ZC.Data, ZC.Rules
local HUD = {}
ZC.HUD = HUD

local ICONS = "Interface\\Icons\\"
local MAX_RANGE = 14
local GOLD, WHITE, GREY = { 1, 0.82, 0 }, { 1, 1, 1 }, { 0.6, 0.6, 0.6 }

local function panel(parent, width, height, alpha)
	local frame = CreateFrame("Frame", nil, parent, BackdropTemplateMixin and "BackdropTemplate" or nil)
	frame:SetSize(width, height)
	if frame.SetBackdrop then
		frame:SetBackdrop({
			bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
			edgeSize = 14, insets = { left = 3, right = 3, top = 3, bottom = 3 },
		})
		frame:SetBackdropColor(0.05, 0.06, 0.05, alpha or 0.85)
		frame:SetBackdropBorderColor(0.75, 0.62, 0.35)
	end
	frame:EnableMouse(true)
	return frame
end

local function text(parent, font, color, justify)
	local line = parent:CreateFontString(nil, "OVERLAY", font or "GameFontNormalSmall")
	if color then line:SetTextColor(unpack(color)) end
	line:SetJustifyH(justify or "LEFT")
	return line
end

HUD.Panel, HUD.Text = panel, text

local function button(parent, label, width, onClick)
	local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
	b:SetSize(width, 26)
	b:SetText(label)
	b:SetScript("OnClick", onClick)
	return b
end
HUD.Button = button

function HUD:Create(window, game)
	self.game = game
	local root = CreateFrame("Frame", nil, window)
	root:SetAllPoints(ZC.Board.frame)
	root:SetFrameLevel(window:GetFrameLevel() + 200)
	self.root = root

	self.turn = text(root, "GameFontNormalLarge", GOLD, "CENTER")
	self.turn:SetPoint("TOP", 0, -10)
	self.hint = text(root, "GameFontHighlightSmall", nil, "CENTER")
	self.hint:SetPoint("TOP", self.turn, "BOTTOM", 0, -4)
	self.support = text(root, "GameFontHighlightSmall", { 0.6, 0.85, 1 }, "RIGHT")
	self.support:SetPoint("TOPRIGHT", -12, -42)
	self.support:SetWidth(310)

	self:CreateSquad(root)
	self:CreateActions(root)
	self:CreateTarget(root)
	self:CreateResult(root)

	self.log = {}
	for i = 1, 6 do
		local line = text(root, "GameFontHighlightSmall")
		line:SetPoint("BOTTOMLEFT", 12, 12 + (i - 1) * 15)
		line:SetWidth(300)
		if line.SetWordWrap then line:SetWordWrap(false) end
		line:SetAlpha(1.1 - i * 0.14)
		self.log[i] = line
	end

	local left = button(root, "<", 30, function() game:Rotate(1) end)
	left:SetPoint("TOPRIGHT", -50, -10)
	local right = button(root, ">", 30, function() game:Rotate(-1) end)
	right:SetPoint("LEFT", left, "RIGHT", 2, 0)
	self.rotate = text(root, "GameFontHighlightSmall", GREY)
	self.rotate:SetPoint("RIGHT", left, "LEFT", -6, 0)
	self.rotate:SetText("Wheel zooms, dragging moves, Q/E turn")
end

---------------------------------------------------------------- squad list
function HUD:CreateSquad(root)
	self.squad = {}
	for i = 1, 10 do -- five fighters and their companions
		local row = panel(root, 176, 42)
		row:SetPoint("TOPLEFT", 10, -10 - (i - 1) * 45)
		row.name = text(row, "GameFontNormalSmall")
		row.name:SetPoint("TOPLEFT", 9, -7)
		row.class = text(row, "GameFontDisableSmall", nil, "RIGHT")
		row.class:SetPoint("TOPRIGHT", -9, -7)
		row.bar = CreateFrame("StatusBar", nil, row)
		row.bar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
		row.bar:SetStatusBarColor(0.15, 0.7, 0.2)
		row.bar:SetPoint("BOTTOMLEFT", 9, 8)
		row.bar:SetSize(118, 9)
		row.value = text(row.bar, "NumberFontNormalSmall", nil, "CENTER")
		row.value:SetPoint("CENTER")
		row.pips = {}
		for p = 1, 2 do
			local pip = row:CreateTexture(nil, "ARTWORK")
			pip:SetTexture(ZC.MEDIA .. "dot")
			pip:SetSize(12, 12)
			pip:SetPoint("BOTTOMRIGHT", -8 - (2 - p) * 15, 7)
			row.pips[p] = pip
		end
		row:SetScript("OnMouseUp", function() if row.unit then self.game:Select(row.unit) end end)
		self.squad[i] = row
	end
end

-- What the squad brought from the guild hall.
function HUD:SetSupport(battle)
	local lines = { "|cffffd100" .. battle:Objective() .. "|r" }
	for _, id in ipairs(battle.affixes or {}) do lines[#lines + 1] = "|cffff88ff" .. Data.Affix[id].name .. ":|r " .. Data.Affix[id].text end
	for _, totem in ipairs(Data.totems) do if totem.id == battle.totem then lines[#lines + 1] = totem.name .. ": " .. totem.text end end
	local blessing = battle.blessing and Data.blessings[battle.blessing]
	if blessing then lines[#lines + 1] = blessing.name .. ": " .. blessing.text end
	for _, unit in ipairs(battle.units) do if unit.soulstone then lines[#lines + 1] = unit.name .. " carries a Soulstone." end end
	self.support:SetText(table.concat(lines, "\n"))
end

function HUD:UpdateSquad(battle, selected)
	local i = 0
	for _, unit in ipairs(battle.units) do
		if unit.side == "player" and ZC.Units.views[unit.id] then
			i = i + 1
			local row, view = self.squad[i], ZC.Units.views[unit.id]
			row.unit = unit
			row.name:SetText(unit.name)
			row.name:SetTextColor(unpack(ZC.Units:Color(unit)))
			row.class:SetText(view.dead and "Fallen" or unit.def.title)
			row.bar:SetMinMaxValues(0, unit.maxHp)
			row.bar:SetValue(view.hp)
			row.value:SetText(view.hp .. (view.absorb > 0 and " +" .. view.absorb or ""))
			for p, pip in ipairs(row.pips) do
				if p <= unit.ap and battle.side == "player" then pip:SetVertexColor(1, 0.82, 0.2) else pip:SetVertexColor(0.25, 0.25, 0.25) end
			end
			row:Show()
			row:SetAlpha(view.dead and 0.45 or 1)
			if row.SetBackdropBorderColor then
				if unit == selected then row:SetBackdropBorderColor(0.4, 1, 0.4) else row:SetBackdropBorderColor(0.75, 0.62, 0.35) end
			end
		end
	end
	for extra = i + 1, #self.squad do self.squad[extra]:Hide() end
end

---------------------------------------------------------------- abilities
function HUD:CreateActions(root)
	local bar = panel(root, 420, 78)
	bar:SetPoint("BOTTOM", 0, 10)
	self.bar = bar
	bar.title = text(bar, "GameFontNormal")
	bar.title:SetPoint("BOTTOM", bar, "TOP", 0, 4)
	self.buttons = {}
	for i = 1, 8 do
		local b = CreateFrame("Button", nil, bar)
		b:SetSize(48, 48)
		b:SetPoint("LEFT", 14 + (i - 1) * 56, 0)
		b.icon = b:CreateTexture(nil, "ARTWORK")
		b.icon:SetAllPoints()
		b.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
		b.glow = b:CreateTexture(nil, "OVERLAY")
		b.glow:SetTexture("Interface\\Buttons\\CheckButtonHilight")
		b.glow:SetBlendMode("ADD")
		b.glow:SetAllPoints()
		b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
		b.key = text(b, "NumberFontNormalSmall", WHITE)
		b.key:SetPoint("TOPLEFT", 3, -3)
		b.key:SetText(i)
		b.cooldown = text(b, "NumberFontNormalHuge", WHITE, "CENTER")
		b.cooldown:SetPoint("CENTER")
		b:SetScript("OnClick", function() self.game:PressAbility(i) end)
		b:SetScript("OnEnter", function() self:AbilityTooltip(b) end)
		b:SetScript("OnLeave", function() GameTooltip:Hide() end)
		self.buttons[i] = b
	end
	self.endTurn = button(bar, "End Turn", 64, function() self.game:EndTurn() end)
	self.endTurn:SetPoint("RIGHT", -10, 0)
	self.endTurn:SetHeight(48)
end

function HUD:AbilityTooltip(b)
	if not b.ability then return end
	local a = b.ability
	GameTooltip:SetOwner(b, "ANCHOR_TOP")
	GameTooltip:AddLine(a.name, 1, 1, 1)
	local facts = {}
	if a.range and a.range > 1 then facts[#facts + 1] = "Range " .. a.range end
	if a.damage and a.damage[1] < 30 then
		facts[#facts + 1] = a.damage[1] .. "-" .. a.damage[2] .. ((a.nova == "both" and " healing and damage" or (a.kind == "heal" or a.nova == "ally") and " healing") or " damage")
	end
	if a.cooldown and a.cooldown <= 30 then facts[#facts + 1] = a.cooldown .. " turn cooldown" end
	if #facts > 0 then GameTooltip:AddLine(table.concat(facts, ", "), 0.8, 0.8, 0.8) end
	GameTooltip:AddLine(a.text or "", 1, 0.82, 0, true)
	if b.reason then GameTooltip:AddLine(b.reason, 1, 0.3, 0.3) end
	GameTooltip:Show()
end

function HUD:UpdateActions(battle, unit, ability, busy)
	self.bar:SetShown(battle.side == "player" and not battle.over)
	self.bar.title:SetText(unit and unit.name or "")
	if unit then
		self.bar.title:SetTextColor(unpack(ZC.Units:Color(unit)))
		self.bar:SetWidth(28 + math.max(6, #unit.abilities) * 56 + 70)
	end
	for i, b in ipairs(self.buttons) do
		local id = unit and unit.abilities[i]
		b:SetShown(id ~= nil)
		b.ability, b.reason = id and battle:Ability(unit, id), nil
		if id then
			local usable, reason = battle:Usable(unit, id)
			b.reason = reason
			b.icon:SetTexture(ICONS .. b.ability.icon)
			b.icon:SetDesaturated(not usable)
			b.icon:SetAlpha((usable and not busy) and 1 or 0.5)
			b.glow:SetShown(ability == b.ability)
			b.cooldown:SetText((unit.cooldowns[id] or 99) <= 30 and unit.cooldowns[id] or "")
		end
	end
	self.endTurn:SetText(battle.deploying and "Begin" or "End Turn")
	self.endTurn:SetEnabled(not busy or self.game:Deploying())
end

---------------------------------------------------------------- target panel
function HUD:CreateTarget(root)
	local p = panel(root, 232, 330, 0.9)
	p:SetPoint("RIGHT", -10, 10)
	p.title = text(p, "GameFontNormal", GOLD)
	p.title:SetPoint("TOPLEFT", 12, -12)
	p.title:SetWidth(206)
	p.state = text(p, "GameFontHighlightSmall")
	p.state:SetPoint("TOPLEFT", 12, -32)
	p.state:SetWidth(206)
	p.chance = text(p, "GameFontNormalHuge", WHITE)
	p.chance:SetPoint("TOPLEFT", 12, -62)
	p.damage = text(p, "GameFontHighlightSmall", nil, "RIGHT")
	p.damage:SetPoint("TOPRIGHT", -12, -60)
	p.lines = {}
	for i = 1, 9 do
		local label, value = text(p, "GameFontHighlightSmall"), text(p, "GameFontHighlightSmall", nil, "RIGHT")
		label:SetPoint("TOPLEFT", 12, -90 - (i - 1) * 14)
		value:SetPoint("TOPRIGHT", -12, -90 - (i - 1) * 14)
		p.lines[i] = { label, value }
	end
	-- Aim curve: one bar per tile of range.
	p.curveTitle = text(p, "GameFontNormalSmall", GOLD)
	p.curveTitle:SetPoint("BOTTOMLEFT", 12, 96)
	p.curveTitle:SetText("Aim by distance")
	p.axis = p:CreateTexture(nil, "ARTWORK", nil, 2)
	p.axis:SetColorTexture(0.8, 0.8, 0.8, 0.6)
	p.axis:SetSize(206, 1)
	p.axis:SetPoint("BOTTOMLEFT", 12, 68)
	p.bars = {}
	for i = 1, MAX_RANGE do
		local bar = p:CreateTexture(nil, "ARTWORK")
		bar:SetColorTexture(1, 1, 1)
		local number = text(p, "NumberFontNormalSmall", GREY, "CENTER")
		number:SetPoint("BOTTOM", p, "BOTTOMLEFT", 12 + (i - 0.5) * 14.7, 38)
		number:SetText(i)
		p.bars[i] = { bar = bar, number = number }
	end
	p.confirm = button(p, "Confirm", 130, function() self.game:Confirm() end)
	p.confirm:SetPoint("BOTTOMLEFT", 10, 9)
	p.cancel = button(p, "Cancel", 76, function() self.game:Cancel() end)
	p.cancel:SetPoint("BOTTOMRIGHT", -10, 9)
	self.target = p
	p:Hide()
end

local STATES = {
	cover = { "Target is in cover", { 1, 0.6, 0.3 } },
	flanked = { "FLANKED: cover bypassed, crits likely", { 0.4, 1, 0.4 } },
	open = { "Target is in the open, crits likely", { 0.4, 1, 0.4 } },
	melee = { "Melee ignores cover", { 0.9, 0.9, 0.9 } },
}

function HUD:ShowTarget(ability, target, odds, prompt)
	local p = self.target
	p:Show()
	p.title:SetText(target and (ability.name .. ": " .. target.name) or ability.name)
	for _, line in ipairs(p.lines) do line[1]:SetText("") line[2]:SetText("") end
	p.chance:SetText("")
	p.damage:SetText(ability.damage and ability.damage[1] < 30 and ability.damage[1] .. "-" .. ability.damage[2]
		.. ((ability.kind == "heal" or ability.nova == "ally") and " healing" or " damage") or "")
	if odds then
		local state, shown = STATES[odds.state], 0
		p.state:SetText(state[1])
		p.state:SetTextColor(unpack(state[2]))
		p.chance:SetText(odds.chance .. "%")
		p.damage:SetText(p.damage:GetText() .. "\n" .. odds.crit .. "% crit")
		for _, part in ipairs(odds.parts) do
			local line = part[2] ~= 0 and p.lines[shown + 1]
			if line then
				shown = shown + 1
				line[1]:SetText(part[1])
				line[2]:SetText((part[2] > 0 and shown > 1 and "+" or "") .. part[2])
				local good = part[2] > 0
				line[2]:SetTextColor(good and 0.5 or 1, good and 1 or 0.45, good and 0.5 or 0.4)
			end
		end
	else
		p.state:SetText(prompt or "")
		p.state:SetTextColor(0.9, 0.9, 0.9)
	end
	local curve = ability.curve
	p.curveTitle:SetShown(curve ~= nil)
	p.axis:SetShown(curve ~= nil)
	for i, slot in ipairs(p.bars) do
		local shown = curve ~= nil and i <= ability.range
		slot.bar:SetShown(shown)
		slot.number:SetShown(shown)
		if shown then
			local value = Rules.CurveAt(curve, i)
			local height = math.max(1, math.abs(value) * 0.52)
			slot.bar:ClearAllPoints()
			slot.bar:SetPoint(value >= 0 and "BOTTOM" or "TOP", p, "BOTTOMLEFT", 12 + (i - 0.5) * 14.7, 68)
			slot.bar:SetSize(11, height)
			local here = odds and odds.distance == i
			if here then slot.bar:SetVertexColor(1, 0.85, 0.2)
			elseif value >= 0 then slot.bar:SetVertexColor(0.25, 0.7, 0.3)
			else slot.bar:SetVertexColor(0.7, 0.25, 0.2) end
			slot.number:SetTextColor(unpack(here and GOLD or GREY))
		end
	end
	p.confirm:SetEnabled(target ~= nil or prompt == nil)
end

function HUD:HideTarget() self.target:Hide() end

---------------------------------------------------------------- log, turns, results
local COLORS = { good = { 0.5, 1, 0.5 }, bad = { 1, 0.35, 0.3 }, warn = { 1, 0.75, 0.3 } }

function HUD:Log(message, color)
	for i = #self.log, 2, -1 do
		self.log[i]:SetText(self.log[i - 1]:GetText() or "")
		self.log[i]:SetTextColor(self.log[i - 1]:GetTextColor())
	end
	self.log[1]:SetText(message)
	self.log[1]:SetTextColor(unpack(COLORS[color] or WHITE))
end

function HUD:ClearLog() for _, line in ipairs(self.log) do line:SetText("") end end

function HUD:SetTurn(side, round, deploying)
	self.turn:SetText(deploying and "Place your squad" or side == "player" and "Your turn  -  Round " .. round or "Enemy activity")
	self.turn:SetTextColor(unpack(side == "player" and GOLD or { 1, 0.3, 0.25 }))
end

function HUD:SetHint(message) self.hint:SetText(message or "") end

function HUD:CreateResult(root)
	local p = panel(root, 480, 300, 0.95)
	p:SetPoint("CENTER", 0, 30)
	p.title = text(p, "GameFontNormalHuge", GOLD, "CENTER")
	p.title:SetPoint("TOP", 0, -24)
	p.body = text(p, "GameFontHighlight", nil, "CENTER")
	p.body:SetPoint("TOP", 0, -66)
	p.body:SetWidth(450)
	p.again = button(p, "New Battle", 170, function() self.game:AfterBattle() end)
	p.again:SetPoint("BOTTOM", 0, 20)
	self.result = p
	p:Hide()
end

-- report: what the campaign booked, or nil for a skirmish.
function HUD:ShowResult(battle, report)
	local p, s = self.result, battle.stats
	local won = battle.over == "victory"
	p.title:SetText(won and "Victory" or "The squad is lost")
	local fallen = {}
	for _, unit in ipairs(battle.units) do
		if unit.side == "player" and unit.dead and not unit.owner and not unit.guest then fallen[#fallen + 1] = unit.name end
	end
	local lines = {
		won and (battle.boss and Data.bosses[battle.boss].name .. " is slain." or ("The %s %s are driven back."):format(battle.tribe, Data.foes[battle.foes].plural)) or "No one came back to the zeppelin.",
		"",
		("Rounds: %d     Enemies slain: %d"):format(battle.round, s.kills),
		("Attacks landed: %d of %d     Damage dealt: %d"):format(s.hits, s.shots, s.damage),
		"",
		#fallen > 0 and "|cffff5544Dead forever: " .. table.concat(fallen, ", ") .. "|r" or "|cff88ff88Everyone made it home.|r",
	}
	if report then
		if report.joined then lines[#lines + 1] = "|cff88ff88" .. report.joined .. " joins your crew|r" end
		if report.clues and won then lines[#lines + 1] = ("|cffcc99ffClues to %s's lair: +%d|r"):format(Data.bosses[self.game.campaign.data.boss].short, report.clues) end
		lines[#lines + 1] = ""
		lines[#lines + 1] = (report.gold > 0 and "|cffffd100+" .. report.gold .. " gold|r     " or "")
			.. (report.dread > 0 and "|cffff5544Dread +" .. report.dread .. "|r" or "|cff88ff88Dread " .. report.dread .. "|r")
		if report.item then lines[#lines + 1] = "|cff66bbffFound: " .. Data.items[report.item].name .. "|r" end
		if report.recipe then lines[#lines + 1] = "|cffffd100Recipe learned: " .. ZC.Champion.Recipe[report.recipe].name .. "|r" end
		for _, entry in ipairs(report.raised) do
			lines[#lines + 1] = ("|cff88ff88%s reaches level %d: +%d talent %s|r"):format(entry.name, entry.level, entry.points, entry.points == 1 and "point" or "points")
		end
		for _, entry in ipairs(report.stories or {}) do
			lines[#lines + 1] = ("%s%s: %s|r"):format(entry.mood == "bad" and "|cffff7766" or entry.mood == "mixed" and "|cffffcc66" or "|cff88ff88", entry.name, entry.trait)
		end
		for _, entry in ipairs(report.wounded) do
			lines[#lines + 1] = ("|cffffbb66%s needs %d days to recover|r"):format(entry.name, entry.days)
		end
	end
	p.again:SetText(report and "Back to the zeppelin" or "New Battle")
	p:SetHeight(150 + #lines * 14)
	p.body:SetText(table.concat(lines, "\n"))
	p:Show()
end
