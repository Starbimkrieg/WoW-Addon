-- Which existing NPC stands in for a guildie, by class, race and sex. IDs are creature displays
-- of class trainers, so everyone is dressed for the job.
local _, ZC = ...
local Data = ZC.Data

-- Keys are race * 10 + sex (2 male, 3 female).
local RACES = { Human = 1, Orc = 2, Dwarf = 3, NightElf = 4, Scourge = 5, Undead = 5, Tauren = 6, Gnome = 7, Troll = 8 }
local DISPLAYS = {
	warrior = { [12] = 3343, [13] = 1300, [22] = 4556, [32] = 3399, [42] = 6071, [53] = 2658, [62] = 2103, [63] = 2113, [72] = 3055, [82] = 4242 },
	paladin = { [12] = 3346, [32] = 3393, [52] = 129405, [53] = 129943 },
	hunter = { [22] = 4560, [32] = 3395, [33] = 3056, [42] = 1703, [43] = 1723, [62] = 2087, [63] = 2112, [82] = 4239, [83] = 1882 },
	rogue = { [12] = 3351, [13] = 1297, [22] = 1886, [32] = 3407, [42] = 1725, [43] = 2231, [52] = 1580, [53] = 1603, [72] = 3113, [82] = 4360 },
	priest = { [12] = 3282, [13] = 3344, [32] = 3401, [33] = 3066, [43] = 1733, [52] = 1579, [73] = 140941, [82] = 4068, [83] = 1897 },
	shaman = { [22] = 4552, [23] = 1878, [32] = 126743, [33] = 140654, [62] = 2102, [63] = 2123, [83] = 4231 },
	mage = { [12] = 5001, [13] = 3292, [52] = 1600, [53] = 1592, [72] = 10216, [73] = 3108, [82] = 10171, [83] = 4524 },
	warlock = { [12] = 3271, [13] = 3345, [22] = 4567, [23] = 1325, [52] = 1581, [72] = 1930 },
	druid = { [42] = 1732, [43] = 2191, [62] = 2106, [63] = 2121 },
}
local ORDER = { "warrior", "rogue", "hunter", "priest", "mage", "warlock", "shaman", "druid", "paladin" }
local DEFAULT = { Alliance = { 1, 4, 3, 7 }, Horde = { 2, 8, 5, 6 } }

function Data.Look(faction, class, race, sex)
	local displays = DISPLAYS[class]
	local id = RACES[race or ""]
	sex = sex == 3 and 3 or 2
	if id then
		local exact = displays[id * 10 + sex] or displays[id * 10 + 5 - sex]
		if exact then return exact end
		for _, other in ipairs(ORDER) do
			if DISPLAYS[other][id * 10 + sex] then return DISPLAYS[other][id * 10 + sex] end
		end
	end
	for _, default in ipairs(DEFAULT[faction] or DEFAULT.Alliance) do
		local display = displays[default * 10 + sex] or displays[default * 10 + 5 - sex]
		if display then return display end
	end
	return select(2, next(displays))
end

---------------------------------------------------------------- mercenaries
-- For small guilds, or none: six strangers a day, the same six until the day changes.
local NAMES = {
	Human = { { "Aldric", "Corwin", "Tobias", "Garrick", "Edmund" }, { "Elsbeth", "Maren", "Rowena", "Isolde", "Tamsin" } },
	Dwarf = { { "Brundin", "Thorgar", "Kelgan", "Dolgrum" }, { "Brynna", "Helga", "Morgra", "Thyra" } },
	NightElf = { { "Theron", "Illarien", "Faelan", "Sylvar" }, { "Lyressa", "Shaliel", "Nyassa", "Elune'a" } },
	Gnome = { { "Fizzlebolt", "Tink", "Wizbin", "Cogsworth" }, { "Pipsy", "Tilla", "Nixie", "Sprocket" } },
	Orc = { { "Grukk", "Morgash", "Drogar", "Kazrak" }, { "Shagra", "Mokka", "Ursha", "Gorza" } },
	Troll = { { "Zanjin", "Rokhal", "Vol'tek", "Jambo" }, { "Zalani", "Shazra", "Mijka", "Tashi" } },
	Scourge = { { "Mortimer", "Crispin", "Lucius", "Barnabas" }, { "Agatha", "Lenore", "Ophelia", "Drusilda" } },
	Tauren = { { "Hoamok", "Tarn", "Brokul", "Kuruk" }, { "Winona", "Nahali", "Aponi", "Mahka" } },
}
local SUFFIX = { "the Bold", "Halfcoin", "of the Coast", "Ironhand", "the Quiet", "Redcap", "Longstride", "the Unlucky" }
local CLASSES = {
	Human = { "warrior", "paladin", "rogue", "priest", "mage", "warlock" }, Dwarf = { "warrior", "paladin", "hunter", "rogue", "priest" },
	NightElf = { "warrior", "hunter", "rogue", "priest", "druid" }, Gnome = { "warrior", "rogue", "mage", "warlock" },
	Orc = { "warrior", "hunter", "rogue", "shaman", "warlock" }, Troll = { "warrior", "hunter", "rogue", "priest", "shaman", "mage" },
	Scourge = { "warrior", "rogue", "priest", "mage", "warlock" }, Tauren = { "warrior", "hunter", "shaman", "druid" },
}
local SIDES = { Alliance = { "Human", "Dwarf", "NightElf", "Gnome" }, Horde = { "Orc", "Troll", "Scourge", "Tauren" } }

function Data.Mercenaries(faction, day)
	local seed = day * 7919 + 17
	local function roll(n)
		seed = (seed * 16807) % 2147483647
		return seed % n + 1
	end
	for _ = 1, 3 do roll(2) end
	local list, used = {}, {}
	while #list < 6 do
		local race = (SIDES[faction] or SIDES.Alliance)[roll(4)]
		local sex = roll(2)
		local first = NAMES[race][sex]
		local name = first[roll(#first)] .. " " .. SUFFIX[roll(#SUFFIX)]
		if not used[name] then
			used[name] = true
			list[#list + 1] = { name = name, class = CLASSES[race][roll(#CLASSES[race])], race = race, sex = sex + 1, hired = true }
		end
	end
	return list
end
