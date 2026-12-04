MustafarObiwanCave = ScreenPlay:new {
	planet = "mustafar",
	buildingId = 700003525,
	cellId = 700003526,
	crystalPosition = { 57, 1.5, 6 },
	waves = {
		{ "som_kenobi_finale_minion_mix" },
		{ "som_kenobi_finale_minion_mix", "som_kenobi_finale_minion_mix", "som_kenobi_finale_minion_melee" },
		{ "som_kenobi_finale_minion_melee", "som_kenobi_finale_minion_melee", "som_kenobi_finale_minion_melee",
			"som_kenobi_finale_minion_melee", "som_kenobi_finale_minion_melee" },
	},
	forceAttacks = {
		-- Provisional B-only tuning: half the source ranges, independent of crystal/food.
		{ 250, 500, "force_push", "clienteffect/mustafar/dark_jedi_rock_attack_1.cef" },
		{ 500, 1000, "force_strength", "clienteffect/mustafar/dark_jedi_rock_attack_2.cef" },
		{ 1000, 1500, "force_strength", "clienteffect/mustafar/dark_jedi_rock_attack_3.cef" },
		{ 1500, 2000, "force_choke", "clienteffect/mustafar/dark_jedi_rock_attack_10.cef" },
	},
}

registerScreenPlay("MustafarObiwanCave", true)

function MustafarObiwanCave:key(name)
	return "mustafarObiwan:" .. name
end

function MustafarObiwanCave:start()
	if (not isZoneEnabled(self.planet)) then return end
	local pBuilding = getSceneObject(self.buildingId)
	if (pBuilding == nil) then
		printLuaError("MustafarObiwanCave: missing building")
		return
	end
	createEvent(1000, "MustafarObiwanCave", "watch", pBuilding, "")
end

function MustafarObiwanCave:remember(pObject)
	local id = SceneObject(pObject):getObjectID()
	writeStringData(self:key("objects"), readStringData(self:key("objects")) .. id .. ",")
	return id
end

function MustafarObiwanCave:reset(pBuilding)
	writeData(self:key("epoch"), readData(self:key("epoch")) + 1)
	local pOwner = getSceneObject(readData(self:key("owner")))
	if (pOwner ~= nil) then
		self:clearOwnerBuff(pOwner)
	end
	for id in string.gmatch(readStringData(self:key("objects")), "%d+") do
		local pObject = getSceneObject(tonumber(id))
		if (pObject ~= nil) then
			SceneObject(pObject):destroyObjectFromWorld()
		end
		deleteStringData(id .. ":obiInterrupted")
		deleteData(id .. ":obiEpoch")
		deleteData(id .. ":obiWave")
		deleteData(id .. ":obiIndex")
	end
	deleteStringData(self:key("objects"))
	for _, name in ipairs({ "phase", "owner", "crystal", "pedestal", "obiwan", "boss", "bossPvp",
		"wave", "waveReady", "windup", "attack", "crystalUsed" }) do
		deleteData(self:key(name))
	end
	for index = 1, 5 do
		deleteData(self:key("minion" .. index))
		deleteData(self:key("minionDead" .. index))
	end
end

function MustafarObiwanCave:initialize(pBuilding)
	local pPedestal = spawnSceneObject(self.planet, "object/tangible/quest/som_kenobi_final_crystal_pedestal.iff",
		57, 0, 6, self.cellId, math.rad(-90))
	if (pPedestal == nil) then
		printLuaError("MustafarObiwanCave: failed to spawn pedestal")
		return
	end
	writeData(self:key("pedestal"), self:remember(pPedestal))
	local pos = self.crystalPosition
	local pCrystal = spawnSceneObject(self.planet, "object/tangible/dungeon/mustafar/obiwan_finale/obiwan_finale_buff_crystal.iff",
		pos[1], pos[2], pos[3], self.cellId, math.rad(-92))
	if (pCrystal == nil) then
		printLuaError("MustafarObiwanCave: failed to spawn crystal")
		self:reset(pBuilding)
		return
	end
	writeData(self:key("crystal"), self:remember(pCrystal))
	SceneObject(pCrystal):setObjectMenuComponent("MustafarObiwanCrystalMenuComponent")
	writeData(self:key("phase"), 1)
end

