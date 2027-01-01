-- A small stand-in for the WoW UI: frames, anchors, draw order, and a ModelScene with a real
-- projection. Enough to drive the whole addon and to dump what would be on screen.
local clock, all = 0, {}
MOCK = { all = all, scale = 0.71, mouse = { 0, 0 }, combat = false, models = true, project = "pixels", axis = -1 }
local noop = function() end
local Region = {}
local function class(base) local c = setmetatable({}, { __index = base }); c.__index = c; return c end

function Region:SetSize(w, h) self.w, self.h = w, h end
function Region:SetWidth(w) self.w = w end
function Region:SetHeight(h) self.h = h end
function Region:ClearAllPoints() self.points = {} end
function Region:SetPoint(p, a, b, c, d)
	local rel, rp, x, y
	if type(a) == "table" then
		if type(b) == "string" then rel, rp, x, y = a, b, c, d else rel, rp, x, y = a, p, b, c end
	elseif type(a) == "string" then error("named anchors not mocked")
	else rel, rp, x, y = self.parent, p, a, b end
	self.points[p] = { rel, rp, x or 0, y or 0 }
end
function Region:SetAllPoints(rel)
	rel = rel or self.parent
	self.points = { TOPLEFT = { rel, "TOPLEFT", 0, 0 }, BOTTOMRIGHT = { rel, "BOTTOMRIGHT", 0, 0 } }
end
local function frac(p) return p:find("LEFT") and 0 or p:find("RIGHT") and 1 or 0.5, p:find("BOTTOM") and 0 or p:find("TOP") and 1 or 0.5 end
function Region:Rect()
	if self.root then return 0, 0, self.w, self.h end
	local x0, y0, x1, y1
	local xs, ys = {}, {}
	for p, a in pairs(self.points) do
		local l, b, w, h = a[1]:Rect()
		local fx, fy = frac(a[2])
		local mx, my = frac(p)
		xs[mx], ys[my] = l + w * fx + a[3], b + h * fy + a[4]
	end
	local tw = self.isText and self:GetStringWidth()
	local w, h = self.w or tw or 0, self.h or (self.isText and self:TextHeight()) or 0
	assert(next(xs), "region without an anchor was measured")
	if xs[0] and xs[1] then x0, w = xs[0], xs[1] - xs[0] elseif xs[0] then x0 = xs[0] elseif xs[1] then x0 = xs[1] - w else x0 = xs[0.5] - w / 2 end
	if ys[0] and ys[1] then y0, h = ys[0], ys[1] - ys[0] elseif ys[0] then y0 = ys[0] elseif ys[1] then y0 = ys[1] - h else y0 = ys[0.5] - h / 2 end
	return x0, y0, w, h
end
function Region:GetSize() local _, _, w, h = self:Rect() return w, h end
function Region:GetWidth() return (self:GetSize()) end
function Region:GetHeight() return select(2, self:GetSize()) end
function Region:GetLeft() return (self:Rect()) end
function Region:GetBottom() return select(2, self:Rect()) end
function Region:Show() self.hidden = nil end
function Region:Hide() self.hidden = true end
function Region:SetShown(s) assert(s == true or s == false or s == nil); self.hidden = not s end
function Region:IsShown() return not self.hidden end
function Region:SetAlpha(a) assert(type(a) == "number"); self.alpha = a end
function Region:GetEffectiveScale() return MOCK.scale end

local Texture = class(Region)
function Texture:SetTexture(t) self.file, self.solid = t, nil end
function Texture:SetColorTexture(r, g, b, a) self.solid, self.file = { r, g, b, a or 1 }, nil end
function Texture:SetVertexColor(r, g, b, a) assert(r and g and b); self.tint = { r, g, b, a or 1 } end
function Texture:SetVertexOffset(i, x, y) assert(x == x and y == y, "NaN vertex"); self.offsets[i] = { x, y } end
function Texture:SetBlendMode(m) self.blend = m end
function Texture:SetTexCoord(...) self.coord = { ... } end
function Texture:SetRotation(a) self.angle = a end
Texture.SetDesaturated, Texture.SetSnapToPixelGrid, Texture.SetTexelSnappingBias = function(s, d) s.grey = d end, noop, noop

