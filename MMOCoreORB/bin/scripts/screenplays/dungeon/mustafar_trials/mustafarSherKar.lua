-- Sher Kar cave encounter mechanics, ported from NGE sher_kar.java, praetorian.java, life_sapper.java and monster_manager.java.
-- One shared fight loop (1 second ticks) runs from the first combat start until the boss is dead or out of combat:
--   cave-in AoE every 32s, enrage warning/buff every 80s (5s warning, 15s buff), praetorian shockwave every 8s (4s offset),
--   symbiot life tap every 2s, and an aggro link between the boss and his four guards.
-- NGE health-triggered adds are not ported: sher_kar.java messages "spawnAdd", "doMidEvent" and "doEndEvent" to the manager,
-- which has no spawnAdd handler and empty mid/end events, so those stages never did anything.

MustafarSherKar = ScreenPlay:new {
	planet = "mustafar",
	buildingId = 700004561,
	cellId = 700004562,
	instanceKey = "sher_kar_cave",
	-- bdg_must_kill_sher_kar, added to the badge map by build_sherkar_badge.py
	badgeId = 140,

	-- NGE flat damage (cave-in 600, life tap 200) assumes about 17,000 player Health; Pre-CU players have about 2,200.
	-- Both are scaled by 2200/17000 so each hit takes the same share of a player's Health (78 and 26).
	aeInterval = 32,
	aeDamage = math.floor(600 * 2200 / 17000 + 0.5),
	aeRadiusSq = 96 * 96,

	enrageInterval = 80,
	enrageDelay = 5,
	enrageDuration = 15,
	enrageHitInterval = 3,
	-- Core3 has no damage-dealt multiplier for mobiles, so the NGE +100% damage buff is approximated by one extra hit per
	-- enrageHitInterval. Raw damage is scaled to roughly its post-mitigation value; provisional, tune from playtests.
	enrageHitFraction = 0.1,

	shockInterval = 8,
	shockOffset = 4,
	shockRadiusSq = 12 * 12,
	shockDuration = 2,

	tapInterval = 2,
	-- Players regenerate about 9-10 Health/s (HamRegeneration::tick, builder-buffed Constitution), 18-20 per tap interval, so the
	-- scaled 26 would be almost fully regenerated. The allowance keeps the drain close to its intended net share.
	-- Heals keep NGE's share of max Health: 200 of 885,000 (boss) and 200 of 95,000 (symbiot) from trial.java setHp,
	-- applied to this server's 330,000 and 35,500.
	tapBossHeal = math.floor(200 * 330000 / 885000 + 0.5),
	tapSymbiotHeal = math.floor(200 * 35500 / 95000 + 0.5),
	tapRegenAllowance = 20,
	tapDamage = math.floor(200 * 2200 / 17000 + 0.5) + 20, -- scaled share plus tapRegenAllowance
}

registerScreenPlay("MustafarSherKar", true)

function MustafarSherKar:start()
end

function MustafarSherKar:key(name)
	return "mustafarSherKar:" .. name
end

function MustafarSherKar:onSpawn(pMobile, name)
	createObserver(STARTCOMBAT, "MustafarSherKar", "onCombatStart", pMobile)

	if (name == "sherkar") then
		createObserver(OBJECTDESTRUCTION, "MustafarSherKar", "onBossKilled", pMobile)
	end
end

-- NGE sherKarDied: defeat message and badge for everyone in the cave. The instance clock is handled by the Pre-CU instance reset.
function MustafarSherKar:onBossKilled(pBoss)
	self:forEachPlayer(function(pPlayer)
		CreatureObject(pPlayer):sendSystemMessage("@mustafar/sher_kar:sk_defeated")

		MustafarInstances:awardBadge(pPlayer, self.badgeId)
	end)

	return 1
end

function MustafarSherKar:forEachPlayer(callback)
	local pBuilding = getSceneObject(self.buildingId)

	if (pBuilding == nil) then
		return
	end

	local building = BuildingObject(pBuilding)

	for i = 1, building:getTotalCellNumber(), 1 do
		local pCell = building:getCell(i)

		if (pCell ~= nil) then
			for j = 1, SceneObject(pCell):getContainerObjectsSize(), 1 do
				local pObject = SceneObject(pCell):getContainerObject(j - 1)

				if (pObject ~= nil and SceneObject(pObject):isPlayerCreature()) then
					callback(pObject)
				end
			end
		end
	end
end

function MustafarSherKar:onCombatStart(pMobile, pArg)
	-- AiAgent sends a second STARTCOMBAT notification with itself as the argument.
	if (pMobile == nil or pArg ~= nil) then
		return 0
	end

	createEvent(1, "MustafarSherKar", "beginFight", pMobile, "")

	return 0