function MustafarObiwanCave:ownerInside()
	local pPlayer = getSceneObject(readData(self:key("owner")))
	if (pPlayer == nil or not SceneObject(pPlayer):isPlayerCreature()
		or SceneObject(pPlayer):getParentID() ~= self.cellId) then
		return nil
	end
	return pPlayer
end

function MustafarObiwanCave:watch(pBuilding)
	if (pBuilding == nil) then return end
	local phase = readData(self:key("phase"))
	if (phase == 0 and MustafarInstances:hasPlayersInside(pBuilding)) then
		self:initialize(pBuilding)
	elseif (phase == 1) then
		local pCell = getSceneObject(self.cellId)
		if (pCell ~= nil) then
			local cell = SceneObject(pCell)
			for i = 0, cell:getContainerObjectsSize() - 1 do
				local pPlayer = cell:getContainerObject(i)
				if (pPlayer ~= nil and SceneObject(pPlayer):isPlayerCreature()
					and not CreatureObject(pPlayer):isDead() and not CreatureObject(pPlayer):isIncapacitated()) then
					local player, pos = SceneObject(pPlayer), self.crystalPosition
					if ((player:getPositionX() - pos[1]) ^ 2 + (player:getPositionY() - pos[3]) ^ 2
						+ (player:getPositionZ() - pos[2]) ^ 2 <= 64) then
						self:begin(pBuilding, pPlayer)
						break
					end
				end
			end
		end
	elseif (phase >= 2) then
		local pOwner = self:ownerInside()
		if (pOwner == nil) then
			self:reset(pBuilding)
		elseif (CreatureObject(pOwner):isDead() or CreatureObject(pOwner):isIncapacitated()) then
			MustafarInstances:exitInstance(pOwner, "obiwan_crystal_cave")
			self:reset(pBuilding)
		elseif (phase == 5) then
			local pBoss = getSceneObject(readData(self:key("boss")))
			if (pBoss ~= nil and not CreatureObject(pBoss):isDead()
				and (CreatureObject(pBoss):getHAM(0) <= 1 or CreatureObject(pBoss):getHAM(3) <= 1
					or CreatureObject(pBoss):getHAM(6) <= 1)) then
				self:beginBossIntermission(pBuilding)
			end
		end
	end
	createEvent(1000, "MustafarObiwanCave", "watch", pBuilding, "")
end

function MustafarObiwanCave:begin(pBuilding, pPlayer)
	if (readData(self:key("phase")) ~= 1) then return end
	local pObiwan = spawnMobile(self.planet, "obi_wan_ghost", 0, 54, 0, 6, 90, self.cellId)
	if (pObiwan == nil) then
		printLuaError("MustafarObiwanCave: failed to spawn Obi-Wan")
		return
	end
	CreatureObject(pObiwan):setPvpStatusBitmask(0)
	writeData(self:key("obiwan"), self:remember(pObiwan))
	writeData(self:key("owner"), SceneObject(pPlayer):getObjectID())
	writeData(self:key("phase"), 2)
	CreatureObject(pPlayer):sendSystemMessage("@mustafar/obiwan_finale:som_obi_crystal_speech1")
	createEvent(11000, "MustafarObiwanCave", "spawnBoss", pBuilding, tostring(readData(self:key("epoch"))))
end

function MustafarObiwanCave:spawnBoss(pBuilding, epoch)
	if (pBuilding == nil or tonumber(epoch) ~= readData(self:key("epoch")) or readData(self:key("phase")) ~= 2) then
		return
	end
	local pBoss = spawnMobile(self.planet, "som_dark_jedi_boss", 0, 9, 0, -3.5, 0, self.cellId)
	if (pBoss == nil) then
		printLuaError("MustafarObiwanCave: failed to spawn dark Jedi; retrying")
		createEvent(10000, "MustafarObiwanCave", "spawnBoss", pBuilding, epoch)
		return
	end
	local id = self:remember(pBoss)
	writeData(self:key("boss"), id)
	writeData(self:key("bossPvp"), CreatureObject(pBoss):getPvpStatusBitmask())
	CreatureObject(pBoss):setPvpStatusBitmask(0)
	AiAgent(pBoss):setScriptDamageImmune(true)
	AiAgent(pBoss):setScriptNonlethalDamage(true)
	AiAgent(pBoss):setHamRegenDisabled(true)
	createObserver(OBJECTDESTRUCTION, "MustafarObiwanCave", "onBossKilled", pBoss)
	createObserver(DAMAGERECEIVED, "MustafarObiwanCave", "onBossDamaged", pBoss)
	createEvent(36000, "MustafarObiwanCave", "spawnWave", pBuilding, epoch .. "|1")
