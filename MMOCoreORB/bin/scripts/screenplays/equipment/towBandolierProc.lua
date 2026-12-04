-- Bandolier of the Frenzied (proc_tow_proc_b_5): the wearable grants the "tow_proc_b_5" skill mod,
-- and each landed hit from the wearer can launch a small explosive device at the target.
TowBandolierProc = ScreenPlay:new {
	procSkillMod = "tow_proc_b_5",
	cooldownName = "tow_proc_b_5",
	cooldownMs = 6000,
	procChance = 10,
	maxRange = 15,
	baseDamage = 150,
	damagePerLevel = 3,
	effect = "clienteffect/combat_explosion_lair_large.cef"
}

function TowBandolierProc:playerLoggedIn(pPlayer)
	if (pPlayer == nil) then
		return
	end

	if (not hasObserver(DAMAGEDEALT, "TowBandolierProc", "onDamageDealt", pPlayer)) then
		createObserver(DAMAGEDEALT, "TowBandolierProc", "onDamageDealt", pPlayer)
	end
end

-- Returns 0 to keep the observer registered.
function TowBandolierProc:onDamageDealt(pPlayer, pTarget, damage)
	if (pPlayer == nil or pTarget == nil or pTarget == pPlayer) then
		return 0
	end

	local player = CreatureObject(pPlayer)

	if (player:getSkillMod(self.procSkillMod) <= 0 or player:isDead() or player:isIncapacitated()) then
		return 0
	end

	if (not SceneObject(pTarget):isCreatureObject()) then
		return 0
	end

	local target = CreatureObject(pTarget)

	if (target:isDead() or target:isIncapacitated()) then
		return 0
	end

	-- Both sides must be fighting each other and the target must be a legal enemy (no friendly fire)
	if (not player:hasDefender(pTarget) or not target:hasDefender(pPlayer) or not target:isAttackableBy(pPlayer) or player:isGroupedWith(pTarget)) then
		return 0
	end

	if (SceneObject(pPlayer):getZoneName() ~= SceneObject(pTarget):getZoneName() or SceneObject(pPlayer):getParentID() ~= SceneObject(pTarget):getParentID() or not player:isInRangeWithObject(pTarget, self.maxRange)) then
		return 0
	end

	if (not player:checkCooldownRecovery(self.cooldownName) or getRandomNumber(1, 100) > self.procChance) then
		return 0
	end

	player:addCooldown(self.cooldownName, self.cooldownMs)

	local dmg = math.floor((self.baseDamage + self.damagePerLevel * player:getLevel()) * (getRandomNumber(80, 120) / 100))

	SceneObject(pTarget):playEffect(self.effect, "")
	target:inflictDamage(pPlayer, 0, dmg, 1)
	player:sendSystemMessage("Your Bandolier of the Frenzied launches an explosive device at " .. SceneObject(pTarget):getDisplayedName() .. ".")

	return 0
end
