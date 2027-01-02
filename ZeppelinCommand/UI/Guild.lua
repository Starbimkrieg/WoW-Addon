-- Reads your real guild list and turns it into possible recruits.
local _, ZC = ...
local Data = ZC.Data
local Guild = { members = {} }
ZC.Guild = Guild

-- Some game values can't be read by addons at certain moments; skip those members then.
local function readable(...)
	if not issecretvalue then return true end
	for i = 1, select("#", ...) do if issecretvalue((select(i, ...))) then return false end end
	return true
end

local function origin(guid)
	if not guid or not GetPlayerInfoByGUID then return end
	local ok, _, _, _, race, sex = pcall(GetPlayerInfoByGUID, guid)
	if ok and readable(race, sex) and race and race ~= "" then return race, sex end
end

function Guild:Request()
	if not IsInGuild() then return end
	if C_GuildInfo and C_GuildInfo.GuildRoster then C_GuildInfo.GuildRoster() elseif GuildRoster then GuildRoster() end
end

function Guild:Scan()
	self.members = {}
	if not IsInGuild() then return end
	local me = UnitName("player")
	for i = 1, GetNumGuildMembers() or 0 do
		local name, _, _, level, _, _, _, _, online, _, class, _, _, _, _, _, guid = GetGuildRosterInfo(i)
		if readable(name, level, online, class, guid) and name and class and Data.fighters[class:lower()] then
			local short = name:match("^[^%-]+")
			if short ~= me then
				local race, sex = origin(guid)
				self.members[#self.members + 1] = { name = short, class = class:lower(), level = level or 1,
					online = online and true or false, guid = guid, race = race, sex = sex }
			end
		end
	end
	table.sort(self.members, function(a, b)
		if a.level ~= b.level then return a.level > b.level end
		return a.name < b.name
	end)
end

-- The client learns some guildies' race only after a while; fill it in when it does.
function Guild:Complete(fighter)
	if fighter.race or not fighter.guid then return end
	fighter.race, fighter.sex = origin(fighter.guid)
end

function Guild:Me()
	local _, class = UnitClass("player")
	local _, race = UnitRace("player")
	class = class and class:lower()
	return { name = UnitName("player"), class = Data.fighters[class] and class or "warrior", race = race, sex = UnitSex("player") }
end
