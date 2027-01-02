-- 3D bodies for your fighters, dressed in their real gear where the game lets us see it.
--
-- The client only shows another player's equipment while they are near you. So:
--   1. a guildie who is near is drawn exactly as they stand there;
--   2. a guildie met before wears the items read from them back then;
--   3. everyone else wears their class's dungeon set.
-- For 2 and 3 a body is borrowed from a player and drawn as another race. It keeps the lender's
-- sex, so the sex you don't play needs one passer-by of that sex per session to borrow from.
-- Until then those fighters are shown as an NPC of their class.
local _, ZC = ...
local Data = ZC.Data
local Wardrobe = { bodies = {}, spare = {}, serial = 0 }
ZC.Wardrobe = Wardrobe

local OUTFITS = {
	warrior = { 16731, 16733, 16730, 16736, 16732, 16734, 16735, 16737, 12940, 12602 },
	paladin = { 16727, 16729, 16726, 16723, 16728, 16725, 16722, 16724, 13393 },
	hunter = { 16677, 16679, 16674, 16680, 16678, 16675, 16681, 16676, 12651 },
	rogue = { 16707, 16708, 16721, 16713, 16709, 16711, 16710, 16712, 12940, 12939 },
	priest = { 16693, 16695, 16690, 16696, 16694, 16691, 16697, 16692, 18534 },
	shaman = { 16667, 16669, 16666, 16673, 16668, 16670, 16671, 16672, 11923, 12602 },
	mage = { 16686, 16689, 16688, 16685, 16687, 16682, 16683, 16684, 13937 },
	warlock = { 16698, 16701, 16700, 16702, 16699, 16704, 16703, 16705, 873 },
	druid = { 16720, 16718, 16706, 16716, 16719, 16715, 16714, 16717, 943 },
}
-- The same items by inventory slot: head, shoulder, chest, waist, legs, feet, wrist, hands, weapons.
local ORDER = { 1, 3, 5, 6, 7, 8, 9, 10, 16, 17 }
local SLOTS = { 1, 3, 4, 5, 6, 7, 8, 9, 10, 15, 16, 17, 18, 19 }

local function open(...)
	if not issecretvalue then return true end
	for i = 1, select("#", ...) do if issecretvalue((select(i, ...))) then return false end end
	return true
end
local function try(object, method, ...)
	if object and object[method] then
		local ok, result = pcall(object[method], object, ...)
		if ok then return result ~= false end
	end
	return false
end

---------------------------------------------------------------- who is near
local function isPlayer(unit)
	local ok, yes = pcall(function()
		local exists, player, visible = UnitExists(unit), UnitIsPlayer(unit), UnitIsVisible(unit)
		return open(exists, player, visible) and exists and player and visible
	end)
	return ok and yes or false
end
local function guidOf(unit)
	local guid = UnitGUID(unit)
	if guid and open(guid) then return guid end
end
local function sexOf(unit)
	local sex = UnitSex(unit)
	if sex and open(sex) and (sex == 2 or sex == 3) then return sex end
end

