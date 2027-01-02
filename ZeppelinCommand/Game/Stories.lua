-- What battles make of people: quirks, fears, friendships and rivalries, and the tale each fighter collects.
-- The battle counts deeds (unit.deeds); after it, Campaign:Stories turns them into traits. Champion.Bonus and
-- Rules.HitChance make the traits count.
local _, ZC = ...
local Data, Campaign, Champion = ZC.Data, ZC.Campaign, ZC.Champion

local max = math.max

Campaign.TRAITS_MAX = 4
Campaign.STORY_CHANCE = 65 -- percent, for somebody who did something worth telling
Campaign.FRIENDSHIP = 3 -- victories side by side

-- foes: only counts against one kind of enemy. who: only counts with one comrade. stats go into Champion.Bonus.
-- tale: how it is told. %s is the place, or the enemy, or the comrade. mood: good, bad or mixed.
Data.traits = {
	wary = { name = "Wary of %s", icon = "Spell_Shadow_PsychicScream", mood = "bad", foes = true, stats = { aim = -8 },
		text = "-8 aim against %s. Win a battle and kill at least one of them to get over it.", tale = "was nearly killed, and has feared %s since." },
	grudge = { name = "Grudge against %s", icon = "Ability_Warrior_Revenge", mood = "good", foes = true, stats = { aim = 8 },
		text = "+8 aim against %s.", tale = "got over the fear of %s. Now it is the other way round.", nick = "the Bold" },
	bane = { name = "Bane of %s", icon = "INV_Misc_Bone_HumanSkull_01", mood = "good", foes = true, stats = { damage = 1 },
		text = "+1 damage against %s.", tale = "has slain so many %s that they know the name.", nick = "foes" },
	vengeful = { name = "Vengeance on %s", icon = "Ability_Racial_BloodRage", mood = "good", foes = true, stats = { damage = 1, crit = 5 },
		text = "+1 damage and +5 crit against %s, who took a friend.", tale = "swore vengeance on all %s.", nick = "the Avenger" },
	shaken = { name = "Shaken", icon = "Spell_Shadow_Possession", mood = "bad", stats = { aim = -6 },
		text = "-6 aim. Two victories will steady them, and leave them stronger.", tale = "watched too many friends fall." },
	steeled = { name = "Steeled", icon = "Spell_Holy_SealOfSacrifice", mood = "good", stats = { aim = 6, hp = 1 },
		text = "+6 aim and +1 health.", tale = "found their nerve again.", nick = "the Unbroken" },
	scarred = { name = "Old Wound", icon = "INV_Misc_Bandage_12", mood = "mixed", stats = { hp = 3, move = -1 },
		text = "+3 health, but -1 movement.", tale = "came home with a wound that never quite healed.", nick = "the Scarred" },
	cornered = { name = "Back to the Wall", icon = "Ability_Warrior_Challange", mood = "good", stats = { cornered = 1 },
		text = "+12 aim while at half health or less.", tale = "looked death in the eye and hit back.", nick = "the Unkillable" },
	singed = { name = "Afraid of Fire", icon = "Spell_Fire_Fire", mood = "bad", stats = { singed = 1 },
		text = "-10 aim while anything burns within 2 tiles.", tale = "was burned, and has kept away from flames since.", nick = "the Singed" },
	fireborn = { name = "Fireborn", icon = "Spell_Fire_FireArmor", mood = "good", stats = { fireproof = 1 },
		text = "Burning ground and lava do no harm.", tale = "walked out of the flames laughing.", nick = "the Fireborn" },
	bloodthirsty = { name = "Bloodthirsty", icon = "Ability_DualWield", mood = "mixed", stats = { damage = 1, dodge = -8 },
		text = "+1 damage, but easier to hit: -8 dodge.", tale = "cut down %s foes in one battle, and enjoyed it.", nick = "the Butcher" },
	jinxed = { name = "Something to Prove", icon = "INV_Misc_Dice_01", mood = "mixed", stats = { aim = -4, crit = 12 },
		text = "-4 aim, but +12 crit.", tale = "could not hit a thing. Nobody mentions it at the campfire.", nick = "the Jinxed" },
	lone = { name = "Lone Wolf", icon = "Ability_Mount_WhiteDireWolf", mood = "mixed", stats = { lone = 1 },
		text = "+10 aim with no friend within 3 tiles, -5 aim right beside one.", tale = "was the last one standing, and won anyway.", nick = "the Lone Wolf" },
	watchful = { name = "Cool Head", icon = "Ability_Hunter_SniperShot", mood = "good", stats = { watchful = 1 },
		text = "No aim penalty on overwatch.", tale = "waited for the right moment, twice.", nick = "the Watchful" },
	heights = { name = "Head for Heights", icon = "Ability_Hunter_EagleEye", mood = "good", stats = { heights = 1 },
		text = "+8 aim when attacking from higher ground.", tale = "picked them off from above.", nick = "Hawkeye" },
	giantkiller = { name = "Giant Killer", icon = "Ability_BackStab", mood = "good", stats = { giantkiller = 1 },
		text = "+15 crit against elites.", tale = "makes a habit of bringing down the big ones.", nick = "Giantslayer" },
	medic = { name = "Healing Hands", icon = "Spell_Holy_PrayerOfHealing", mood = "good", stats = { heal = 1 },
		text = "+1 healing.", tale = "kept everyone on their feet.", nick = "the Kind" },
	friend = { name = "Friends with %s", icon = "INV_Drink_05", mood = "good", who = true,
		text = "+8 aim within 4 tiles of %s. Should they fall, there will be vengeance.", tale = "and %s became inseparable." },
	rival = { name = "Rivals with %s", icon = "Ability_Warrior_BattleShout", mood = "good", who = true,
		text = "+12 crit while %s has more kills in the battle.", tale = "and %s have argued about who is better ever since." },
}
local BANES = { trolls = "Trollbane", furbolgs = "Furbolgbane", undead = "Gravebane", satyrs = "Satyrbane", ogres = "Ogrebane",
	silithid = "Hivebane", dwarves = "Ironbane", dragonkin = "Dragonbane" }

