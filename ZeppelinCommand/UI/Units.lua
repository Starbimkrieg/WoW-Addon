-- Fighters on the board: a 3D model each, or a portrait token when models are unavailable.
local _, ZC = ...
local Camera, Board, Rules = ZC.Camera, ZC.Board, ZC.Rules
local Units = {}
ZC.Units = Units

-- AnimationData IDs.
Units.ANIM = {
	sleep = 100, sit = 97, talk = 60, laugh = 70, flex = 82, point = 84,
	stand = 0, death = 1, run = 5, dead = 6, wound = 9, unarmed = 16, melee = 17, bow = 46,
	cast = 53, omni = 54, roar = 55, cheer = 68,
}
local ANIM = Units.ANIM
Units.LIFT = 1.8 -- how high a flying creature hovers, in height levels
local atan2, pi = math.atan2, math.pi

function Units.Light(scene)
	local function try(method, ...) if scene[method] then pcall(scene[method], scene, ...) end end
	try("ClearFog")
	try("SetLightVisible", true)
	-- A point light has no position here and leaves every model black; it must be directional.
	try("SetLightType", Enum and Enum.ModelLightType and Enum.ModelLightType.Directional or 0)
	try("SetLightAmbientColor", 0.7, 0.7, 0.74)
	try("SetLightDiffuseColor", 1, 0.95, 0.82)
end

function Units:NewScene()
	local ok, scene = pcall(CreateFrame, "ModelScene", nil, Board.frame)
	if ok and scene and scene.CreateActor and scene.SetCameraOrientationByAxisVectors then
		scene:SetAllPoints(Board.frame)
		scene:EnableMouse(false)
		Units.Light(scene)
		return scene
	end
end

function Units:Init()
	-- Bodies still standing from the last battle or the hall stay listed, so that Clear can put them away.
	self.pool, self.views = self.pool or {}, self.views or {}
	if self.probe == nil then self.probe = self:NewScene() or false end
end

local function makeView()
	local view = {}
	view.scene = Units:NewScene()
	if view.scene then
		local ok, actor = pcall(view.scene.CreateActor, view.scene)
		if ok and actor then
			view.actor = actor
			if actor.SetUseCenterForOrigin then actor:SetUseCenterForOrigin(false, false, false) end
		end
	end
	-- Portrait token, used as the fallback.
	local token = CreateFrame("Frame", nil, Board.frame)
	token.ring = token:CreateTexture(nil, "ARTWORK", nil, 0)
	token.ring:SetTexture(ZC.MEDIA .. "dot")
	token.ring:SetAllPoints()
	token.face = token:CreateTexture(nil, "ARTWORK", nil, 1)
	token.face:SetPoint("TOPLEFT", 4, -4)
	token.face:SetPoint("BOTTOMRIGHT", -4, 4)
	view.token = token

	local plate = CreateFrame("Frame", nil, Board.frame)
	plate:SetSize(48, 9)
	plate.back = plate:CreateTexture(nil, "BACKGROUND")
	plate.back:SetAllPoints()
	plate.back:SetColorTexture(0, 0, 0, 0.8)
	plate.health = plate:CreateTexture(nil, "ARTWORK")
	plate.health:SetPoint("TOPLEFT", 1, -1)
	plate.health:SetHeight(7)
	plate.health:SetColorTexture(1, 1, 1)
	plate.absorb = plate:CreateTexture(nil, "ARTWORK", nil, 1)
	plate.absorb:SetPoint("LEFT", plate.health, "RIGHT")
	plate.absorb:SetHeight(7)
	plate.absorb:SetColorTexture(1, 1, 0.75, 0.9)
	plate.ticks = {}
	plate.value = plate:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
	plate.value:SetPoint("LEFT", plate, "RIGHT", 3, 0)
	plate.note = plate:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	plate.note:SetPoint("BOTTOM", plate, "TOP", 0, 3)
	view.plate = plate
	return view
end

