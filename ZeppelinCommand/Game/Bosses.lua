-- What each final boss does besides its ordinary attacks. Called by the battle:
--   Player(battle, boss)  as the player's turn begins, to give warning
--   Enemy(battle, boss)   as the enemy's turn begins
-- Anything to remember goes on the boss unit itself, as plain data, so that it is saved.
local _, ZC = ...
local Rules = ZC.Rules
local Bosses = {}
ZC.Bosses = Bosses

---------------------------------------------------------------- Hakkar
Bosses.hakkar = {}

-- Every third round he gathers blood, and a turn later drinks from everyone he can see.
function Bosses.hakkar.Player(battle, boss)
	if not boss.awake then return end
	boss.hunger = (boss.hunger or 0) + 1
	if boss.hunger % 3 == 0 then
		boss.status.siphon = true
		battle:Emit({ type = "status", unit = boss, text = "Gathers blood!", visible = boss.visible })
		battle:Log("Hakkar gathers blood. Get out of his sight before his turn.", "bad")
	end
end

function Bosses.hakkar.Enemy(battle, boss)
	if boss.status.siphon then
		boss.status.siphon = nil
		battle:Emit({ type = "flash", x = boss.x, y = boss.y, ability = { bolt = "fire" } })
		local drunk, poison = 0, 0
		for _, unit in ipairs(battle:Living("player")) do
			if not unit.status.bound and Rules.HasLine(battle.map, boss.x, boss.y, unit.x, unit.y) then
				battle:Emit({ type = "flash", x = unit.x, y = unit.y, ability = { bolt = "shadow" } })
				if unit.status.plague then
					poison = poison + 1
				else
					battle.credit = boss
					battle:Hurt(unit, 3, { pure = true })
					drunk = drunk + 1
				end
			end
		end
		if drunk > 0 then battle:Log(("Hakkar drinks the blood of %d."):format(drunk), "bad") battle:Mend(boss, drunk * 2) end
		if poison > 0 then
			battle:Log("Corrupted blood burns Hakkar from within!", "good")
			battle.credit = nil
			battle:Hurt(boss, poison * 4, { pure = true })
		end
		if boss.dead then return end
	end
	-- His priests answer twice.
	local phase = boss.hp <= boss.maxHp / 3 and 2 or boss.hp <= boss.maxHp * 2 / 3 and 1 or 0
	if phase > (boss.phase or 0) then
		boss.phase = phase
		battle:Log("Hakkar calls his faithful.", "warn")
		battle:Reinforce({ "blood_priest", "berserker" }, { 7, 9 })
	end
end