local function near()
	local list = { "player", "target", "mouseover" }
	for i = 1, 4 do list[#list + 1] = "party" .. i end
	if IsInRaid and IsInRaid() then for i = 1, 40 do list[#list + 1] = "raid" .. i end end
	for i = 1, 20 do list[#list + 1] = "nameplate" .. i end
	return list
end

-- A unit that is this guildie, and a unit whose body can be borrowed for this sex.
local function search(guid, sex)
	local own, lender
	for _, unit in ipairs(near()) do
		if isPlayer(unit) then
			if guid and guidOf(unit) == guid then own = own or unit end
			if sexOf(unit) == sex then lender = lender or unit end
		end
	end
	return own, lender
end

---------------------------------------------------------------- races
local races
local function raceID(file)
	if not races then
		races = { Human = 1, Orc = 2, Dwarf = 3, NightElf = 4, Scourge = 5, Undead = 5, Tauren = 6, Gnome = 7, Troll = 8 }
		if C_CreatureInfo and C_CreatureInfo.GetRaceInfo then
			for id = 1, 120 do
				local ok, info = pcall(C_CreatureInfo.GetRaceInfo, id)
				if ok and info and info.clientFileString and not races[info.clientFileString] then races[info.clientFileString] = id end
			end
		end
	end
	return races[file]
end
local USUAL = {
	Alliance = { shaman = "Dwarf", druid = "NightElf", hunter = "NightElf" },
	Horde = { paladin = "Scourge", druid = "Tauren", mage = "Troll", priest = "Scourge", warlock = "Scourge" },
}

---------------------------------------------------------------- clothes
function Wardrobe:Items(person)
	local seen = person.guid and ZC.db.gear and ZC.db.gear[person.guid]
	if seen then return seen.items, true end
	local items = {}
	for i, item in ipairs(OUTFITS[person.class]) do items[ORDER[i]] = item end
	if person.class == "hunter" then items[16], items[18] = nil, items[16] end
	return items, false
end

local function cached(item)
	if not (C_Item and C_Item.IsItemDataCachedByID) then return true end
	local ok, yes = pcall(C_Item.IsItemDataCachedByID, item)
	return not ok or yes
end

-- Clothes go on once the body is there and the game knows the items; until then, keep trying.
function Wardrobe:Dress(body)
	local worn = body.kind ~= "dressed"
	local items = worn and {} or self:Items(body.person)
	items = self:Found(body.person, items)
	local ready = true
	for _, item in pairs(items) do
		if not cached(item) then
			ready = false
			if C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, item) end
		end
	end
	local actor = body.actor
	-- People drawn as they stand keep their own clothes under what they found.
	if worn then try(actor, "Dress") else try(actor, "Undress", true) end
	for _, slot in ipairs(SLOTS) do
		local item = items[slot]
		-- A hunter holds the bow, not the sword on their belt.
		if item and not (slot == 18 and body.person.class ~= "hunter") and not ((slot == 16 or slot == 17) and body.person.class == "hunter" and items[18]) then
			local link = "item:" .. item
			if slot == 16 then try(actor, "TryOn", link, "MAINHANDSLOT")
			elseif slot == 17 then try(actor, "TryOn", link, "SECONDARYHANDSLOT")
			else try(actor, "TryOn", link) end
		end
	end
	try(actor, "SetSheathed", false)
	return ready
end

-- Weapons and armor won in the campaign go over everything else.
function Wardrobe:Found(person, items)
	local gear, out = person.gear or {}, {}
	for slot, item in pairs(items) do out[slot] = item end
	local weapon, chest = gear.weapon and Data.items[gear.weapon.key], gear.chest and Data.items[gear.chest.key]
	if chest then out[5] = chest.item end
	if weapon and weapon.type == "bow" then
		out[16], out[17], out[18] = nil, nil, weapon.item
	elseif weapon then
		out[16] = weapon.item
		if weapon.type ~= "blade" then out[17] = nil end
	end
	return out
end

function Wardrobe:Changed(person)
	local body = self.bodies[person.name]
	if body then body.finished, body.tries, body.wait, body.sure = false, 0, 1, nil end
end

---------------------------------------------------------------- bodies
local function newBody()
	local body = table.remove(Wardrobe.spare)
	if body then return body end
	local scene = ZC.Units:NewScene()
	if not scene then return end
	local ok, actor = pcall(scene.CreateActor, scene)
	if not (ok and actor and actor.SetModelByUnit and actor.TryOn) then return end
	try(actor, "SetUseCenterForOrigin", false, false, false)
	scene:Hide()
	return { scene = scene, actor = actor }
end

-- The body for a fighter or recruit, or nil if there is none to be had yet.
function Wardrobe:Body(person)
	local body = self.bodies[person.name]
	if body and (body.kind == "real" or body.kind == "me") then return body end
	local kind, unit, race
	if person.isPlayer then
		kind, unit = "me", "player"
	else
		local sex = person.sex == 3 and 3 or person.sex == 2 and 2 or UnitSex("player")
		local own, lender = search(person.guid, sex)
		if own then
			kind, unit = "real", own
		elseif body then
			return body
		elseif lender then
			local faction = UnitFactionGroup("player")
			local usual = (USUAL[faction] or USUAL.Alliance)[person.class] or (faction == "Horde" and "Orc" or "Human")
			kind, unit, race = "dressed", lender, raceID(person.race or usual) or raceID(usual)
		end
	end
	if not kind then return end
	local fresh = body or newBody()
	if not fresh then return end
	local worn = kind ~= "dressed"
	local ok = try(fresh.actor, "SetModelByUnit", unit, false, worn, false, true, false, race)
	if not ok then
		if not body then self.spare[#self.spare + 1] = fresh end
		return body
	end
	self.serial = self.serial + 1
	fresh.person, fresh.kind, fresh.serial, fresh.wait, fresh.tries = person, kind, self.serial, 0, 0
	fresh.finished = worn and not next(person.gear or {})
	if not fresh.finished then self:Dress(fresh) end
	self.bodies[person.name] = fresh
	return fresh
end

-- Bodies of people who are no longer shown go back to be reused.
function Wardrobe:Trim(keep)
	for name, body in pairs(self.bodies) do
		if not keep[name] then
			body.scene:Hide()
			self.bodies[name] = nil
			self.spare[#self.spare + 1] = body
		end
	end
end

function Wardrobe:Update(elapsed)
	for _, body in pairs(self.bodies) do
		if not body.finished and body.scene:IsVisible() then
			body.wait = body.wait + elapsed
			if body.wait > 0.4 and (not body.actor.IsLoaded or body.actor:IsLoaded()) then
				body.wait, body.tries = 0, body.tries + 1
				-- Once more after everything is known: clothes put on too early can stay invisible.
				local ready = self:Dress(body)
				if ready then body.sure = (body.sure or 0) + 1 end
				if (body.sure or 0) >= 2 or body.tries >= 15 then body.finished, body.sure = true, nil end
			end
		end
	end
end

---------------------------------------------------------------- reading gear off guildies
local function known(guid)
	local campaign = ZC.Game.campaign
	if campaign then
		for _, fighter in ipairs(campaign.data.roster) do if fighter.guid == guid then return true end end
	end
end

function Wardrobe:Read(unit, guid)
	if guidOf(unit) ~= guid then return end
	local items, count = {}, 0
	for _, slot in ipairs(SLOTS) do
		local ok, item = pcall(GetInventoryItemID, unit, slot)
		if ok and open(item) and type(item) == "number" and item > 0 then items[slot], count = item, count + 1 end
	end
	local gear = ZC.db.gear
	local old = gear[guid]
	-- The server answers in pieces; a later, fuller answer replaces an earlier one.
	if count < 4 or (old and old.session == self.session and count < old.count) then return end
	gear[guid] = { items = items, count = count, when = time and time() or 0, session = self.session }
	for _, body in pairs(self.bodies) do
		if body.person.guid == guid and body.kind == "dressed" then body.finished, body.tries, body.wait, body.sure = false, 0, 0, nil end
	end
	return true
end

-- Someone came into view: borrow their body if one is missing, and note a guildie's gear.
function Wardrobe:See(unit)
	if InCombatLockdown() or not isPlayer(unit) then return end
	local guid = guidOf(unit)
	if not guid or guid == UnitGUID("player") then return end
	local ok, mate = pcall(UnitIsInMyGuild, unit)
	mate = ok and open(mate) and mate or known(guid)
	if mate and ZC.db and CanInspect and NotifyInspect then
		local now = GetTime()
		local asked = self.asked[guid]
		local able, can = pcall(CanInspect, unit)
		if able and open(can) and can and (not asked or now - asked > 300) and now - self.lastAsk > 1.5 and not (InspectFrame and InspectFrame:IsShown()) then
			self.asked[guid], self.lastAsk, self.pending = now, now, { unit = unit, guid = guid }
			pcall(NotifyInspect, unit)
		end
	end
	if ZC.Game.campaign then
		local sex = sexOf(unit)
		for _, fighter in ipairs(ZC.Game.campaign.data.roster) do
			local body = self.bodies[fighter.name]
			if not fighter.isPlayer and (fighter.guid == guid and not (body and body.kind == "real") or not body and sex == (fighter.sex or sex)) then
				if self:Body(fighter) then self.changed = true end
			end
		end
	end
end

function Wardrobe:Answer(guid)
	local pending = self.pending
	if not pending or not open(guid) or guid ~= pending.guid then return end
	local function read()
		local unit = pending.unit
		if guidOf(unit) ~= guid and UnitTokenFromGUID then
			local ok, token = pcall(UnitTokenFromGUID, guid)
			if ok and token and open(token) then unit = token end
		end
		pcall(self.Read, self, unit, guid)
	end
	read()
	if C_Timer and C_Timer.After then C_Timer.After(0.6, read) end
end

function Wardrobe:Count()
	local n = 0
	for _ in pairs(ZC.db.gear) do n = n + 1 end
	return n
end

local events = CreateFrame("Frame")
Wardrobe.events = events
events:RegisterEvent("PLAYER_LOGIN")
events:SetScript("OnEvent", function(_, event, arg)
	if event == "PLAYER_LOGIN" then
		ZC.db.gear = ZC.db.gear or {}
		Wardrobe.session, Wardrobe.asked, Wardrobe.lastAsk = time and time() or 1, {}, -10
		for _, name in ipairs({ "PLAYER_TARGET_CHANGED", "UPDATE_MOUSEOVER_UNIT", "GROUP_ROSTER_UPDATE", "NAME_PLATE_UNIT_ADDED", "INSPECT_READY" }) do
			pcall(events.RegisterEvent, events, name)
		end
	elseif event == "INSPECT_READY" then Wardrobe:Answer(arg)
	elseif event == "PLAYER_TARGET_CHANGED" then Wardrobe:See("target")
	elseif event == "UPDATE_MOUSEOVER_UNIT" then Wardrobe:See("mouseover")
	elseif event == "NAME_PLATE_UNIT_ADDED" and arg and open(arg) then Wardrobe:See(arg)
	elseif event == "GROUP_ROSTER_UPDATE" then
		for i = 1, 4 do Wardrobe:See("party" .. i) end
	end
end)
