-- The guild hall: what the guild builds between missions, and what a squad takes along from it.
local _, ZC = ...
local Data, Campaign = ZC.Data, ZC.Campaign

local floor, max, min = math.floor, math.max, math.min

---------------------------------------------------------------- upgrades
-- Each entry of levels is { cost, what it does }. Every level replaces the one before it.
Data.hall = {
	{ id = "infirmary", name = "Infirmary", icon = "INV_Misc_Bandage_12", levels = {
		{ 100, "Even the worst wounds heal within 5 days instead of 7." }, { 180, "Even the worst wounds heal within 3 days." } } },
	{ id = "treasury", name = "Treasury", icon = "INV_Misc_Coin_02", levels = {
		{ 120, "The guild earns 14 gold a day instead of 8." }, { 200, "The guild earns 20 gold a day." } } },
	{ id = "lodge", name = "Treasure Hunters' Lodge", icon = "INV_Misc_Map_01", levels = {
		{ 120, "Victories turn up gear more often, and rarer gear." }, { 200, "Far better odds of rare and epic gear." } } },
	{ id = "forge", name = "Forge", icon = "Trade_BlackSmithing", levels = {
		{ 110, "Weapon upgrades cost 30% less." } } },
	{ id = "tavern", name = "Tavern", icon = "INV_Drink_05", levels = {
		{ 90, "New recruits arrive at level 2." }, { 160, "New recruits arrive at level 3." } } },
	{ id = "dock", name = "Zeppelin Dock", icon = "INV_Misc_Gear_01", levels = {
		{ 150, "Every flight is a day shorter, to a minimum of one." } } },
	{ id = "scrying", name = "Scrying Chamber", icon = "INV_Misc_Orb_01", levels = {
		{ 100, "Threats are seen sooner: 2 more days to answer them." } } },
	{ id = "totems", name = "Totem Circle", icon = "Spell_Nature_StoneSkinTotem", levels = {
		{ 130, "Bring one totem on each mission: Air or Earth." }, { 170, "Fire and Water totems join the choice." } } },
	{ id = "blessings", name = "Hall of Blessings", icon = "Spell_Holy_PrayerOfFortitude", levels = {
		{ 220, "One class in the squad gives everyone its blessing for the mission." } } },
	{ id = "soulwell", name = "Soulwell", icon = "Spell_Shadow_SoulGem", levels = {
		{ 260, "One fighter can carry a Soulstone and survive a deadly blow. It re-forms in 6 days." } } },
	{ id = "warroom", name = "War Room", icon = "Ability_Warrior_BattleShout", levels = {
		{ 320, "Take a fifth fighter on every mission." } } },
}
Campaign.SOUL_DAYS = 6
Campaign.Building = {}
for _, building in ipairs(Data.hall) do Campaign.Building[building.id] = building end

---------------------------------------------------------------- what goes along
Data.totems = {
	{ id = "air", name = "Air Totem", icon = "Spell_Nature_InvisibilityTotem", color = { 0.75, 0.9, 1 }, level = 1, text = "+1 movement for the squad.", stats = { move = 1 } },
	{ id = "earth", name = "Earth Totem", icon = "Spell_Nature_StoneSkinTotem", color = { 0.6, 0.85, 0.4 }, level = 1, text = "Every hit on the squad does 1 less damage.", stats = { armor = 1 } },
	{ id = "fire", name = "Fire Totem", icon = "Spell_Fire_SearingTotem", color = { 1, 0.5, 0.25 }, level = 2, text = "+1 fire damage on the squad's attacks and spells.", stats = { fire = 1 } },
	{ id = "water", name = "Water Totem", icon = "INV_Spear_04", color = { 0.35, 0.65, 1 }, level = 2, text = "Heals a random wounded ally for 1 to 2 each turn.", water = true },
}
Data.blessings = {
	warrior = { name = "Battle Shout", icon = "Ability_Warrior_BattleShout", text = "+1 damage with attacks.", stats = { damage = 1 } },
	paladin = { name = "Blessing of Kings", icon = "Spell_Magic_MageArmor", text = "+1 health, +4 aim and +4 crit.", stats = { hp = 1, aim = 4, crit = 4 } },
	hunter = { name = "Trueshot Aura", icon = "Ability_TrueShot", text = "+8 aim.", stats = { aim = 8 } },
	rogue = { name = "Crippling Poison", icon = "Ability_PoisonSting", text = "30% of hits chill.", stats = { icy = 30 } },
	priest = { name = "Prayer of Fortitude", icon = "Spell_Holy_PrayerOfFortitude", text = "+2 health.", stats = { hp = 2 } },
	shaman = { name = "Heroism", icon = "Spell_Nature_BloodLust", text = "Everyone has an extra action on the first turn.", haste = true },
	mage = { name = "Arcane Brilliance", icon = "Spell_Holy_ArcaneIntellect", text = "+10 crit.", stats = { crit = 10 } },
	warlock = { name = "Healthstones", icon = "INV_Stone_04", text = "Each fighter heals 4 the first time they drop to half health.", stats = { healthstone = 4 } },
	druid = { name = "Thorns", icon = "Spell_Nature_Thorns", text = "Enemies take 2 damage whenever they land a melee hit.", stats = { thorns = 2 } },
}
for class, blessing in pairs(Data.blessings) do blessing.class = class end