end

function MustafarObiwanCave:spawnWave(pBuilding, args)
	local epoch, wave = string.match(args, "^(%d+)|(%d+)$")
	epoch, wave = tonumber(epoch), tonumber(wave)
	local phase = readData(self:key("phase"))
	if (pBuilding == nil or wave == nil or epoch ~= readData(self:key("epoch"))
		or (wave == 1 and phase ~= 2) or (wave == 2 and phase ~= 3) or (wave == 3 and phase ~= 10)) then
		return
	end
	if (readData(self:key("wave")) ~= wave) then
		writeData(self:key("wave"), wave)
		deleteData(self:key("waveReady"))
		for i = 1, 5 do
			deleteData(self:key("minion" .. i))
			deleteData(self:key("minionDead" .. i))
		end
	end
	local allSpawned = true
	for index, name in ipairs(self.waves[wave]) do
		if (readData(self:key("minion" .. index)) == 0 and readData(self:key("minionDead" .. index)) == 0) then
			local pMinion = spawnMobile(self.planet, name, 0, 9.4, 0, -3.5, 0, self.cellId)
			if (pMinion == nil) then
				allSpawned = false
				printLuaError("MustafarObiwanCave: failed to spawn minion " .. name .. "; retrying")
			else
				local id = self:remember(pMinion)
				writeData(self:key("minion" .. index), id)
				writeData(id .. ":obiEpoch", epoch)
				writeData(id .. ":obiWave", wave)
				writeData(id .. ":obiIndex", index)
				createObserver(OBJECTDESTRUCTION, "MustafarObiwanCave", "onMinionKilled", pMinion)
				createEvent(20000, "MustafarObiwanCave", "engageMinion", pBuilding, epoch .. "|" .. id .. "|" .. wave)
			end
		end
	end
	if (not allSpawned) then
		createEvent(10000, "MustafarObiwanCave", "spawnWave", pBuilding, args)
		return
	end
	writeData(self:key("waveReady"), 1)
	writeData(self:key("phase"), wave == 1 and 3 or wave == 2 and 4 or 6)
	self:checkWave(pBuilding)
end

function MustafarObiwanCave:engageMinion(pBuilding, args)
	local epoch, id, wave = string.match(args, "^(%d+)|(%d+)|(%d+)$")
	epoch, id, wave = tonumber(epoch), tonumber(id), tonumber(wave)
	if (pBuilding == nil or id == nil or epoch ~= readData(self:key("epoch")) or wave ~= readData(self:key("wave"))) then return end
	local pMinion, pOwner = getSceneObject(id), self:ownerInside()
	if (pMinion ~= nil and pOwner ~= nil and not CreatureObject(pMinion):isDead()) then
		AiAgent(pMinion):addDefender(pOwner)
		AiAgent(pMinion):setFollowObject(pOwner)
	end
end

function MustafarObiwanCave:onMinionKilled(pMinion)
	if (pMinion == nil) then return 1 end
	local id = SceneObject(pMinion):getObjectID()
	local pBuilding = getSceneObject(self.buildingId)
	if (pBuilding ~= nil) then
		createEvent(1, "MustafarObiwanCave", "handleMinionDeath", pBuilding,
			readData(id .. ":obiEpoch") .. "|" .. readData(id .. ":obiWave") .. "|"
			.. readData(id .. ":obiIndex") .. "|" .. id)
	end
	return 1
end

function MustafarObiwanCave:handleMinionDeath(pBuilding, args)
	local epoch, wave, index, id = string.match(args, "^(%d+)|(%d+)|(%d+)|(%d+)$")
	epoch, wave, index, id = tonumber(epoch), tonumber(wave), tonumber(index), tonumber(id)
	if (pBuilding == nil or index == nil or epoch ~= readData(self:key("epoch"))
		or wave ~= readData(self:key("wave")) or readData(self:key("minion" .. index)) ~= id) then
		return
	end
	deleteData(self:key("minion" .. index))
	writeData(self:key("minionDead" .. index), 1)
	self:checkWave(pBuilding)
end