-- Name and effect of a trait as somebody has it.
function Champion.Trait(trait)
	local def = Data.traits[trait.id]
	local about = trait.foes and Data.foes[trait.foes].plural or trait.with
	local name, text = def.name, def.text
	if about then name, text = name:format(about), text:format(about) end
	if trait.id == "shaken" and trait.left == 1 then text = "-6 aim. One more victory will steady them, and leave them stronger." end
	return name, text, def
end

function Campaign.Trait(fighter, id, foes)
	for i, trait in ipairs(fighter.traits or {}) do if trait.id == id and (not foes or trait.foes == foes) then return trait, i end end
end

-- Does a trait make this fighter better (1) or worse (-1) against these enemies? 0 if neither.
function Campaign.Feels(fighter, foes)
	local sum = 0
	for _, trait in ipairs(fighter.traits or {}) do
		if trait.foes == foes then sum = sum + (Data.traits[trait.id].mood == "bad" and -1 or 1) end
	end
	return max(-1, math.min(1, sum))
end

function Campaign.Called(fighter) return fighter.name .. (fighter.nick and " " .. fighter.nick or "") end

function Campaign:Tell(fighter, text, where)
	fighter.tale = fighter.tale or {}
	table.insert(fighter.tale, { day = self.data.day, text = text, where = where })
	while #fighter.tale > 14 do table.remove(fighter.tale, 2) end -- how they joined is always kept
end

-- Returns the line for the results screen.
function Campaign:Gain(fighter, id, where, more)
	local def, trait = Data.traits[id], { id = id }
	for key, value in pairs(more or {}) do trait[key] = value end
	fighter.traits = fighter.traits or {}
	table.insert(fighter.traits, trait)
	local about = trait.foes and Data.foes[trait.foes].plural or trait.with or trait.count
	trait.count = nil
	local line = about and def.tale:format(about) or def.tale
	self:Tell(fighter, (def.who and fighter.name .. " " .. line or line:gsub("^%l", string.upper)), where)
	if def.nick and not fighter.nick then fighter.nick = def.nick == "foes" and BANES[trait.foes] or def.nick end
	self:News(fighter.name .. " " .. line, def.mood == "bad" and "warn" or "good")
	return { name = fighter.name, trait = Champion.Trait(trait), mood = def.mood }
end

local function lose(fighter, trait)
	for i, other in ipairs(fighter.traits) do if other == trait then table.remove(fighter.traits, i) return end end
end