---------------------------------------------------------------- building
function Campaign:Level(id) return self.data.hall[id] or 0 end

-- Gold for the next level, or nil when there is none.
function Campaign:NextLevel(id)
	local level = Campaign.Building[id].levels[self:Level(id) + 1]
	if level then return level[1], level[2] end
end

function Campaign:CanBuild(id)
	local cost = self:NextLevel(id)
	if not cost then return false, "Finished" end
	if self.data.over then return false, "The campaign is over" end
	if self.data.gold < cost then return false, "Not enough gold" end
	return true
end

function Campaign:Build(id)
	if not self:CanBuild(id) then return false end
	self.data.gold = self.data.gold - self:NextLevel(id)
	self.data.hall[id] = self:Level(id) + 1
	local building = Campaign.Building[id]
	self:News(building.name .. (self:Level(id) > 1 and " improved. " or " built. ") .. building.levels[self:Level(id)][2], "good")
	if id == "totems" and not self.data.totem then self.data.totem = "air" end
	return true
end

function Campaign:Seats() return Campaign.SQUAD_MAX + self:Level("warroom") end
function Campaign:Income() return ({ 8, 14, 20 })[self:Level("treasury") + 1] end
function Campaign:Healing() return ({ 7, 5, 3 })[self:Level("infirmary") + 1] end
function Campaign:Travel(threat) return max(1, threat.travel - self:Level("dock")) end
function Campaign:Price(recipe) return self:Level("forge") > 0 and floor(recipe.cost * 0.7 + 0.5) or recipe.cost end
function Campaign:Training() return Campaign.LEVELS[self:Level("tavern") + 1] end
-- Added to both loot rolls, in percent.
function Campaign:Fortune() return self:Level("lodge") * 12 end

---------------------------------------------------------------- choices before a mission
function Campaign:Totems()
	local list = {}
	for _, totem in ipairs(Data.totems) do if totem.level <= self:Level("totems") then list[#list + 1] = totem end end
	return list
end

function Campaign:Totem()
	for _, totem in ipairs(self:Totems()) do if totem.id == self.data.totem then return totem end end
end

-- One choice for each class in the squad.
function Campaign:Blessings(squad)
	local list, seen = {}, {}
	if self:Level("blessings") == 0 then return list end
	for _, id in ipairs(squad) do
		local fighter = self:Fighter(id)
		if fighter and not seen[fighter.class] then
			seen[fighter.class] = true
			list[#list + 1] = Data.blessings[fighter.class]
		end
	end
	return list
end

-- The chosen blessing if its class is coming along, or else the first on offer.
function Campaign:Blessing(squad)
	local list = self:Blessings(squad)
	for _, blessing in ipairs(list) do if blessing.class == self.data.blessing then return blessing end end
	return list[1]
end

function Campaign:SoulReady() return self:Level("soulwell") > 0 and (self.data.soulWait or 0) <= 0 end

function Campaign:Soulstone(squad)
	if not self:SoulReady() then return end
	for _, id in ipairs(squad) do if id == self.data.soulstone then return self:Fighter(id) end end
end

-- Everything the squad takes from the hall, as Launch hands it to the battle.
function Campaign:Support(squad)
	local totem, blessing, stats = self:Totem(), self:Blessing(squad), {}
	for _, source in ipairs({ totem or {}, blessing or {} }) do
		for key, value in pairs(source.stats or {}) do stats[key] = (stats[key] or 0) + value end
	end
	local stone = self:Soulstone(squad)
	return { stats = stats, totem = totem and totem.id, blessing = blessing and blessing.class, water = totem and totem.water,
		haste = blessing and blessing.haste, soulstone = stone and stone.id }
end