function MustafarObiwanCave:checkWave(pBuilding)
	local wave = readData(self:key("wave"))
	if (readData(self:key("waveReady")) ~= 1 or self.waves[wave] == nil) then return end
	for index = 1, #self.waves[wave] do
		if (readData(self:key("minionDead" .. index)) ~= 1) then return end
	end
	deleteData(self:key("waveReady"))
	local epoch = readData(self:key("epoch"))
	if (wave == 1) then
		createEvent(14000, "MustafarObiwanCave", "spawnWave", pBuilding, epoch .. "|2")
	elseif (wave == 2) then
		createEvent(31000, "MustafarObiwanCave", "startFight", pBuilding, epoch .. "|1")
	else
		createEvent(18000, "MustafarObiwanCave", "startFight", pBuilding, epoch .. "|2")
	end
end

function MustafarObiwanCave:startFight(pBuilding, args)
	local epoch, round = string.match(args, "^(%d+)|(%d+)$")
	epoch, round = tonumber(epoch), tonumber(round)
	local expected = round == 1 and 4 or 6
	if (pBuilding == nil or epoch ~= readData(self:key("epoch")) or readData(self:key("phase")) ~= expected) then return end
	local pBoss, pOwner = getSceneObject(readData(self:key("boss"))), self:ownerInside()
	if (pBoss == nil or pOwner == nil) then
		printLuaError("MustafarObiwanCave: missing boss or player before combat")
		return
	end
	if (round == 1) then
		CreatureObject(pOwner):applyObiwanCrystalBuff()
		createObserver(PLAYERKILLED, "MustafarObiwanCave", "onOwnerBuffCleanup", pOwner)
		createObserver(LOGGEDOUT, "MustafarObiwanCave", "onOwnerBuffCleanup", pOwner)
		createObserver(ZONESWITCHED, "MustafarObiwanCave", "onOwnerBuffCleanup", pOwner)
	end
	CreatureObject(pBoss):setPvpStatusBitmask(readData(self:key("bossPvp")))
	AiAgent(pBoss):setScriptNonlethalDamage(round == 1)
	AiAgent(pBoss):setScriptDamageImmune(false)
	AiAgent(pBoss):addDefender(pOwner)
	AiAgent(pBoss):setFollowObject(pOwner)
	writeData(self:key("phase"), round == 1 and 5 or 7)
	createEvent(getRandomNumber(10, 20) * 1000, "MustafarObiwanCave", "windup", pBuilding, tostring(epoch))
end

function MustafarObiwanCave:clearOwnerBuff(pOwner)
	if (pOwner == nil) then return end
	CreatureObject(pOwner):removeObiwanCrystalBuff()
	dropObserver(PLAYERKILLED, "MustafarObiwanCave", "onOwnerBuffCleanup", pOwner)
	dropObserver(LOGGEDOUT, "MustafarObiwanCave", "onOwnerBuffCleanup", pOwner)
	dropObserver(ZONESWITCHED, "MustafarObiwanCave", "onOwnerBuffCleanup", pOwner)
end

function MustafarObiwanCave:onOwnerBuffCleanup(pOwner)
	self:clearOwnerBuff(pOwner)
	return 1
end

function MustafarObiwanCave:beginBossIntermission(pBuilding)
	local pBoss = getSceneObject(readData(self:key("boss")))
	if (pBoss == nil or readData(self:key("phase")) ~= 5) then return end
	writeData(self:key("phase"), 9)
	AiAgent(pBoss):setScriptDamageImmune(true)
	CreatureObject(pBoss):setPvpStatusBitmask(0)
	CreatureObject(pBoss):forcePeace()
	createEvent(1000, "MustafarObiwanCave", "finishBossIntermission", pBuilding,
		readData(self:key("epoch")) .. "|30")
end

function MustafarObiwanCave:finishBossIntermission(pBuilding, args)
	local epoch, attempts = string.match(args, "^(%d+)|(%d+)$")
	epoch, attempts = tonumber(epoch), tonumber(attempts)
	if (pBuilding == nil or attempts == nil or epoch ~= readData(self:key("epoch")) or readData(self:key("phase")) ~= 9) then return end
	local pBoss = getSceneObject(readData(self:key("boss")))
	if (pBoss == nil) then
		printLuaError("MustafarObiwanCave: missing dark Jedi during intermission")
		return
	end
	if (CreatureObject(pBoss):isInCombat()) then
		if (attempts > 1) then
			createEvent(1000, "MustafarObiwanCave", "finishBossIntermission", pBuilding, epoch .. "|" .. (attempts - 1))
		else
			printLuaError("MustafarObiwanCave: combat did not clear during intermission")
		end
		return
	end
	AiAgent(pBoss):healPrimaryHAMIfOutOfCombat()
	writeData(self:key("phase"), 10)
	createEvent(10000, "MustafarObiwanCave", "spawnWave", pBuilding, epoch .. "|3")