-- prop: part of the scenery, kept apart from the units.
function Units:Add(unit, prop)
	local view = table.remove(self.pool) or makeView()
	if prop then self.props[#self.props + 1] = view else self.views[unit.id] = view end
	view.unit = unit
	view.x, view.y, view.height = unit.x, unit.y, self.map.tiles[math.floor(unit.x)][math.floor(unit.y)].height
	view.hp, view.absorb, view.dead = unit.hp, unit.absorb, unit.dead or false
	view.visible = unit.visible and not view.dead
	view.rest, view.restIn, view.targetYaw, view.nearLevel, view.floating = nil, nil, nil, nil
	view.yaw = unit.side == "player" and pi / 4 or -3 * pi / 4
	if unit.status.bound then view.rest = ANIM.sit end
	view.scale = 1
	if view.actor and view.actor.SetScale then pcall(view.actor.SetScale, view.actor, 1) end
	view.alpha, view.loaded, view.age = 1, false, 0
	view.sight, view.serial = nil, nil
	view.lift = unit.status.flying and Units.LIFT or 0
	self:LoadModel(view)
	self:UpdatePlate(view)
	return view
end

-- A thing to look at, such as a totem. prop: { display, x, y, tall, yaw, art }; art is our own picture, used
-- while the model is missing. x and y may lie between tiles.
function Units:AddProp(prop)
	local view = self:Add({ prop = true, display = prop.display, x = prop.x, y = prop.y, def = { tall = prop.tall, art = prop.art },
		side = "prop", hp = 1, maxHp = 1, absorb = 0, visible = true, status = {} }, true)
	view.yaw = prop.yaw or view.yaw
	self:Place(view)
	return view
end

-- Hands every body and plate back.
function Units:Clear()
	self.pool, self.views = self.pool or {}, self.views or {}
	for _, view in ipairs(self.props or {}) do self.views[view] = view end
	self.props = {}
	for _, view in pairs(self.views or {}) do
		if view.scene then view.scene:Hide() end
		if view.own then view.scene, view.actor, view.own = view.own.scene, view.own.actor, nil end
		view.token:Hide()
		view.plate:Hide()
		self.pool[#self.pool + 1] = view
	end
	self.views = {}
end

-- battle may also be the guild hall: anything with a map and units. peaceful: no health bars.
function Units:Load(battle)
	self:Clear()
	self.map, self.peaceful = battle.map, battle.peaceful
	local _, class = UnitClass("player")
	local skirmish = not ZC.Game.campaignBattle and not self.peaceful
	for _, unit in ipairs(battle.units) do
		-- Your own character leads the squad when their class is in it.
		if skirmish and unit.side == "player" and unit.class == class then
			unit.name, unit.isPlayer = UnitName("player"), true
		end
		self:Add(unit)
	end
	-- The totem the squad brought stands at its landing place.
	for _, totem in ipairs(ZC.Data.totems) do
		if totem.id == battle.totem then
			local x, y = 0, 0
			for i = 1, 4 do x, y = x + battle.source.squad[i][1] / 4, y + battle.source.squad[i][2] / 4 end
			self:AddProp({ display = totem.display, x = x, y = y, tall = 1.7, art = "totem" })
		end
	end
	self:Layout()
end

function Units:LoadModel(view)
	local unit, actor = view.unit, view.actor
	view.token.ring:SetVertexColor(unpack(self:Color(unit)))
	local art = unit.def and unit.def.art
	view.token.ring:SetShown(not art)
	if art then
		view.token.face:SetTexture(ZC.MEDIA .. art)
	elseif unit.isPlayer then
		SetPortraitTexture(view.token.face, "player")
	elseif SetPortraitTextureFromCreatureDisplayID then
		pcall(SetPortraitTextureFromCreatureDisplayID, view.token.face, unit.display)
	end
	view.accepted = nil
	if not actor then return end
	local body = self:Borrow(view)
	if body then
		view.accepted = true
		body.actor:SetAlpha(1)
		self:Play(view, ANIM.stand)
		return
	end
	local ok, result
	if unit.isPlayer and actor.SetModelByUnit then
		ok, result = pcall(actor.SetModelByUnit, actor, "player", false, true)
	elseif actor.SetModelByCreatureDisplayID then
		ok, result = pcall(actor.SetModelByCreatureDisplayID, actor, unit.display)
	end
	view.accepted = ok and result ~= false
	actor:SetAlpha(1)
	self:Play(view, view.rest or ANIM.stand)
end

-- A campaign fighter's own dressed body, taken over from the wardrobe.
function Units:Borrow(view)
	local campaign = (ZC.Game.campaignBattle or self.peaceful) and ZC.Game.campaign
	local fighter = campaign and view.unit.side == "player" and campaign:Fighter(view.unit.fighter)
	local body = fighter and ZC.Wardrobe:Body(fighter)
	if not body then return end
	if not view.own then
		view.own = { scene = view.scene, actor = view.actor }
		view.scene:Hide()
	end
	view.scene, view.actor, view.serial = body.scene, body.actor, body.serial
	body.scene:SetParent(Board.frame)
	body.scene:ClearAllPoints()
	body.scene:SetAllPoints(Board.frame)
	return body
end

-- Somebody's real looks became available in the middle of a battle.
function Units:Redress()
	for _, view in pairs(self.views or {}) do
		if view.unit.side == "player" and not view.dead and view.actor then
			local before = view.serial
			if self:Borrow(view) and view.serial ~= before then
				view.accepted, view.loaded, view.age = true, false, 0
				self:Play(view, view.rest or ANIM.stand)
				self:Place(view)
			end
		end
	end
end

-- Creature models come in every size; bring this one to the height its kind should have.
function Units:Size(view)
	local tall, actor = view.unit.def and view.unit.def.tall, view.actor
	if not (tall and actor and actor.SetScale and actor.GetActiveBoundingBox) then return end
	local ok, a, b, low, c, d, high = pcall(actor.GetActiveBoundingBox, actor)
	if not ok then return end
	if type(a) == "table" then low, high = a.z, type(b) == "table" and b.z end -- two vectors in some clients, six numbers in others
	if type(low) ~= "number" or type(high) ~= "number" or high - low < 0.05 then return end
	view.scale = math.max(0.05, math.min(20, tall / (high - low)))
	pcall(actor.SetScale, actor, view.scale)
end

function Units:Color(unit)
	if unit.side == "enemy" then return { 0.82, 0.16, 0.12 } end
	local color = RAID_CLASS_COLORS and RAID_CLASS_COLORS[unit.class]
	if color then return { color.r, color.g, color.b } end
	return { 0.3, 0.75, 0.3 }
end

function Units:Uses3D(view)
	if ZC.db and ZC.db.tokens then return false end
	if not view.actor or not view.accepted then return false end
	return view.loaded or view.age < 4 -- give the client time to stream the model in
end

function Units:Play(view, animation)
	view.animation = animation
	if view.actor then pcall(view.actor.SetAnimation, view.actor, animation) end
end

function Units:PlayOnce(view, animation, seconds)
	self:Play(view, animation)
	view.restIn = seconds or 1
end

function Units:Face(view, x, y)
	local dx, dy = x - view.x, y - view.y
	if dx ~= 0 or dy ~= 0 then view.targetYaw = atan2(dy, dx) end
end

-- Screen position above the head, for plates and floating numbers.
function Units:Head(view)
	local tall = view.unit.def and view.unit.def.tall
	return Board.Point(view.x, view.y, view.height + view.lift, tall and tall + 0.5 or 2.5)
end

function Units:Place(view)
	local board = Board.frame
	local shown = view.visible and view.alpha > 0
	local models = self:Uses3D(view)
	local level = Board:Level(math.floor(view.x + 0.5), math.floor(view.y + 0.5))
	if view.nearLevel then level = math.max(level, view.nearLevel) end
	if view.scene then
		view.scene:SetShown(shown and models)
		if shown and models then
			view.scene:SetFrameLevel(level + 1)
			Camera:Apply(view.scene)
			-- An actor's place is measured in its own scale.
			local x, y, z = Camera:World(view.x, view.y, view.height + view.lift)
			view.actor:SetPosition(x / view.scale, y / view.scale, z / view.scale)
			view.actor:SetYaw(view.yaw)
			view.actor:SetAlpha(view.alpha)
		end
	end
	view.token:SetShown(shown and not models)
	if shown and not models then
		view.token:SetFrameLevel(level + 1)
		view.token:SetAlpha(view.alpha)
		local size = view.unit.def and view.unit.def.art and 2.2 or 1.35
		Board:Stand(view.token, view.x, view.y, view.height + view.lift, size, size)
	end
	local plated = shown and not view.dead and not self.peaceful and not view.unit.prop
	view.plate:SetShown(plated)
	if plated then
		local head = self:Head(view)
		view.plate:ClearAllPoints()
		view.plate:SetPoint("BOTTOM", board, "BOTTOMLEFT", head[1], head[2])
		view.plate:SetFrameLevel(Board:TopLevel() + 2)
	end
end

function Units:Layout()
	for _, view in pairs(self.views) do self:Place(view) end
	for _, view in ipairs(self.props or {}) do self:Place(view) end
end

local NOTES = {
	{ "bound", "|cffffcc33Captive|r" }, { "siphon", "|cffff3322Gathering blood|r" }, { "plague", "|cffff3366Corrupted Blood|r" },
	{ "aflame", "|cffff8833Shielded by flame|r" }, { "reeling", "|cff66ff66Reeling|r" }, { "flying", "|cff88ccffIn the air|r" }, { "fear", "|cffffcc33Afraid|r" }, { "zeal", "|cffffe066Crusader +2|r" }, { "overwatch", "|cff66ccffOverwatch|r" }, { "hunker", "|cff66ff66Hunkered|r" },
	{ "taunt", "|cffff9933Taunted|r" }, { "stealth", "|cff9999aaHidden|r" }, { "immune", "|cffffff99Protected|r" },
	{ "sleep", "|cffaaccffAsleep|r" }, { "presence", "|cffcc99ffPresence of Mind|r" }, { "stun", "|cffffcc33Stunned|r" }, { "root", "|cff66cc44Rooted|r" },
	{ "evade", "|cff66ccffEvading|r" }, { "dot", "|cffbb66ffRotting|r" }, { "chill", "|cff88ccffChilled|r" },
	{ "storm", "|cff8899ffCharged|r" }, { "mortal", "|cffff5544Mortal wound|r" }, { "hot", "|cff66ff66Mending|r" }, { "daze", "|cffffff66Dazed|r" },
}

function Units:UpdatePlate(view)
	local unit, plate = view.unit, view.plate
	local inner = 46
	local total = math.max(unit.maxHp, view.hp + view.absorb)
	plate.health:SetWidth(math.max(0.01, inner * view.hp / total))
	plate.health:SetVertexColor(unpack(self:Color(unit)))
	plate.absorb:SetWidth(math.max(0.01, inner * view.absorb / total))
	plate.absorb:SetShown(view.absorb > 0)
	for i = 1, math.max(#plate.ticks, total - 1) do
		local tick = plate.ticks[i]
		if not tick then
			tick = plate:CreateTexture(nil, "OVERLAY")
			tick:SetColorTexture(0, 0, 0, 0.75)
			tick:SetSize(1, 7)
			plate.ticks[i] = tick
		end
		tick:SetShown(i < total and total <= 30)
		tick:SetPoint("TOPLEFT", plate, "TOPLEFT", 1 + inner * i / total, -1)
	end
	plate.value:SetText(view.hp)
	local note
	for _, entry in ipairs(NOTES) do
		if unit.status[entry[1]] then note = (note and note .. " " or "") .. entry[2] end
	end
	local elite = unit.elite and "|cffff9933" .. ZC.Data.Elite[unit.elite].name .. "|r"
	if elite then note = elite .. (note and " " .. note or "") end
	plate.note:SetText(view.sight or note or "")
end

-- What the fighter under this tile sees, shown above enemies while planning a move.
function Units:SetSight(view, text)
	if view.sight ~= text then
		view.sight = text
		self:UpdatePlate(view)
	end
end

-- Topmost unit whose body is under a board position.
function Units:Pick(px, py)
	local best, bestRank
	for _, view in pairs(self.views) do
		if view.visible and not view.dead then
			local feet, head = Board.Point(view.x, view.y, view.height + view.lift), self:Head(view)
			local half = (head[2] - feet[2]) * 0.24
			if px > feet[1] - half and px < feet[1] + half and py > feet[2] - half * 0.4 and py < head[2] then
				local rank = Board:Rank(view.x, view.y)
				if not bestRank or rank > bestRank then best, bestRank = view.unit, rank end
			end
		end
	end
	return best
end

function Units:Animate(elapsed)
	self:AnimateList(self.views, elapsed)
	self:AnimateList(self.props or {}, elapsed)
end

function Units:AnimateList(list, elapsed)
	for _, view in pairs(list) do
		if view.visible then view.age = view.age + elapsed end -- models only load while shown
		local dirty = false
		if view.actor and not view.loaded and view.age < 6 and view.visible then
			if view.actor.IsLoaded and view.actor:IsLoaded() then
				view.loaded = true
				self:Size(view)
				self:Play(view, view.animation or ANIM.stand)
			end
			dirty = true
		end
		if view.restIn then
			view.restIn = view.restIn - elapsed
			if view.restIn <= 0 then
				view.restIn = nil
				self:Play(view, view.dead and ANIM.dead or view.rest or ANIM.stand)
			end
		end
		if view.targetYaw then
			local turn = (view.targetYaw - view.yaw + pi) % (2 * pi) - pi
			local most = elapsed * 12
			if math.abs(turn) <= most then
				view.yaw, view.targetYaw = view.targetYaw, nil
			else
				view.yaw = view.yaw + (turn > 0 and most or -most)
			end
			dirty = true
		end
		if view.dead and view.visible and not view.restIn then
			view.alpha = math.max(0, view.alpha - elapsed * 0.6)
			if view.alpha == 0 then view.visible = false end
			dirty = true
		end
		if dirty then self:Place(view) end
	end
end