end

-- Living cave mobiles keyed by template name; the praetorians are returned as a list.
function MustafarSherKar:getMobiles()
	local mobiles = { praetorians = {} }
	local instance = MustafarInteriorSpawnData[self.instanceKey]

	for i = 1, #instance.spawns, 1 do
		local name = instance.spawns[i][1]
		local pMobile = getSceneObject(readData("mustafarInterior:" .. self.instanceKey .. ":" .. i))

		if (pMobile ~= nil and SceneObject(pMobile):isAiAgent() and not CreatureObject(pMobile):isDead()) then
			if (name == "sherkar_praetorian") then
				table.insert(mobiles.praetorians, pMobile)
			else
				mobiles[name] = pMobile
			end
		end
	end

	return mobiles
end

function MustafarSherKar:beginFight(pEngaged)
	if (pEngaged == nil) then
		return
	end

	local mobiles = self:getMobiles()
	local pBoss = mobiles["sherkar"]

	if (pBoss == nil) then
		return
	end

	local pTarget = AiAgent(pEngaged):getFollowObject()

	-- Aggro link: everything in the group fights the same target.
	if (pTarget ~= nil and SceneObject(pTarget):isCreatureObject()) then
		-- Only living members are listed: a nil in the middle would end the ipairs loop below early.
		local linked = { pBoss }

		for _, memberName in ipairs({ "sherkar_karling", "sherkar_symbiot" }) do
			if (mobiles[memberName] ~= nil) then
				table.insert(linked, mobiles[memberName])
			end
		end

		for _, pPraetorian in ipairs(mobiles.praetorians) do
			table.insert(linked, pPraetorian)
		end

		local engagedID = SceneObject(pEngaged):getObjectID()

		for _, pLinked in ipairs(linked) do
			if (SceneObject(pLinked):getObjectID() ~= engagedID and not AiAgent(pLinked):isInCombat()) then
				CreatureObject(pLinked):engageCombat(pTarget)
			end
		end
	end

	if (readData(self:key("active")) == 1) then
		return
	end

	local epoch = readData(self:key("epoch")) + 1

	writeData(self:key("epoch"), epoch)
	writeData(self:key("active"), 1)
	writeData(self:key("tick"), 0)
	writeData(self:key("rageEnd"), -1)

	createEvent(1, "MustafarSherKar", "tick", pBoss, tostring(epoch))
end

function MustafarSherKar:endFight()
	writeData(self:key("active"), 0)
	writeData(self:key("epoch"), readData(self:key("epoch")) + 1)
end

function MustafarSherKar:tick(pBoss, args)
	if (pBoss == nil or tonumber(args) ~= readData(self:key("epoch")) or readData(self:key("active")) ~= 1) then
		return
	end

	local t = readData(self:key("tick"))
	local mobiles = self:getMobiles()

	-- Grace period lets the link and combat state settle after the first engage.
	if (mobiles["sherkar"] == nil or (t >= 3 and not AiAgent(pBoss):isInCombat())) then
		self:endFight()
		return
	end

	if (t % self.aeInterval == 0) then
		self:caveIn(pBoss)
	end

	self:enrage(pBoss, t)

	if (t >= self.shockOffset and (t - self.shockOffset) % self.shockInterval == 0) then
		for _, pPraetorian in ipairs(mobiles.praetorians) do
			if (AiAgent(pPraetorian):isInCombat()) then
				self:shockWave(pPraetorian)
			end
		end
	end

	if (t > 0 and t % self.tapInterval == 0 and mobiles["sherkar_symbiot"] ~= nil) then
		self:lifeTap(mobiles["sherkar_symbiot"], pBoss)
	end

	writeData(self:key("tick"), t + 1)
	createEvent(1000, "MustafarSherKar", "tick", pBoss, args)
end

function MustafarSherKar:distanceSquared(pObject, pOther)
	if (SceneObject(pObject):getParentID() ~= SceneObject(pOther):getParentID()) then
		return math.huge
	end

	-- SceneObject() returns one shared wrapper: read the first object's position before wrapping the second, or the
	-- distance is always 0 and every area effect reaches every player (found 2026-12-06 in the Uplink cave).
	local x, y, z = SceneObject(pObject):getPositionX(), SceneObject(pObject):getPositionY(), SceneObject(pObject):getPositionZ()
	local other = SceneObject(pOther)

	return (x - other:getPositionX()) ^ 2 + (y - other:getPositionY()) ^ 2 + (z - other:getPositionZ()) ^ 2
end