local Text = class(Region)
Text.isText = true
local SIZES = { GameFontNormalHuge = 20, NumberFontNormalHuge = 24, GameFontNormalLarge = 16, GameFontNormal = 12, GameFontHighlight = 12 }
function Text:SetText(t) self.text = t ~= nil and tostring(t) or nil end
function Text:GetText() return self.text end
function Text:SetTextColor(r, g, b, a) assert(r and g and b); self.tint = { r, g, b, a or 1 } end
function Text:GetTextColor() local t = self.tint or { 1, 1, 1, 1 } return t[1], t[2], t[3], t[4] end
function Text:SetJustifyH(j) self.justify = j end
Text.SetWordWrap = noop
function Text:GetStringWidth()
	local plain = (self.text or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
	local widest = 0
	for line in (plain .. "\n"):gmatch("(.-)\n") do widest = math.max(widest, #line) end
	return widest * self.size * 0.52
end
function Text:TextHeight() return self.size * 1.15 * (1 + select(2, (self.text or ""):gsub("\n", ""))) end

local Frame = class(Region)
local order = 0
local function region(kind, parent, extra)
	order = order + 1
	local r = setmetatable({ parent = parent, points = {}, order = order }, kind)
	for k, v in pairs(extra or {}) do r[k] = v end
	parent.regions[#parent.regions + 1] = r
	return r
end
function Frame:CreateTexture(_, layer, _, sub) return region(Texture, self, { layer = layer or "ARTWORK", sub = sub or 0, offsets = {} }) end
function Frame:CreateFontString(_, layer, font) return region(Text, self, { layer = layer or "ARTWORK", sub = 0, size = SIZES[font] or 10, tint = (font or ""):find("Normal") and not (font or ""):find("Number") and { 1, .82, 0, 1 } or { 1, 1, 1, 1 } }) end
function Frame:SetFrameLevel(l) assert(l >= 0 and l < 10000); self.level = l end
function Frame:SetParent(parent)
	for i, child in ipairs(self.parent.children) do if child == self then table.remove(self.parent.children, i) break end end
	self.parent = parent
	parent.children[#parent.children + 1] = self
end
function Frame:IsVisible()
	local f = self
	while f do if f.hidden then return false end f = f.parent end
	return true
end
function Frame:GetFrameLevel() return self.level end
function Frame:SetScript(n, f) self.scripts[n] = f end
function Frame:IsMouseOver()
	local l, b, w, h = self:Rect()
	local x, y = MOCK.mouse[1], MOCK.mouse[2]
	return x >= l and x <= l + w and y >= b and y <= b + h
end
function Frame:SetText(t) self.label:SetText(t) end
function Frame:SetEnabled(e) assert(e == true or e == false); self.disabled = not e end
function Frame:SetBackdropBorderColor(...) self.border = { ... } end
function Frame:SetBackdrop() self.backdrop = true end
function Frame:SetPropagateKeyboardInput(p) assert(not MOCK.combat, "protected in combat"); self.propagate = p end
function Frame:SetMinMaxValues(_, m) self.most = m end
function Frame:SetValue(v) self.value = v end
function Frame:SetScale(s) self.scale = s end
function Frame:SetStatusBarColor(...) self.barColor = { ... } end
for _, n in ipairs({ "SetClipsChildren", "EnableMouse", "EnableMouseWheel", "SetFrameStrata", "SetToplevel", "SetMovable",
	"SetClampedToScreen", "RegisterForDrag", "EnableKeyboard", "SetBackdropColor", "SetHighlightTexture", "SetStatusBarTexture",
	"RegisterEvent" }) do Frame[n] = noop end

local Actor = {}
Actor.__index = Actor
function Actor:SetPosition(x, y, z) self.pos = { x, y, z } end
function Actor:SetYaw(y) assert(y == y); self.yaw = y end
function Actor:SetAlpha(a) self.alpha = a end
function Actor:SetAnimation(a) assert(type(a) == "number"); self.anim = a end
function Actor:SetModelByCreatureDisplayID(d) assert(type(d) == "number"); self.display = d; return MOCK.models end
function Actor:SetModelByUnit(u, _, worn, _, _, _, race)
	assert(MOCK.units[u], "no such unit " .. tostring(u))
	self.display, self.sex, self.race, self.worn = u, MOCK.units[u].sex, race, worn and "own" or {}
	return MOCK.models
end
function Actor:Dress() self.worn = {} end
function Actor:Undress() self.worn = {} end
function Actor:TryOn(link, hand) assert(link:match("^item:%d+$")) assert(type(self.worn) == "table") self.worn[#self.worn + 1] = tonumber(link:match("%d+")) end
function Actor:SetSheathed() end
function Actor:IsLoaded() return MOCK.models end
Actor.SetUseCenterForOrigin = noop
local Scene = class(Frame)
function Scene:CreateActor() self.actor = setmetatable({}, Actor) return self.actor end
function Scene:SetCameraFieldOfView(f) self.fov = f end
function Scene:SetCameraPosition(x, y, z) self.cam = { x, y, z } end
function Scene:SetCameraOrientationByAxisVectors(...) self.axes = { ... } end
function Scene:SetLightType(t) self.lightType = t end
function Scene:SetLightDirection(x, y, z) assert(z < 0, "lit from below"); self.light = { x, y, z } end
Scene.SetCameraNearClip, Scene.SetCameraFarClip = noop, noop
function Scene:Project3DPointTo2D(x, y, z)
	if MOCK.project == "none" then return end
	local a, c = self.axes, self.cam
	local d = { x - c[1], y - c[2], z - c[3] }
	local function dot(i) return d[1] * a[i] + d[2] * a[i + 1] + d[3] * a[i + 2] end
	local w, h = self:GetSize()
	w, h = w * MOCK.scale, h * MOCK.scale
	-- Deliberately not the addon's own guess: vertical field of view here.
	local k = h / 2 / math.tan(self.fov / 2)
	-- As seen in the 1.60.1 client: the "right" vector is really the left one.
	return w / 2 + MOCK.axis * dot(4) / dot(1) * k, h / 2 + dot(7) / dot(1) * k, 0.5
end

function CreateFrame(kind, name, parent)
	parent = parent or UIParent
	order = order + 1
	local f = setmetatable({ kind = kind, parent = parent, points = {}, regions = {}, children = {}, scripts = {},
		level = parent and parent.level + 1 or 0, order = order }, kind == "ModelScene" and Scene or Frame)
	if parent then parent.children[#parent.children + 1] = f end
	if kind == "Button" then f.label = f:CreateFontString(nil, "OVERLAY", "GameFontNormal") f.label:SetPoint("CENTER") end
	if name then _G[name] = f end
	all[#all + 1] = f
	return f
end
UIParent = CreateFrame("Frame"); UIParent.root, UIParent.w, UIParent.h = true, 1365, 768
BackdropTemplateMixin = {}
GameTooltip = CreateFrame("Frame"); GameTooltip:SetPoint("CENTER"); GameTooltip.SetOwner, GameTooltip.AddLine = noop, function(_, t) assert(t) end
RAID_CLASS_COLORS = { WARRIOR = { r = .78, g = .61, b = .43 }, HUNTER = { r = .67, g = .83, b = .45 }, MAGE = { r = .25, g = .78, b = .92 }, PRIEST = { r = 1, g = 1, b = 1 } }
SOUNDKIT, SlashCmdList = { RAID_WARNING = 1 }, {}
PlaySound = noop
unpack = unpack or table.unpack
function UnitClass() return "Mage", "MAGE" end
function UnitName() return "Erikk" end
MOCK.units = { player = { guid = "Player-1-99", sex = 3 } }
MOCK.now = 100
function GetTime() return MOCK.now end
function time() return 1000 + MOCK.now end
function UnitExists(u) return MOCK.units[u] ~= nil end
function UnitIsPlayer(u) return not MOCK.units[u].npc end
function UnitIsVisible() return true end
function UnitGUID(u) return MOCK.units[u] and MOCK.units[u].guid end
function UnitIsInMyGuild(u) return MOCK.units[u].mate end
function CanInspect() return true end
function NotifyInspect(u) MOCK.inspected = u end
function GetInventoryItemID(u, slot) return MOCK.units[u].items and MOCK.units[u].items[slot] end
function MOCK.fire(event, ...) for _, f in ipairs(MOCK.all) do if f.scripts.OnEvent then f.scripts.OnEvent(f, event, ...) end end end
C_Timer = { After = function(_, run) run() end }
function UnitRace() return "Gnome", "Gnome" end
function UnitSex(u) return MOCK.units[u or "player"].sex end
MOCK.guild = {}
local races, classes = { "Human", "Dwarf", "NightElf", "Gnome" }, { "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "MAGE", "WARLOCK", "DRUID" }
local first = { "Ael", "Bor", "Cyn", "Dar", "Eth", "Fen", "Gal", "Hro" }
for i = 1, 40 do MOCK.guild[i] = { first[i % 8 + 1] .. ({ "win", "dor", "ra", "mund", "iel" })[i % 5 + 1] .. "-Dreamscythe", 60 - i, i % 3 == 0, classes[i % 8 + 1], "Player-1-" .. i, races[i % 4 + 1], i % 2 + 2 } end
MOCK.guild[41] = { "Erikk-Dreamscythe", 60, true, "MAGE", "Player-1-99", "Gnome", 3 }
function IsInGuild() return #MOCK.guild > 0 end
function GetNumGuildMembers() return #MOCK.guild end
function GetGuildRosterInfo(i) local g = MOCK.guild[i] return g[1], "Member", 3, g[2], g[4], "Zone", "", "", g[3], 0, g[4], 0, 0, false, false, 4, g[5] end
function GetPlayerInfoByGUID(guid) for _, g in ipairs(MOCK.guild) do if g[5] == guid then return g[4], g[4], g[6], g[6], g[7], g[1], "" end end end
C_GuildInfo = { GuildRoster = function() end }
C_Map = { GetMapArtLayers = function() end, GetMapArtLayerTextures = function() end }
function UnitFactionGroup() return "Alliance" end
function InCombatLockdown() return MOCK.combat end
function GetCursorPosition() return MOCK.mouse[1] * MOCK.scale, MOCK.mouse[2] * MOCK.scale end
function GetMouseFoci() return { MOCK.focus } end
function SetPortraitTexture(t) t:SetTexture("portrait") end
function SetPortraitTextureFromCreatureDisplayID(t) t:SetTexture("portrait") end
function GetBuildInfo() return "1.60.2", "71567", "Dec 17 2026", 16002 end

---------------------------------------------------------------- dump draw list
local LAYERS = { BACKGROUND = 0, BORDER = 1, ARTWORK = 2, OVERLAY = 3 }
function MOCK.dump()
	local out = {}
	local function walk(f, alpha)
		if f.hidden then return end
		alpha = alpha * (f.alpha or 1)
		out[#out + 1] = { key = f.level * 1e4 + f.order * 1e-3, frame = f, alpha = alpha }
		for _, c in ipairs(f.children) do walk(c, alpha) end
	end
	walk(UIParent, 1)
	table.sort(out, function(a, b) return a.key < b.key end)
	local lines = {}
	local function put(...) local t = { ... } for i, v in ipairs(t) do t[i] = tostring(v) end lines[#lines + 1] = table.concat(t, "\t") end
	for _, e in ipairs(out) do
		local f = e.frame
		if f.backdrop or (f.kind == "Button" and f.label.text) then local l, b, w, h = f:Rect() local c = f.border or { .75, .62, .35 } put("panel", l, b, w, h, c[1], c[2], c[3], e.alpha) end
		if f.kind == "StatusBar" then local l, b, w, h = f:Rect() put("rect", l, b, w * f.value / f.most, h, f.barColor[1], f.barColor[2], f.barColor[3], 1) end
		if f.actor and f.actor.pos then
			local p = f.actor.pos
			local x, y = f:Project3DPointTo2D(p[1], p[2], p[3])
			local _, y2 = f:Project3DPointTo2D(p[1], p[2], p[3] + 2)
			local fx, fy = f:Project3DPointTo2D(p[1] + math.cos(f.actor.yaw) * .8, p[2] + math.sin(f.actor.yaw) * .8, p[3])
			local l, b = f:Rect()
			local s = MOCK.scale
			put("actor", l + x / s, b + y / s, b + y2 / s, l + fx / s, b + fy / s, f.actor.display, e.alpha * (f.actor.alpha or 1), f.actor.anim)
		end
		table.sort(f.regions, function(a, b)
			local ka, kb = LAYERS[a.layer] * 100 + a.sub, LAYERS[b.layer] * 100 + b.sub
			if ka ~= kb then return ka < kb end
			return a.order < b.order
		end)
		for _, r in ipairs(f.regions) do
			if not r.hidden and (r.file or r.solid or (r.text and r.text ~= "")) then
				local l, b, w, h = r:Rect()
				local t = r.tint or { 1, 1, 1, 1 }
				local a = e.alpha * (r.alpha or 1)
				if r.isText then
					local j = r.justify == "RIGHT" and "r" or r.justify == "CENTER" and "m" or "l"
					put("text", l, b, w, h, t[1], t[2], t[3], a, r.size, j, (r.text:gsub("\n", "\\n")))
				else
					local o = r.offsets
					local function off(i) local q = o[i] or { 0, 0 } return q end
					local s = r.solid or { 1, 1, 1, 1 }
					put("quad", r.file or "solid", r.blend or "BLEND", t[1] * s[1], t[2] * s[2], t[3] * s[3], t[4] * s[4] * a,
						l + off(1)[1], b + h + off(1)[2], l + off(2)[1], b + off(2)[2], l + w + off(3)[1], b + h + off(3)[2], l + w + off(4)[1], b + off(4)[2])
				end
			end
		end
	end
	return table.concat(lines, "\n")
end
function MOCK.load(root)
	local ZC = {}
	for line in io.lines(root .. "/ZeppelinCommand/ZeppelinCommand.toc") do
		line = line:gsub("%s+$", "")
		if line:find("%.lua$") then assert(loadfile(root .. "/ZeppelinCommand/" .. line:gsub("\\", "/")))("ZeppelinCommand", ZC) end
	end
	for _, f in ipairs(all) do if f.scripts.OnEvent then f.scripts.OnEvent(f, "ADDON_LOADED", "ZeppelinCommand") end end
	MOCK.fire("PLAYER_LOGIN")
	return ZC
end
function MOCK.tick(ZC, seconds)
	for _ = 1, math.ceil(seconds * 30) do ZC.Game.window.scripts.OnUpdate(ZC.Game.window, 1 / 30) end
end