-- After a battle. Everyone gains at most one trait a mission, besides a friend or a rival.
function Campaign:Stories(battle, foes, where, won)
	local alive, flown, fallen, lines = {}, 0, {}, {}
	for _, unit in ipairs(battle.units) do
		if unit.fighter then
			flown = flown + 1
			local fighter = self:Fighter(unit.fighter)
			if fighter and not unit.dead then alive[#alive + 1] = { fighter = fighter, unit = unit, deeds = unit.deeds or {} }
			elseif unit.dead then fallen[unit.fighter] = unit.name end
		end
	end

	-- Those who lost a friend, wherever they were.
	for _, fighter in ipairs(self.data.roster) do
		for _, trait in ipairs({ unpack(fighter.traits or {}) }) do
			if trait.who and fallen[trait.who] then
				lose(fighter, trait)
				if trait.id == "friend" and not Campaign.Trait(fighter, "vengeful", foes) then
					self:Tell(fighter, "Lost a friend: " .. fallen[trait.who] .. ".", where)
					lines[#lines + 1] = self:Gain(fighter, "vengeful", where, { foes = foes })
				end
			end
		end
	end

	for _, entry in ipairs(alive) do
		local fighter, unit, d = entry.fighter, entry.unit, entry.deeds
		local kills, grown = unit.kills or 0, false
		fighter.slain = fighter.slain or {}
		fighter.slain[foes] = (fighter.slain[foes] or 0) + kills
		fighter.elites = (fighter.elites or 0) + (d.elites or 0)
		local wary, shaken = Campaign.Trait(fighter, "wary", foes), Campaign.Trait(fighter, "shaken")
		if won and wary and kills > 0 then
			lose(fighter, wary)
			lines[#lines + 1], grown = self:Gain(fighter, "grudge", where, { foes = foes }), true
		end
		if won and shaken then
			shaken.left = (shaken.left or 2) - 1
			if shaken.left <= 0 then
				lose(fighter, shaken)
				lines[#lines + 1], grown = self:Gain(fighter, "steeled", where), true
			end
		end

		if not grown and #(fighter.traits or {}) < Campaign.TRAITS_MAX then
			local list = {}
			local function may(test, id, more)
				if test and not Campaign.Trait(fighter, id, more and more.foes) then list[#list + 1] = { id, more } end
			end
			local brave = Campaign.Trait(fighter, "grudge", foes) or Campaign.Trait(fighter, "bane", foes) or Campaign.Trait(fighter, "vengeful", foes)
			may(d.brink and not brave, "wary", { foes = foes })
			may(d.brink, "scarred")
			may(d.brink, "cornered")
			may((d.burned or 0) >= 3 and not Campaign.Trait(fighter, "fireborn"), "singed")
			may((d.burned or 0) >= 3 and not Campaign.Trait(fighter, "singed"), "fireborn")
			may((d.seen or 0) >= 2 and not Campaign.Trait(fighter, "steeled"), "shaken", { left = 2 })
			may(kills >= 4, "bloodthirsty", { count = kills })
			may(fighter.slain[foes] >= 8 and kills > 0, "bane", { foes = foes })
			may((d.missed or 0) >= 4 and d.missed > (d.hit or 0), "jinxed")
			may(won and #alive == 1 and flown >= 3, "lone")
			may((d.watch or 0) >= 2, "watchful")
			may((d.heights or 0) >= 2, "heights")
			may(fighter.elites >= 3 and (d.elites or 0) > 0, "giantkiller")
			may((d.healed or 0) >= 18, "medic")
			if #list > 0 and self.random(100) <= Campaign.STORY_CHANCE then
				local pick = list[self.random(#list)]
				lines[#lines + 1] = self:Gain(fighter, pick[1], where, pick[2])
			end
		end
	end

	-- Friends after enough victories together, rivals after a battle that both were proud of.
	if won then
		for i, a in ipairs(alive) do
			for j = i + 1, #alive do
				local b = alive[j]
				local one, two = a.fighter, b.fighter
				one.together = one.together or {}
				one.together[two.id] = (one.together[two.id] or 0) + 1
				local count = one.together[two.id] + (two.together and two.together[one.id] or 0)
				local room = #(one.traits or {}) < Campaign.TRAITS_MAX and #(two.traits or {}) < Campaign.TRAITS_MAX
				local linked = false
				for _, trait in ipairs(one.traits or {}) do if trait.who == two.id then linked = true end end
				local id
				if room and not linked then
					if (a.unit.kills or 0) >= 3 and (b.unit.kills or 0) >= 3 and not Campaign.Trait(one, "rival") and not Campaign.Trait(two, "rival") and self.random(100) <= 50 then id = "rival"
					elseif count >= Campaign.FRIENDSHIP and not Campaign.Trait(one, "friend") and not Campaign.Trait(two, "friend") and self.random(100) <= 50 then id = "friend" end
				end
				if id then
					lines[#lines + 1] = self:Gain(one, id, where, { who = two.id, with = two.name })
					self:Gain(two, id, where, { who = one.id, with = one.name })
					table.remove(self.data.news, 1) -- told once is enough
				end
			end
		end
	end
	return lines
end