-- Players and pets in the cave within radiusSq of pCenter that can still be hurt.
function MustafarSherKar:getTargets(pCenter, radiusSq)
	local targets = {}
	local pCell = getSceneObject(self.cellId)

	if (pCell == nil) then
		return targets
	end

	for i = 0, SceneObject(pCell):getContainerObjectsSize() - 1 do
		local pTarget = SceneObject(pCell):getContainerObject(i)

		if (pTarget ~= nil and (SceneObject(pTarget):isPlayerCreature()
			or (SceneObject(pTarget):isAiAgent() and AiAgent(pTarget):isPet()))
			and not CreatureObject(pTarget):isDead() and not CreatureObject(pTarget):isIncapacitated()
			and self:distanceSquared(pCenter, pTarget) <= radiusSq) then
			table.insert(targets, pTarget)
		end
	end

	return targets
end

function MustafarSherKar:caveIn(pBoss)
	for _, pTarget in ipairs(self:getTargets(pBoss, self.aeRadiusSq)) do
		local message = LuaStringIdChatParameter("@cbt_spam:sk_cave_in")
		message:setTU(pBoss)
		message:setTT(pTarget)
		message:setDI(self.aeDamage)
		CreatureObject(pTarget):sendSystemMessage(message:_getObject())
		SceneObject(pTarget):playEffect("clienteffect/cave_in_roof.cef", "") -- NGE PRT_SHER_KAR_CAVE_IN
		CreatureObject(pTarget):inflictDamage(pBoss, 0, self.aeDamage, 1)
	end
end

function MustafarSherKar:enrage(pBoss, t)
	local phase = t % self.enrageInterval

	if (phase == 0) then
		for _, pTarget in ipairs(self:getTargets(pBoss, math.huge)) do
			CreatureObject(pTarget):sendSystemMessage("@mustafar/sher_kar:enrage_warning")
		end
	elseif (phase == self.enrageDelay) then
		writeData(self:key("rageEnd"), t + self.enrageDuration)
		SceneObject(pBoss):playEffect("clienteffect/combat_special_attacker_aggressive.cef", "")
	end

	local rageEnd = readData(self:key("rageEnd"))

	if (t < rageEnd and (phase - self.enrageDelay) % self.enrageHitInterval == 0) then
		local pTarget = AiAgent(pBoss):getFollowObject()

		if (pTarget ~= nil and SceneObject(pTarget):isCreatureObject() and not CreatureObject(pTarget):isDead()
			and self:distanceSquared(pBoss, pTarget) <= 100) then
			local damage = math.floor(getRandomNumber(AiAgent(pBoss):getDamageMin(), AiAgent(pBoss):getDamageMax()) * self.enrageHitFraction)

			CreatureObject(pTarget):inflictDamage(pBoss, 0, damage, 1)
		end
	end
end

function MustafarSherKar:shockWave(pPraetorian)
	SceneObject(pPraetorian):playEffect("clienteffect/combat_special_attacker_berserk.cef", "")
	for _, pTarget in ipairs(self:getTargets(pPraetorian, self.shockRadiusSq)) do
		-- Only root targets we immobilize ourselves, so existing immobilize effects are never cleared early.
		if (SceneObject(pTarget):isPlayerCreature() and not CreatureObject(pTarget):hasState(IMMOBILIZED)) then
			CreatureObject(pTarget):setState(IMMOBILIZED)
			SceneObject(pTarget):playEffect("clienteffect/combat_special_defender_stun.cef", "")
			createEvent(self.shockDuration * 1000, "MustafarSherKar", "releaseShock", pTarget, "")
		end
	end
end

function MustafarSherKar:releaseShock(pTarget)
	if (pTarget ~= nil and SceneObject(pTarget):isCreatureObject()) then
		CreatureObject(pTarget):clearState(IMMOBILIZED)
	end
end

function MustafarSherKar:lifeTap(pSymbiot, pBoss)
	local pTarget = AiAgent(pSymbiot):getFollowObject()

	if (pTarget == nil or not SceneObject(pTarget):isCreatureObject() or CreatureObject(pTarget):isDead()
		or self:distanceSquared(pSymbiot, pTarget) > 1024) then
		return
	end

	local message = LuaStringIdChatParameter("@cbt_spam:symbiot_drain")
	message:setTU(pSymbiot)
	message:setDI(self.tapDamage)
	CreatureObject(pTarget):sendSystemMessage(message:_getObject())
	SceneObject(pTarget):playEffect("clienteffect/mustafar/som_force_crystal_drain.cef", "")
	SceneObject(pBoss):playEffect("clienteffect/mustafar/som_force_crystal_drain.cef", "")
	CreatureObject(pTarget):inflictDamage(pSymbiot, 0, self.tapDamage, 1)
	CreatureObject(pBoss):healDamage(self.tapBossHeal, 0)
	CreatureObject(pSymbiot):healDamage(self.tapSymbiotHeal, 0)
end