end

function MustafarObiwanCave:windup(pBuilding, epoch)
	local phase = readData(self:key("phase"))
	if (pBuilding == nil or tonumber(epoch) ~= readData(self:key("epoch")) or (phase ~= 5 and phase ~= 7)) then return end
	local pBoss = getSceneObject(readData(self:key("boss")))
	if (pBoss == nil or CreatureObject(pBoss):isDead()) then return end
	local token = readData(self:key("windup")) + 1
	local attack = getRandomNumber(1, #self.forceAttacks)
	writeData(self:key("windup"), token)
	writeData(self:key("attack"), attack)
	SceneObject(pBoss):playEffect("clienteffect/pl_force_tangle.cef", "")
	CreatureObject(pBoss):doAnimation(self.forceAttacks[attack][3])
	createEvent(15000, "MustafarObiwanCave", "executeForceAttack", pBuilding, epoch .. "|" .. token)
end

function MustafarObiwanCave:onBossDamaged(pBoss, pAttacker, damage)
	if (pBoss ~= nil and damage ~= nil and damage > 2000) then
		local token = readData(self:key("windup"))
		if (readData(self:key("attack")) ~= 0 and token > 0) then
			writeStringData(SceneObject(pBoss):getObjectID() .. ":obiInterrupted", tostring(token))
		end
	end
	return 0
end

function MustafarObiwanCave:executeForceAttack(pBuilding, args)
	local epoch, token = string.match(args, "^(%d+)|(%d+)$")
	epoch, token = tonumber(epoch), tonumber(token)
	local phase = readData(self:key("phase"))
	if (pBuilding == nil or token == nil or epoch ~= readData(self:key("epoch"))
		or token ~= readData(self:key("windup")) or (phase ~= 5 and phase ~= 7)) then return end
	local id = readData(self:key("boss"))
	local pBoss, pOwner = getSceneObject(id), self:ownerInside()
	local attack = self.forceAttacks[readData(self:key("attack"))]
	if (pBoss == nil or pOwner == nil or attack == nil or CreatureObject(pBoss):isDead()) then return end
	local interrupted = readStringPairWithObjectLocks(pBoss, nil, id .. ":obiInterrupted", "")
	deleteData(self:key("attack"))
	if (tonumber(interrupted) ~= token) then
		SceneObject(pOwner):playEffect(attack[4], "")
		CreatureObject(pOwner):inflictDamage(pBoss, 0, getRandomNumber(attack[1], attack[2]), 1)
	end
	createEvent(getRandomNumber(10, 20) * 1000, "MustafarObiwanCave", "windup", pBuilding, tostring(epoch))
end

function MustafarObiwanCave:onBossKilled(pBoss)
	if (pBoss == nil) then return 1 end
	local pBuilding = getSceneObject(self.buildingId)
	if (pBuilding ~= nil) then
		createEvent(1, "MustafarObiwanCave", "handleBossDeath", pBuilding,
			SceneObject(pBoss):getObjectID() .. "|" .. readData(self:key("epoch")))
	end
	return 1
end

function MustafarObiwanCave:handleBossDeath(pBuilding, args)
	local id, epoch = string.match(args, "^(%d+)|(%d+)$")
	id, epoch = tonumber(id), tonumber(epoch)
	if (pBuilding == nil or id == nil or epoch ~= readData(self:key("epoch"))
		or readData(self:key("phase")) ~= 7 or readData(self:key("boss")) ~= id) then return end
	writeData(self:key("phase"), 8)
	local pOwner = self:ownerInside()
	if (pOwner ~= nil) then
		self:clearOwnerBuff(pOwner)
		CreatureObject(pOwner):sendSystemMessage("Choose whether to destroy or take the crystal.")
	end
end

function MustafarObiwanCave:completeChoice(pBuilding, args)
	local epoch, playerId, crystalId, choice = string.match(args, "^(%d+)|(%d+)|(%d+)|(%d+)$")
	epoch, playerId, crystalId, choice = tonumber(epoch), tonumber(playerId), tonumber(crystalId), tonumber(choice)
	if (pBuilding == nil or epoch ~= readData(self:key("epoch")) or readData(self:key("phase")) ~= 8
		or playerId ~= readData(self:key("owner")) or crystalId ~= readData(self:key("crystal"))
		or (choice ~= 20 and choice ~= 21)) then
		return
	end
	local pPlayer, pCrystal = self:ownerInside(), getSceneObject(crystalId)
	if (pPlayer == nil or pCrystal == nil or CreatureObject(pPlayer):isDead()
		or CreatureObject(pPlayer):isIncapacitated() or not SceneObject(pPlayer):isInRangeWithObject(pCrystal, 8)) then
		return
	end
	local pInventory = SceneObject(pPlayer):getSlottedObject("inventory")
	if (pInventory == nil) then
		printLuaError("MustafarObiwanCave: owner has no inventory")
		CreatureObject(pPlayer):sendSystemMessage("Your reward could not be delivered. Please try again.")
		return
	end
	local group = choice == 20 and "mustafar_finale_retaliation_reward" or "mustafar_finale_lair_crystal_reward"
	local itemId = createLoot(pInventory, group, 0, true)
	if (itemId == nil or itemId == 0) then
		printLuaError("MustafarObiwanCave: failed to create reward " .. group)
		CreatureObject(pPlayer):sendSystemMessage("Your reward could not be delivered. Check your inventory and try again.")
		return
	end
	writeData(self:key("phase"), 11)
	if (choice == 20) then
		SceneObject(pCrystal):playEffect("clienteffect/mustafar/som_force_crystal_destruction.cef", "")
	else
		SceneObject(pCrystal):playEffect("clienteffect/pl_force_healing.cef", "")
	end
	SceneObject(pCrystal):destroyObjectFromWorld()
	deleteData(self:key("crystal"))
	CreatureObject(pPlayer):sendSystemMessage("Your crystal reward has been placed in your inventory.")
	-- NGE obiwan_event_manager: destroying the crystal is the good ending, taking it the bad one.
	MustafarInstances:awardBadge(pPlayer, choice == 20 and MustafarInstances.badges.obiwan_story_good or MustafarInstances.badges.obiwan_story_bad)
end

MustafarObiwanCrystalMenuComponent = {}

function MustafarObiwanCrystalMenuComponent:fillObjectMenuResponse(pCrystal, pMenuResponse, pPlayer)
	local cave = MustafarObiwanCave
	if (pPlayer == nil or SceneObject(pPlayer):getObjectID() ~= readData(cave:key("owner"))) then return end
	local response = LuaObjectMenuResponse(pMenuResponse)
	if (readData(cave:key("phase")) == 8) then
		response:addRadialMenuItem(20, 3, "Destroy the crystal")
		response:addRadialMenuItem(21, 3, "Take the crystal")
	end
end

function MustafarObiwanCrystalMenuComponent:handleObjectMenuSelect(pCrystal, pPlayer, selectedID)
	local cave = MustafarObiwanCave
	if (pCrystal ~= nil and pPlayer ~= nil and (selectedID == 20 or selectedID == 21)
		and SceneObject(pPlayer):getObjectID() == readData(cave:key("owner"))
		and readData(cave:key("phase")) == 8
		and SceneObject(pCrystal):getObjectID() == readData(cave:key("crystal"))
		and SceneObject(pPlayer):isInRangeWithObject(pCrystal, 8)) then
		local pBuilding = getSceneObject(cave.buildingId)
		if (pBuilding == nil) then
			printLuaError("MustafarObiwanCave: missing building while selecting reward")
			CreatureObject(pPlayer):sendSystemMessage("Your reward could not be delivered. Please try again.")
		else
			createEvent(1, "MustafarObiwanCave", "completeChoice", pBuilding,
				readData(cave:key("epoch")) .. "|" .. SceneObject(pPlayer):getObjectID() .. "|"
				.. SceneObject(pCrystal):getObjectID() .. "|" .. selectedID)
		end
	end
	return 0
end

MustafarInstances.resetHandlers["obiwan_crystal_cave"] = function(_, pBuilding)
	MustafarObiwanCave:reset(pBuilding)
end
