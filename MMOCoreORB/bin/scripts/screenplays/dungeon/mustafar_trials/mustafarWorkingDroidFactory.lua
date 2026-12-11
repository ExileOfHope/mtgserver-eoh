MustafarWorkingDroidFactory = ScreenPlay:new {
	planet = "mustafar",
	buildingId = 700003781,
	-- Seconds after the first HK-58 dies for the second to die too, or the first respawns. NGE 15; raised so one player
	-- can finish both 230k-Health twins (user, 2026-12-08).
	twinRespawnDelay = 60,
	bombDamage = 0.026, -- share of each player's maximum Health: NGE 500 of about 19,150, so it tracks the player's Health as in the Uplink cave
	-- Balance logging for playtests, as in the Uplink cave: every hit of at least logMinDamage goes to lua.log, plus a
	-- 5 s summary of damage in and out, the first player's Health and what is still alive. Set damageLog false to stop it.
	damageLog = true,
	logMinDamage = 1,
	gatedRooms = { "hall7", "hall13", "centralroom28" },
	guardianTerminalTemplate = "object/tangible/dungeon/mustafar/decrepit_droid_factory/access_controller.iff",
	terminals = {
		guardianTerminal = {
			cell = "mainroom27", room = "hall2",
			position = { 88.0126, -11.7154, -14.1607 }, yaw = -89.9543,
			component = "MustafarGuardianTerminalMenuComponent",
		},
		mainHallTerminal = {
			cell = "hall1", room = "mainroom27",
			position = { 20.1561, -11.6521, 32.9993 }, yaw = 179.909,
			component = "MustafarMainHallTerminalMenuComponent",
		},
	},
	devistatorDevices = {
		inhibitor = {
			cell = "smallroom4", position = { 95.4285, -20, -0.959162 }, yaw = 0,
			template = "object/tangible/dungeon/mustafar/working_droid_factory/inhibitor_storage.iff",
			component = "MustafarDevistatorInhibitorMenuComponent",
		},
		repair = {
			cell = "smallroom6", position = { 119.986, -28, 73.0647 }, yaw = 180,
			template = "object/tangible/dungeon/mustafar/working_droid_factory/reactive_repair_module.iff",
			component = "MustafarDevistatorRepairMenuComponent",
		},
	},
	assemblyStations = {
		{ cell = "smallroom11", position = { 80.0664, -38, -84.7532 }, exit = { 79.8266, -38, -67.362 } },
		{ cell = "smallroom12", position = { 47.9865, -38, -84.7016 }, exit = { 48.1674, -38, -67.8793 } },
	},
	assemblyWaves = {
		[0] = { "working_blastromech", 2, true },
		[1] = { "working_assassin_droid", 2, true },
		[2] = { "working_repair_droid", 2, false },
		[3] = { "working_blastromech", 2, true },
		[4] = { "working_detonation_droid", 3, true },
		[5] = { "working_assassin_droid", 2, false },
		[6] = { "working_detonation_droid", 3, true },
	},
	assemblyPatrolPoints = {
		{ 81.4874, -38, -44.4998 }, { 72.6973, -38, -53.1051 },
		{ 78.7465, -38, -59.3807 }, { 66.8544, -38, -64.0649 },
		{ 64.4176, -38, -44.3947 }, { 58.4861, -38, -50.2865 },
		{ 55.4662, -38, -58.7048 }, { 58.4886, -38, -61.2072 },
		{ 55.1984, -38, -41.9825 }, { 47.3034, -38, -52.8725 },
		{ 49.6695, -38, -64.287 },
	},
}

registerScreenPlay("MustafarWorkingDroidFactory", true)

function MustafarWorkingDroidFactory:start()
	if (not isZoneEnabled(self.planet)) then
		return
	end

	local pBuilding = getSceneObject(self.buildingId)

	for key, terminal in pairs(self.terminals) do
		self:setupTerminal(pBuilding, key, terminal)
	end

	local devicesReady = true
	for key, device in pairs(self.devistatorDevices) do
		if (not self:setupTerminal(pBuilding, key, device)) then
			devicesReady = false
		end
	end
	writeData(self:getStateKey("devistatorDevicesReady"), devicesReady and 1 or 0)
	self:resetInstance(pBuilding, false)
	for index = 1, #self.assemblyStations do
		if (getSceneObject(readData(self:getStateKey("assemblyStation" .. index))) == nil) then
			self:createAssemblyStation(pBuilding, index)
		end
	end
	if (pBuilding ~= nil) then
		createEvent(1000, "MustafarWorkingDroidFactory", "watchHKTrigger", pBuilding, "")
		if (self.damageLog) then
			createEvent(1000, "MustafarWorkingDroidFactory", "logTick", pBuilding, "")
		end
	end
end

-- Watch an object's damage for the balance log. A flag per object stops duplicate observers when it is watched again.
function MustafarWorkingDroidFactory:watch(pObject, role)
	if (not self.damageLog or pObject == nil) then return end
	local id = SceneObject(pObject):getObjectID()
	if (readStringData(id .. ":workingLogRole") == "") then
		createObserver(DAMAGERECEIVED, "MustafarWorkingDroidFactory", "onDamageLogged", pObject)
	end
	writeStringData(id .. ":workingLogRole", role)
end

function MustafarWorkingDroidFactory:onDamageLogged(pObject, pAttacker, damage)
	if (not self.damageLog or pObject == nil or damage == nil or damage < self.logMinDamage) then
		return 0
	end
	local target = readStringData(SceneObject(pObject):getObjectID() .. ":workingLogRole")
	local attacker = "unknown"
	if (pAttacker ~= nil) then
		attacker = readStringData(SceneObject(pAttacker):getObjectID() .. ":workingLogRole")
		if (attacker == "") then attacker = "other" end
	end
	local direction = target == "player" and "In" or "Out"
	writeData(self:getStateKey("log" .. direction), readData(self:getStateKey("log" .. direction)) + damage)
	writeData(self:getStateKey("log" .. direction .. "Hits"), readData(self:getStateKey("log" .. direction .. "Hits")) + 1)
	printLuaError("MustafarWorkingDroidFactory: hit " .. attacker .. " -> " .. target .. " " .. math.floor(damage))
	return 0
end

-- Calls callback(pObject) for everything in the building's cells.
function MustafarWorkingDroidFactory:forEachObject(pBuilding, callback)
	local building = BuildingObject(pBuilding)
	for i = 1, building:getTotalCellNumber(), 1 do
		local pCell = building:getCell(i)
		if (pCell ~= nil) then
			for j = 0, SceneObject(pCell):getContainerObjectsSize() - 1 do
				local pObject = SceneObject(pCell):getContainerObject(j)
				if (pObject ~= nil) then callback(pObject) end
			end
		end
	end
end

-- Every second: watch players that have come in, and every 5 s with traffic log damage out and in, the first player's
-- Health and how many hostile mobiles are alive.
function MustafarWorkingDroidFactory:logTick(pBuilding)
	if (not self.damageLog or pBuilding == nil) then return end
	createEvent(1000, "MustafarWorkingDroidFactory", "logTick", pBuilding, "")
	local players, alive, health, maxHealth = 0, 0, 0, 0
	self:forEachObject(pBuilding, function(pObject)
		if (SceneObject(pObject):isPlayerCreature()) then
			players = players + 1
			self:watch(pObject, "player")
			if (maxHealth == 0) then
				health, maxHealth = CreatureObject(pObject):getHAM(0), CreatureObject(pObject):getMaxHAM(0)
			end
		elseif (SceneObject(pObject):isAiAgent() and not CreatureObject(pObject):isDead()) then
			alive = alive + 1
		end
	end)
	local now = getTimestampMilli()
	if (players == 0 or now < readData(self:getStateKey("logAt"))) then return end
	writeData(self:getStateKey("logAt"), now + 5000)
	local out, into = readData(self:getStateKey("logOut")), readData(self:getStateKey("logIn"))
	local outHits, inHits = readData(self:getStateKey("logOutHits")), readData(self:getStateKey("logInHits"))
	for _, name in ipairs({ "logOut", "logIn", "logOutHits", "logInHits" }) do
		writeData(self:getStateKey(name), 0)
	end
	if (out == 0 and into == 0) then return end
	printLuaError("MustafarWorkingDroidFactory fight: out " .. math.floor(out) .. " (" .. outHits .. " hits, "
		.. math.floor(out / 5) .. "/s) in " .. math.floor(into) .. " (" .. inHits .. " hits, " .. math.floor(into / 5)
		.. "/s) player Health " .. health .. "/" .. maxHealth .. " alive: mobiles " .. alive)
end

function MustafarWorkingDroidFactory:setupTerminal(pBuilding, key, terminal)
	if (pBuilding == nil or not SceneObject(pBuilding):isBuildingObject()) then
		printLuaError("MustafarWorkingDroidFactory: missing Working Droid Factory building")
		return false
	end

	local pCell = BuildingObject(pBuilding):getNamedCell(terminal.cell)

	if (pCell == nil) then
		printLuaError("MustafarWorkingDroidFactory: missing terminal cell " .. terminal.cell)
		return false
	end

	local pExisting = getSceneObject(readData(self:getStateKey(key)))

	if (pExisting ~= nil) then
		return true
	end

	local position = terminal.position
	local pTerminal = spawnSceneObject(self.planet, terminal.template or self.guardianTerminalTemplate, position[1], position[2], position[3], SceneObject(pCell):getObjectID(), math.rad(terminal.yaw))

	if (pTerminal == nil) then
		printLuaError("MustafarWorkingDroidFactory: failed to spawn " .. key)
		return false
	end

	SceneObject(pTerminal):setObjectMenuComponent(terminal.component)
	writeData(self:getStateKey(key), SceneObject(pTerminal):getObjectID())
	return true
end

function MustafarWorkingDroidFactory:watchHKTrigger(pBuilding)
	if (pBuilding == nil) then
		return
	end
	local pCell = BuildingObject(pBuilding):getNamedCell("mainroom27")
	if (pCell == nil) then
		printLuaError("MustafarWorkingDroidFactory: missing HK trigger cell")
		return
	end
	local cellID = SceneObject(pCell):getObjectID()
	for _, id in ipairs(SceneObject(pCell):getContainerObjectIds()) do
		local pPlayer = getSceneObject(id)
		if (pPlayer ~= nil and SceneObject(pPlayer):isPlayerCreature()
			and SceneObject(pPlayer):getParentID() == cellID) then
			local player = SceneObject(pPlayer)
			local x, z, y = player:getPositionX(), player:getPositionZ(), player:getPositionY()
			if (math.abs(z + 24) < 2) then
				if (readData(self:getStateKey("hkSpawned")) == 0
					and (x - 27.5344) ^ 2 + (y - 14.9757) ^ 2 <= 16) then
					self:spawnHK(pBuilding)
				elseif (readData(self:getStateKey("hkSpawned")) == 1
					and readData(self:getStateKey("hkDetonated")) == 0
					and (x - 41) ^ 2 + (y + 0.938632) ^ 2 <= 16) then
					self:detonateHK(pBuilding, tostring(readData(self:getStateKey("instanceEpoch"))))
				end
			end
		end
	end
	createEvent(1000, "MustafarWorkingDroidFactory", "watchHKTrigger", pBuilding, "")
end

function MustafarWorkingDroidFactory:spawnHK(pBuilding)
	local pStart = BuildingObject(pBuilding):getNamedCell("mainroom27")
	local pDestination = BuildingObject(pBuilding):getNamedCell("smallroom20")
	if (pStart == nil or pDestination == nil) then
		printLuaError("MustafarWorkingDroidFactory: missing HK path cell")
		return
	end
	local pHK = spawnMobile(self.planet, "hk47", 0, 53, -24, -0.697884, 0, SceneObject(pStart):getObjectID())
	if (pHK == nil) then
		printLuaError("MustafarWorkingDroidFactory: failed to spawn HK-47")
		return
	end
	CreatureObject(pHK):setPvpStatusBitmask(0)
	AiAgent(pHK):setNextPosition(11.3973, -24, -0.856559, SceneObject(pDestination):getObjectID())
	writeData(self:getStateKey("hkObject"), SceneObject(pHK):getObjectID())
	writeData(self:getStateKey("hkSpawned"), 1)
	createEvent(20000, "MustafarWorkingDroidFactory", "detonateHK", pBuilding,
		tostring(readData(self:getStateKey("instanceEpoch"))))
end

function MustafarWorkingDroidFactory:detonateHK(pBuilding, epoch)
	if (pBuilding == nil or tonumber(epoch) ~= readData(self:getStateKey("instanceEpoch"))
		or readData(self:getStateKey("hkSpawned")) ~= 1 or readData(self:getStateKey("hkDetonated")) == 1) then
		return
	end
	local pCell = BuildingObject(pBuilding):getNamedCell("mainroom27")
	if (pCell == nil) then
		printLuaError("MustafarWorkingDroidFactory: missing HK explosion cell")
		return
	end
	local cell = SceneObject(pCell)
	local cellID = cell:getObjectID()
	writeData(self:getStateKey("hkDetonated"), 1)
	playClientEffectLoc(pBuilding, "clienteffect/avatar_explosion_01.cef", self.planet, 24.5, -24, -1.1561, cellID)
	local victims = {}
	for _, id in ipairs(cell:getContainerObjectIds()) do
		local pPlayer = getSceneObject(id)
		if (pPlayer ~= nil and SceneObject(pPlayer):isPlayerCreature()
			and SceneObject(pPlayer):getParentID() == cellID) then
			local player = SceneObject(pPlayer)
			local x, z, y = player:getPositionX() - 41, player:getPositionZ() + 24, player:getPositionY() + 0.938632
			if (x * x + z * z + y * y <= 100) then
				victims[#victims + 1] = pPlayer
			end
		end
	end
	for _, pPlayer in ipairs(victims) do
		SceneObject(pPlayer):teleport(48, -24, -1, cellID)
	end
	createEvent(1000, "MustafarWorkingDroidFactory", "hkExplosion", pBuilding, epoch .. "|2")
	createEvent(3000, "MustafarWorkingDroidFactory", "hkExplosion", pBuilding, epoch .. "|3")
	createEvent(5000, "MustafarWorkingDroidFactory", "hkTaunt", pBuilding, epoch)
end

function MustafarWorkingDroidFactory:hkExplosion(pBuilding, args)
	local epoch, stage = string.match(args, "^(%d+)|(%d+)$")
	epoch, stage = tonumber(epoch), tonumber(stage)
	if (pBuilding == nil or epoch == nil or epoch ~= readData(self:getStateKey("instanceEpoch"))
		or readData(self:getStateKey("hkDetonated")) ~= 1 or (stage ~= 2 and stage ~= 3)) then
		return
	end
	local pCell = BuildingObject(pBuilding):getNamedCell("mainroom27")
	if (pCell ~= nil) then
		local effect = stage == 2 and "clienteffect/avatar_explosion_02.cef" or "clienteffect/avatar_room_explosion.cef"
		local y = stage == 2 and -1.84009 or -0.361883
		playClientEffectLoc(pBuilding, effect, self.planet, 24.5, -24, y, SceneObject(pCell):getObjectID())
	end
end

function MustafarWorkingDroidFactory:hkTaunt(pBuilding, epoch)
	if (pBuilding == nil or tonumber(epoch) ~= readData(self:getStateKey("instanceEpoch"))
		or readData(self:getStateKey("hkDetonated")) ~= 1) then
		return
	end
	local pHK = getSceneObject(readData(self:getStateKey("hkObject")))
	if (pHK == nil) then
		printLuaError("MustafarWorkingDroidFactory: HK-47 disappeared before the taunt")
		return
	end
	self:broadcast(pBuilding, "@mustafar/working_droid_factory:hk47_taunt")
	createEvent(20000, "MustafarWorkingDroidFactory", "removeHK", pBuilding, epoch)
	createEvent(12000, "MustafarWorkingDroidFactory", "beginDoomEncounter", pBuilding, epoch)
end

function MustafarWorkingDroidFactory:removeHK(pBuilding, epoch)
	if (pBuilding == nil or tonumber(epoch) ~= readData(self:getStateKey("instanceEpoch"))) then
		return
	end
	local pHK = getSceneObject(readData(self:getStateKey("hkObject")))
	if (pHK ~= nil) then
		SceneObject(pHK):destroyObjectFromWorld()
	end
	deleteData(self:getStateKey("hkObject"))
end

function MustafarWorkingDroidFactory:getDoomMobiles(name)
	local result = {}
	for index, spawn in ipairs(MustafarInteriorSpawnData.working_droid_factory.spawns) do
		if (spawn[1] == name) then
			local pMobile = getSceneObject(readData("mustafarInterior:working_droid_factory:" .. index))
			if (pMobile ~= nil and not CreatureObject(pMobile):isDead()) then
				result[#result + 1] = pMobile
			end
		end
	end
	return result
end

function MustafarWorkingDroidFactory:setDoomHand(pHand, active, primary, pTarget)
	local id = SceneObject(pHand):getObjectID()
	local wasActive = readData(id .. ":mustafarDoomActive") == 1
	writeData(id .. ":mustafarDoomActive", active and 1 or 0)
	CreatureObject(pHand):setPvpStatusBitmask(active and readData(id .. ":mustafarDoomPvp") or 0)
	CreatureObject(pHand):setCustomObjectName(primary and "Doom Bringer" or "a hand of doom")
	AiAgent(pHand):setScriptDamageImmune(not primary)
	if (active and pTarget ~= nil) then
		AiAgent(pHand):addDefender(pTarget)
		AiAgent(pHand):setFollowObject(pTarget)
	elseif (wasActive or CreatureObject(pHand):isInCombat()) then
		AiAgent(pHand):leash(true)
	end
end

function MustafarWorkingDroidFactory:beginDoomEncounter(pBuilding, epoch)
	if (pBuilding == nil or tonumber(epoch) ~= readData(self:getStateKey("instanceEpoch"))
		or readData(self:getStateKey("doomPhase")) ~= 0
		or readData(self:getStateKey("hkDetonated")) ~= 1) then
		return
	end
	local configured = 0
	for index, spawn in ipairs(MustafarInteriorSpawnData.working_droid_factory.spawns) do
		if (spawn[1] == "working_hand_of_doom") then
			configured = configured + 1
			if (MustafarInteriorSpawns:spawnSlot(nil, "working_droid_factory:" .. index) == nil) then
				printLuaError("MustafarWorkingDroidFactory: unable to restore Doom hand; retrying")
				createEvent(10000, "MustafarWorkingDroidFactory", "beginDoomEncounter", pBuilding, epoch)
				return
			end
		end
	end
	if (configured ~= 6) then
		printLuaError("MustafarWorkingDroidFactory: expected six Doom hands, found " .. configured)
		return
	end
	local pCell = BuildingObject(pBuilding):getNamedCell("mediumroom18")
	if (pCell == nil) then
		printLuaError("MustafarWorkingDroidFactory: missing Doom Bringer cell")
		return
	end
	local pTarget = spawnSceneObject(self.planet,
		"object/tangible/dungeon/mustafar/working_droid_factory/radioactive_pile.iff",
		-20.0197, -28, 40.8667, SceneObject(pCell):getObjectID(), 0)
	if (pTarget == nil) then
		printLuaError("MustafarWorkingDroidFactory: failed to spawn Doom Bringer target; retrying")
		createEvent(10000, "MustafarWorkingDroidFactory", "beginDoomEncounter", pBuilding, epoch)
		return
	end
	writeData(self:getStateKey("doomTarget"), SceneObject(pTarget):getObjectID())
	TangibleObject(pTarget):setMaxCondition(200000)
	TangibleObject(pTarget):setPvpStatusBitmask(ATTACKABLE)
	createObserver(OBJECTDISABLED, "MustafarWorkingDroidFactory", "onDoomTargetDisabled", pTarget)
	writeData(self:getStateKey("doomPhase"), 1)
	deleteData(self:getStateKey("doomCycle"))
	self:cycleDoomHands(pBuilding, epoch)
end

function MustafarWorkingDroidFactory:cycleDoomHands(pBuilding, epoch)
	if (pBuilding == nil or tonumber(epoch) ~= readData(self:getStateKey("instanceEpoch"))
		or readData(self:getStateKey("doomPhase")) ~= 1) then
		return
	end
	local hands = self:getDoomMobiles("working_hand_of_doom")
	if (#hands == 0) then
		writeData(self:getStateKey("doomPhase"), 2)
		createEvent(5000, "MustafarWorkingDroidFactory", "activateDoomBringer", pBuilding, epoch)
		return
	end
	local active, inactive = {}, {}
	for _, pHand in ipairs(hands) do
		local id = SceneObject(pHand):getObjectID()
		local list = readData(id .. ":mustafarDoomActive") == 1 and active or inactive
		list[#list + 1] = pHand
	end
	local cycle = readData(self:getStateKey("doomCycle"))
	if (cycle >= 3 and #hands > 3 and #inactive > 0) then
		active, inactive = inactive, active
		cycle = 0
	end
	while (#active < 3 and #inactive > 0) do
		active[#active + 1] = table.remove(inactive, getRandomNumber(1, #inactive))
	end
	while (#active > 3) do
		inactive[#inactive + 1] = table.remove(active)
	end
	local primary = active[getRandomNumber(1, #active)]
	local pTarget = getSceneObject(readData(self:getStateKey("doomTarget")))
	if (pTarget == nil) then
		printLuaError("MustafarWorkingDroidFactory: Doom Bringer target disappeared; failing encounter")
		self:doomTargetDestroyed(pBuilding, readData(self:getStateKey("doomTarget")) .. "|" .. epoch)
		return
	end
	for _, pHand in ipairs(active) do
		self:setDoomHand(pHand, true, pHand == primary, pTarget)
	end
	for _, pHand in ipairs(inactive) do
		self:setDoomHand(pHand, false, false, nil)
	end
	writeData(self:getStateKey("doomCycle"), cycle + 1)
	createEvent(15000, "MustafarWorkingDroidFactory", "cycleDoomHands", pBuilding, epoch)
end

function MustafarWorkingDroidFactory:activateDoomBringer(pBuilding, epoch)
	if (pBuilding == nil or tonumber(epoch) ~= readData(self:getStateKey("instanceEpoch"))
		or readData(self:getStateKey("doomPhase")) ~= 2) then
		return
	end
	local bosses = self:getDoomMobiles("working_doom_bringer")
	if (#bosses == 0) then
		printLuaError("MustafarWorkingDroidFactory: missing Doom Bringer after hand encounter")
		return
	end
	local pBoss = bosses[1]
	CreatureObject(pBoss):setPvpStatusBitmask(readData(SceneObject(pBoss):getObjectID() .. ":mustafarDoomPvp"))
end

function MustafarWorkingDroidFactory:queueDoomHandKilled(pHand, slot)
	local pBuilding = getSceneObject(self.buildingId)
	if (pBuilding == nil) then
		printLuaError("MustafarWorkingDroidFactory: missing building while recording hand death")
		return
	end
	createEvent(1, "MustafarWorkingDroidFactory", "onDoomHandKilled", pBuilding,
		slot .. "|" .. SceneObject(pHand):getObjectID() .. "|" .. readData(self:getStateKey("instanceEpoch")))
end

function MustafarWorkingDroidFactory:onDoomHandKilled(pBuilding, args)
	local slot, id, epoch = string.match(args, "^([%w_]+:%d+)|(%d+)|(%d+)$")
	id, epoch = tonumber(id), tonumber(epoch)
	if (pBuilding == nil or slot == nil or epoch ~= readData(self:getStateKey("instanceEpoch"))
		or readData("mustafarInterior:" .. slot) ~= id) then
		return
	end
	deleteStringData(id .. ":mustafarInteriorSlot")
	deleteData(id .. ":mustafarDoomPvp")
	deleteData(id .. ":mustafarDoomActive")
	deleteData("mustafarInterior:" .. slot)
end

function MustafarWorkingDroidFactory:onDoomTargetDisabled(pTarget)
	if (pTarget == nil) then
		return 1
	end
	local id = SceneObject(pTarget):getObjectID()
	local pBuilding = getSceneObject(self.buildingId)
	if (pBuilding ~= nil and readData(self:getStateKey("doomTarget")) == id) then
		local epoch = readData(self:getStateKey("instanceEpoch"))
		writeStringData(self:getStateKey("doomTargetDisabled"), id .. "|" .. epoch)
		createEvent(1, "MustafarWorkingDroidFactory", "doomTargetDestroyed", pBuilding,
			id .. "|" .. epoch)
	end
	return 1
end

function MustafarWorkingDroidFactory:doomTargetDestroyed(pBuilding, args)
	local id, epoch = string.match(args, "^(%d+)|(%d+)$")
	id, epoch = tonumber(id), tonumber(epoch)
	local phase = readData(self:getStateKey("doomPhase"))
	if (pBuilding == nil or id == nil or epoch ~= readData(self:getStateKey("instanceEpoch"))
		or readData(self:getStateKey("doomTarget")) ~= id or (phase ~= 1 and phase ~= 2)) then
		return
	end
	writeData(self:getStateKey("doomPhase"), 4)
	for _, pHand in ipairs(self:getDoomMobiles("working_hand_of_doom")) do
		self:setDoomHand(pHand, false, false, nil)
	end
	for _, pBoss in ipairs(self:getDoomMobiles("working_doom_bringer")) do
		CreatureObject(pBoss):setPvpStatusBitmask(0)
		if (CreatureObject(pBoss):isInCombat()) then
			AiAgent(pBoss):leash(true)
		end
	end
	self:broadcast(pBuilding, "@mustafar/working_droid_factory:doom_failure")
	local pTarget = getSceneObject(id)
	if (pTarget ~= nil) then
		SceneObject(pTarget):playEffect("clienteffect/combat_explosion_lair_large.cef", "")
	end
	createEvent(3000, "MustafarWorkingDroidFactory", "closeDoomFailure", pBuilding, tostring(epoch))
end

function MustafarWorkingDroidFactory:closeDoomFailure(pBuilding, epoch)
	if (pBuilding == nil or tonumber(epoch) ~= readData(self:getStateKey("instanceEpoch"))
		or readData(self:getStateKey("doomPhase")) ~= 4) then
		return
	end
	local players = {}
	for i = 1, BuildingObject(pBuilding):getTotalCellNumber() do
		local pCell = BuildingObject(pBuilding):getCell(i)
		if (pCell ~= nil) then
			local cellID = SceneObject(pCell):getObjectID()
			for _, id in ipairs(SceneObject(pCell):getContainerObjectIds()) do
				local pPlayer = getSceneObject(id)
				if (pPlayer ~= nil and SceneObject(pPlayer):isPlayerCreature()
					and SceneObject(pPlayer):getParentID() == cellID) then
					players[#players + 1] = pPlayer
				end
			end
		end
	end
	for _, pPlayer in ipairs(players) do
		MustafarInstances:exitInstance(pPlayer, "working_droid_factory")
	end
	self:resetInstance(pBuilding, true)
end

function MustafarWorkingDroidFactory:resetDoom()
	local id = readData(self:getStateKey("doomTarget"))
	local pTarget = getSceneObject(id)
	deleteData(self:getStateKey("doomTarget"))
	if (pTarget ~= nil) then
		SceneObject(pTarget):destroyObjectFromWorld()
	end
	deleteStringData(self:getStateKey("doomTargetDisabled"))
	for _, pHand in ipairs(self:getDoomMobiles("working_hand_of_doom")) do
		self:setDoomHand(pHand, false, false, nil)
		AiAgent(pHand):healPrimaryHAMIfOutOfCombat()
	end
	for _, pBoss in ipairs(self:getDoomMobiles("working_doom_bringer")) do
		CreatureObject(pBoss):setPvpStatusBitmask(0)
		if (CreatureObject(pBoss):isInCombat()) then
			AiAgent(pBoss):leash(true)
		end
		AiAgent(pBoss):healPrimaryHAMIfOutOfCombat()
	end
	deleteData(self:getStateKey("doomPhase"))
	deleteData(self:getStateKey("doomCycle"))
end

function MustafarWorkingDroidFactory:healDoomAfterReset(pBuilding, args)
	local epoch, attempts = string.match(args, "^(%d+)|(%d+)$")
	epoch, attempts = tonumber(epoch), tonumber(attempts)
	if (pBuilding == nil or epoch == nil or epoch ~= readData(self:getStateKey("instanceEpoch"))
		or readData(self:getStateKey("doomPhase")) ~= 0) then
		return
	end
	local busy = false
	for _, name in ipairs({ "working_hand_of_doom", "working_doom_bringer" }) do
		for _, pMobile in ipairs(self:getDoomMobiles(name)) do
			if (CreatureObject(pMobile):isInCombat()) then
				busy = true
			else
				AiAgent(pMobile):healPrimaryHAMIfOutOfCombat()
			end
		end
	end
	if (busy and attempts > 1) then
		createEvent(1000, "MustafarWorkingDroidFactory", "healDoomAfterReset", pBuilding, epoch .. "|" .. (attempts - 1))
	elseif (busy) then
		printLuaError("MustafarWorkingDroidFactory: Doom combat did not clear during reset")
	end
end

function MustafarWorkingDroidFactory:createAssemblyStation(pBuilding, index)
	local station = self.assemblyStations[index]
	local pCell = pBuilding ~= nil and BuildingObject(pBuilding):getNamedCell(station.cell) or nil
	if (pCell == nil) then
		printLuaError("MustafarWorkingDroidFactory: missing assembly station cell " .. station.cell)
		return nil
	end

	local key = self:getStateKey("assemblyStation" .. index)
	local pOld = getSceneObject(readData(key))
	if (pOld ~= nil) then
		deleteData(SceneObject(pOld):getObjectID() .. ":mustafarAssemblyIndex")
		deleteStringData(SceneObject(pOld):getObjectID() .. ":mustafarAssemblyDisabled")
		SceneObject(pOld):destroyObjectFromWorld()
	end
	deleteData(key)
	local pos = station.position
	local pStation = spawnSceneObject(self.planet,
		"object/tangible/dungeon/mustafar/working_droid_factory/rapid_assembly_station.iff",
		pos[1], pos[2], pos[3], SceneObject(pCell):getObjectID(), 0)
	if (pStation == nil) then
		printLuaError("MustafarWorkingDroidFactory: failed to spawn assembly station " .. index)
		return nil
	end
	local id = SceneObject(pStation):getObjectID()
	writeData(key, id)
	writeData(id .. ":mustafarAssemblyIndex", index)
	deleteData(self:getStateKey("assemblyDisabled" .. index))
	TangibleObject(pStation):setMaxCondition(50000)
	TangibleObject(pStation):setPvpStatusBitmask(0)
	createObserver(OBJECTDISABLED, "MustafarWorkingDroidFactory", "onAssemblyDisabled", pStation)
	return pStation
end

function MustafarWorkingDroidFactory:onAssemblyDisabled(pStation)
	if (pStation == nil) then
		return 1
	end
	local id = SceneObject(pStation):getObjectID()
	local index = readData(id .. ":mustafarAssemblyIndex")
	local pBuilding = getSceneObject(self.buildingId)
	if (index > 0 and pBuilding ~= nil) then
		writeStringData(id .. ":mustafarAssemblyDisabled", "1")
		createEvent(1, "MustafarWorkingDroidFactory", "disableAssemblyStation", pBuilding,
			index .. "|" .. id .. "|" .. readData(self:getStateKey("instanceEpoch")))
	end
	return 1
end

function MustafarWorkingDroidFactory:disableAssemblyStation(pBuilding, args)
	local index, id, epoch = string.match(args, "^(%d+)|(%d+)|(%d+)$")
	index, id, epoch = tonumber(index), tonumber(id), tonumber(epoch)
	if (pBuilding == nil or index == nil) then
		return
	end
	if (epoch ~= readData(self:getStateKey("instanceEpoch"))
		or readData(self:getStateKey("assemblyStation" .. index)) ~= id) then
		deleteStringData(id .. ":mustafarAssemblyDisabled")
		return
	end
	writeData(self:getStateKey("assemblyDisabled" .. index), 1)
	local pStation = getSceneObject(id)
	if (pStation ~= nil) then
		TangibleObject(pStation):setPvpStatusBitmask(0)
	end
end

function MustafarWorkingDroidFactory:resetAssembly(pBuilding, clearMobiles)
	writeData(self:getStateKey("assemblyGeneration"), readData(self:getStateKey("assemblyGeneration")) + 1)
	writeData(self:getStateKey("assemblyEncounter"), readData(self:getStateKey("assemblyEncounter")) + 1)
	deleteData(self:getStateKey("assemblyStage"))
	deleteData(self:getStateKey("engineerEngaged"))
	deleteData(self:getStateKey("engineerCombat"))
	for index = 1, #self.assemblyStations do
		local pStation = getSceneObject(readData(self:getStateKey("assemblyStation" .. index)))
		if (pStation ~= nil) then
			TangibleObject(pStation):setPvpStatusBitmask(0)
			TangibleObject(pStation):setConditionDamage(0)
			if (clearMobiles) then
				self:createAssemblyStation(pBuilding, index)
			end
		end
	end
	if (clearMobiles) then
		for id in string.gmatch(readStringData(self:getStateKey("assemblyMobiles")), "%d+") do
			local pMobile = getSceneObject(tonumber(id))
			deleteStringData(id .. ":mustafarAssemblyType")
			deleteData(id .. ":mustafarRepairJob")
			deleteData(id .. ":mustafarRepairClaim")
			deleteData(id .. ":mustafarAssemblyBomb")
			deleteData(id .. ":mustafarAssemblyBombPvp")
			if (pMobile ~= nil) then
				SceneObject(pMobile):destroyObjectFromWorld()
			end
		end
		deleteStringData(self:getStateKey("assemblyMobiles"))
		deleteStringData(self:getStateKey("assemblyRepairDroids"))
	end
end

function MustafarWorkingDroidFactory:isAssemblyStationDisabled(pStation)
	local id = SceneObject(pStation):getObjectID()
	local disabled = readStringPairWithObjectLocks(pStation, nil, id .. ":mustafarAssemblyDisabled", "")
	return disabled == "1"
end

function MustafarWorkingDroidFactory:startAssemblyStage(pBuilding, stage)
	local generation = readData(self:getStateKey("assemblyGeneration")) + 1
	writeData(self:getStateKey("assemblyGeneration"), generation)
	writeData(self:getStateKey("assemblyStage"), stage + 1)
	for index = 1, #self.assemblyStations do
		local pStation = getSceneObject(readData(self:getStateKey("assemblyStation" .. index)))
		if (pStation == nil or readData(self:getStateKey("assemblyDisabled" .. index)) == 1
			or self:isAssemblyStationDisabled(pStation)) then
			pStation = self:createAssemblyStation(pBuilding, index)
		end
		if (pStation ~= nil) then
			TangibleObject(pStation):setPvpStatusBitmask(ATTACKABLE)
			createEvent(1, "MustafarWorkingDroidFactory", "spawnAssemblyWave", pBuilding, index .. "|" .. generation)
		end
	end
end

function MustafarWorkingDroidFactory:spawnAssemblyWave(pBuilding, args)
	local index, generation = string.match(args, "^(%d+)|(%d+)$")
	index, generation = tonumber(index), tonumber(generation)
	if (pBuilding == nil or index == nil or generation ~= readData(self:getStateKey("assemblyGeneration"))
		or readData(self:getStateKey("engineerEngaged")) ~= 1
		or readData(self:getStateKey("assemblyDisabled" .. index)) == 1) then
		return
	end
	local stationID = readData(self:getStateKey("assemblyStation" .. index))
	local pStation = getSceneObject(stationID)
	if (pStation == nil) then
		return
	end
	if (self:isAssemblyStationDisabled(pStation)) then
		return
	end
	local wave = self.assemblyWaves[readData(self:getStateKey("assemblyStage")) - 1]
	local station = self.assemblyStations[index]
	local pCell = BuildingObject(pBuilding):getNamedCell("mediumroom10")
	if (wave == nil or station == nil or pCell == nil) then
		printLuaError("MustafarWorkingDroidFactory: invalid assembly wave or exit cell")
		return
	end
	for _ = 1, wave[2] do
		local pos = station.exit
		local pMobile = spawnMobile(self.planet, wave[1], 0, pos[1], pos[2], pos[3], 0, SceneObject(pCell):getObjectID())
		if (pMobile == nil) then
			printLuaError("MustafarWorkingDroidFactory: failed to spawn assembly droid " .. wave[1])
		else
			local key = self:getStateKey("assemblyMobiles")
			writeStringData(key, readStringData(key) .. SceneObject(pMobile):getObjectID() .. ",")
			self:watch(pMobile, wave[1])
			if (wave[1] == "working_repair_droid") then
				CreatureObject(pMobile):setPvpStatusBitmask(0)
				local repairKey = self:getStateKey("assemblyRepairDroids")
				writeStringData(repairKey, readStringData(repairKey) .. SceneObject(pMobile):getObjectID() .. ",")
				createObserver(DESTINATIONREACHED, "MustafarWorkingDroidFactory", "onAssemblyRepairArrived", pMobile)
			elseif (wave[1] == "working_blastromech" or wave[1] == "working_assassin_droid") then
				writeStringData(SceneObject(pMobile):getObjectID() .. ":mustafarAssemblyType", wave[1])
			elseif (wave[1] == "working_detonation_droid") then
				local id = SceneObject(pMobile):getObjectID()
				writeData(id .. ":mustafarAssemblyBomb", 1)
				writeData(id .. ":mustafarAssemblyBombPvp", CreatureObject(pMobile):getPvpStatusBitmask())
				CreatureObject(pMobile):setPvpStatusBitmask(0)
				createObserver(DESTINATIONREACHED, "MustafarWorkingDroidFactory", "onAssemblyBombArrived", pMobile)
				createEvent(getRandomNumber(1, 23) * 1000, "MustafarWorkingDroidFactory", "startAssemblyBombPath",
					pBuilding, id .. "|" .. readData(self:getStateKey("instanceEpoch")))
			end
		end
	end
	if (wave[3]) then
		createEvent(36000, "MustafarWorkingDroidFactory", "spawnAssemblyWave", pBuilding, args)
	end
end

function MustafarWorkingDroidFactory:startAssemblyBombPath(pBuilding, args)
	local id, epoch = string.match(args, "^(%d+)|(%d+)$")
	id, epoch = tonumber(id), tonumber(epoch)
	if (pBuilding == nil or id == nil or epoch ~= readData(self:getStateKey("instanceEpoch"))
		or readData(id .. ":mustafarAssemblyBomb") ~= 1) then
		return
	end
	local pBomb = getSceneObject(id)
	local pCell = BuildingObject(pBuilding):getNamedCell("mediumroom10")
	if (pBomb == nil or CreatureObject(pBomb):isDead() or pCell == nil) then
		return
	end
	local point = self.assemblyPatrolPoints[getRandomNumber(1, #self.assemblyPatrolPoints)]
	writeData(id .. ":mustafarAssemblyBomb", 2)
	AiAgent(pBomb):setNextPosition(point[1], point[2], point[3], SceneObject(pCell):getObjectID())
end

function MustafarWorkingDroidFactory:onAssemblyBombArrived(pBomb)
	if (pBomb == nil) then
		return 1
	end
	local id = SceneObject(pBomb):getObjectID()
	local pBuilding = getSceneObject(self.buildingId)
	if (pBuilding ~= nil and readData(id .. ":mustafarAssemblyBomb") == 2) then
		createEvent(1, "MustafarWorkingDroidFactory", "beginAssemblyBomb", pBuilding,
			id .. "|" .. readData(self:getStateKey("instanceEpoch")))
		return 1
	end
	return 0
end

function MustafarWorkingDroidFactory:beginAssemblyBomb(pBuilding, args)
	local id, epoch = string.match(args, "^(%d+)|(%d+)$")
	id, epoch = tonumber(id), tonumber(epoch)
	if (pBuilding == nil or id == nil or epoch ~= readData(self:getStateKey("instanceEpoch"))
		or readData(id .. ":mustafarAssemblyBomb") ~= 2) then
		return
	end
	local pBomb = getSceneObject(id)
	if (pBomb == nil or CreatureObject(pBomb):isDead()) then
		return
	end
	CreatureObject(pBomb):setPvpStatusBitmask(readData(id .. ":mustafarAssemblyBombPvp"))
	local targets = {}
	for _, pPlayer in ipairs(SceneObject(pBomb):getPlayersInRange(192) or {}) do
		local pRoot = SceneObject(pPlayer):getRootParent()
		if (pRoot ~= nil and SceneObject(pRoot):getObjectID() == self.buildingId
			and not CreatureObject(pPlayer):isDead()) then
			targets[#targets + 1] = pPlayer
		end
	end
	if (#targets == 0) then
		createEvent(3000, "MustafarWorkingDroidFactory", "beginAssemblyBomb", pBuilding, args)
		return
	end
	AiAgent(pBomb):setFollowObject(targets[getRandomNumber(1, #targets)])
	AiAgent(pBomb):setMovementState(AI_FOLLOWING)
	writeData(id .. ":mustafarAssemblyBomb", 3)
	self:countdownAssemblyBomb(pBuilding, id .. "|" .. epoch .. "|3")
end

function MustafarWorkingDroidFactory:countdownAssemblyBomb(pBuilding, args)
	local id, epoch, count = string.match(args, "^(%d+)|(%d+)|(%d+)$")
	id, epoch, count = tonumber(id), tonumber(epoch), tonumber(count)
	if (pBuilding == nil or id == nil or epoch ~= readData(self:getStateKey("instanceEpoch"))
		or readData(id .. ":mustafarAssemblyBomb") ~= 3) then
		return
	end
	local pBomb = getSceneObject(id)
	if (pBomb == nil) then
		deleteData(id .. ":mustafarAssemblyBomb")
		return
	elseif (CreatureObject(pBomb):isDead()) then
		SceneObject(pBomb):showFlyText("pet/droid_modules", "detonation_disabled", 255, 65, 65)
		deleteData(id .. ":mustafarAssemblyBomb")
		createEvent(5000, "MustafarWorkingDroidFactory", "removeAssemblyBomb", pBuilding, id .. "|" .. epoch)
		return
	end
	if (count > 0) then
		SceneObject(pBomb):showFlyText("pet/droid_modules", "countdown_" .. count, 255, 65, 65)
		createEvent(2500, "MustafarWorkingDroidFactory", "countdownAssemblyBomb", pBuilding,
			id .. "|" .. epoch .. "|" .. (count - 1))
		return
	end
	for _, pPlayer in ipairs(SceneObject(pBomb):getPlayersInRange(7) or {}) do
		local pRoot = SceneObject(pPlayer):getRootParent()
		if (pRoot ~= nil and SceneObject(pRoot):getObjectID() == self.buildingId
			and not CreatureObject(pPlayer):isDead()) then
			CreatureObject(pPlayer):inflictDamage(pBomb, 0, math.floor(CreatureObject(pPlayer):getMaxHAM(0) * self.bombDamage), 1)
		end
	end
	-- A ground effect: one attached to the bomb would vanish with it, as the bomb is destroyed below.
	local x, z, y = SceneObject(pBomb):getPositionX(), SceneObject(pBomb):getPositionZ(), SceneObject(pBomb):getPositionY()
	playClientEffectLoc(pBomb, "clienteffect/combat_grenade_fragmentation.cef", self.planet, x, z, y, SceneObject(pBomb):getParentID())
	deleteData(id .. ":mustafarAssemblyBomb")
	SceneObject(pBomb):destroyObjectFromWorld()
end

function MustafarWorkingDroidFactory:removeAssemblyBomb(pBuilding, args)
	local id, epoch = string.match(args, "^(%d+)|(%d+)$")
	id, epoch = tonumber(id), tonumber(epoch)
	if (pBuilding ~= nil and id ~= nil and epoch == readData(self:getStateKey("instanceEpoch"))) then
		local pBomb = getSceneObject(id)
		if (pBomb ~= nil and CreatureObject(pBomb):isDead()) then
			SceneObject(pBomb):destroyObjectFromWorld()
		end
	end
end

function MustafarWorkingDroidFactory:assignAssemblyRepairs(pBuilding)
	local epoch = readData(self:getStateKey("assemblyEncounter"))
	for repairId in string.gmatch(readStringData(self:getStateKey("assemblyRepairDroids")), "%d+") do
		local pRepair = getSceneObject(tonumber(repairId))
		if (pRepair ~= nil and not CreatureObject(pRepair):isDead() and readData(repairId .. ":mustafarRepairJob") == 0) then
			for corpseId in string.gmatch(readStringData(self:getStateKey("assemblyMobiles")), "%d+") do
				local pCorpse = getSceneObject(tonumber(corpseId))
				if (pCorpse ~= nil and CreatureObject(pCorpse):isDead()
					and readStringData(corpseId .. ":mustafarAssemblyType") ~= ""
					and readData(corpseId .. ":mustafarRepairClaim") == 0) then
					writeData(repairId .. ":mustafarRepairJob", tonumber(corpseId))
					writeData(corpseId .. ":mustafarRepairClaim", tonumber(repairId))
					AiAgent(pRepair):setNextPosition(SceneObject(pCorpse):getPositionX(), SceneObject(pCorpse):getPositionZ(),
						SceneObject(pCorpse):getPositionY(), SceneObject(pCorpse):getParentID())
					createEvent(30000, "MustafarWorkingDroidFactory", "releaseAssemblyRepair",
						pBuilding, repairId .. "|" .. corpseId .. "|" .. epoch)
					break
				end
			end
		end
	end
end

function MustafarWorkingDroidFactory:onAssemblyRepairArrived(pRepair)
	if (pRepair == nil) then
		return 1
	end
	local id = SceneObject(pRepair):getObjectID()
	local corpse = readData(id .. ":mustafarRepairJob")
	local pBuilding = getSceneObject(self.buildingId)
	if (corpse ~= 0 and pBuilding ~= nil) then
		createEvent(1000, "MustafarWorkingDroidFactory", "reviveAssemblyDroid", pBuilding,
			id .. "|" .. corpse .. "|" .. readData(self:getStateKey("assemblyEncounter")))
	end
	return 0
end

function MustafarWorkingDroidFactory:releaseAssemblyRepair(pBuilding, args)
	local repairId, corpseId, epoch = string.match(args, "^(%d+)|(%d+)|(%d+)$")
	repairId, corpseId, epoch = tonumber(repairId), tonumber(corpseId), tonumber(epoch)
	if (pBuilding == nil or repairId == nil or epoch ~= readData(self:getStateKey("assemblyEncounter"))) then
		return
	end
	if (readData(repairId .. ":mustafarRepairJob") == corpseId) then
		deleteData(repairId .. ":mustafarRepairJob")
	end
	if (readData(corpseId .. ":mustafarRepairClaim") == repairId) then
		deleteData(corpseId .. ":mustafarRepairClaim")
	end
end

function MustafarWorkingDroidFactory:reviveAssemblyDroid(pBuilding, args)
	local repairId, corpseId, epoch = string.match(args, "^(%d+)|(%d+)|(%d+)$")
	repairId, corpseId, epoch = tonumber(repairId), tonumber(corpseId), tonumber(epoch)
	if (pBuilding == nil or repairId == nil or epoch ~= readData(self:getStateKey("assemblyEncounter"))
		or readData(self:getStateKey("engineerEngaged")) ~= 1
		or readData(repairId .. ":mustafarRepairJob") ~= corpseId
		or readData(corpseId .. ":mustafarRepairClaim") ~= repairId) then
		return
	end
	local pRepair, pCorpse = getSceneObject(repairId), getSceneObject(corpseId)
	if (pRepair == nil or pCorpse == nil or CreatureObject(pRepair):isDead() or not CreatureObject(pCorpse):isDead()) then
		self:releaseAssemblyRepair(pBuilding, args)
		return
	end
	-- SceneObject() returns one shared wrapper: read the repair droid's values before wrapping the corpse, or the
	-- distance is always 0 and the corpse revives from anywhere (found 2026-12-06 in the Uplink cave).
	local repairX, repairY, repairParent = SceneObject(pRepair):getPositionX(), SceneObject(pRepair):getPositionY(), SceneObject(pRepair):getParentID()
	local corpse = SceneObject(pCorpse)
	local dx, dy = repairX - corpse:getPositionX(), repairY - corpse:getPositionY()
	if (repairParent ~= corpse:getParentID() or dx * dx + dy * dy > 4) then
		return
	end
	local name = readStringData(corpseId .. ":mustafarAssemblyType")
	if (name == "") then
		self:releaseAssemblyRepair(pBuilding, args)
		return
	end
	local pRevived = spawnMobile(self.planet, name, 0, corpse:getPositionX(), corpse:getPositionZ(),
		corpse:getPositionY(), 0, corpse:getParentID())
	if (pRevived == nil) then
		printLuaError("MustafarWorkingDroidFactory: failed to revive assembly droid " .. name)
		self:releaseAssemblyRepair(pBuilding, args)
		return
	end
	local key = self:getStateKey("assemblyMobiles")
	writeStringData(key, readStringData(key) .. SceneObject(pRevived):getObjectID() .. ",")
	self:watch(pRevived, name)
	deleteStringData(corpseId .. ":mustafarAssemblyType")
	self:releaseAssemblyRepair(pBuilding, args)
	corpse:destroyObjectFromWorld()
end

function MustafarWorkingDroidFactory:watchEngineer(pBuilding, args)
	local slot, id = string.match(args, "^([%w_]+:%d+)|(%d+)$")
	id = tonumber(id)
	if (pBuilding == nil or slot == nil or readData("mustafarInterior:" .. slot) ~= id) then
		return
	end
	local pMobile = getSceneObject(id)
	if (pMobile == nil or CreatureObject(pMobile):isDead()) then
		return
	end
	local engaged = readData(self:getStateKey("engineerEngaged")) == 1
	local inCombat = CreatureObject(pMobile):isInCombat()
	if (not engaged) then
		local players = SceneObject(pMobile):getPlayersInRange(25) or {}
		if (#players > 0 or inCombat) then
			writeData(self:getStateKey("engineerEngaged"), 1)
			CreatureObject(pMobile):setPvpStatusBitmask(readData(id .. ":mustafarEngineerPvp"))
			self:startAssemblyStage(pBuilding, 0)
			engaged = true
		end
	end
	if (engaged and inCombat) then
		writeData(self:getStateKey("engineerCombat"), 1)
		self:assignAssemblyRepairs(pBuilding)
		local maximum = CreatureObject(pMobile):getMaxHAM(0)
		if (maximum > 0) then
			local ratio = CreatureObject(pMobile):getHAM(0) / maximum
			local stage = ratio <= 0.15 and 6 or ratio <= 0.30 and 5 or ratio <= 0.45 and 4
				or ratio <= 0.60 and 3 or ratio <= 0.75 and 2 or ratio <= 0.90 and 1 or 0
			if (stage + 1 > readData(self:getStateKey("assemblyStage"))) then
				self:startAssemblyStage(pBuilding, stage)
			end
		end
	elseif (engaged and readData(self:getStateKey("engineerCombat")) == 1) then
		self:resetAssembly(pBuilding, true)
		CreatureObject(pMobile):setPvpStatusBitmask(0)
		AiAgent(pMobile):healPrimaryHAMIfOutOfCombat()
	end
	createEvent(1000, "MustafarWorkingDroidFactory", "watchEngineer", pBuilding, args)
end

function MustafarWorkingDroidFactory:getDevistator()
	for index, spawn in ipairs(MustafarInteriorSpawnData.working_droid_factory.spawns) do
		if (spawn[1] == "working_devistator") then
			return getSceneObject(readData("mustafarInterior:working_droid_factory:" .. index))
		end
	end
	return nil
end

function MustafarWorkingDroidFactory:refreshDevistatorCombat(pMobile)
	local combatKey = self:getStateKey("devistatorCombat")
	local current = CreatureObject(pMobile):isInCombat() and 1 or 0

	if (readData(combatKey) ~= current) then
		writeData(combatKey, current)
		writeData(self:getStateKey("devistatorEpoch"), readData(self:getStateKey("devistatorEpoch")) + 1)

		if (current == 1) then
			writeData(self:getStateKey("devistatorHandledStart"), readData(self:getStateKey("devistatorStartSequence")))
		else
			deleteData(self:getStateKey("repairDisabled"))
			AiAgent(pMobile):setScriptDamageImmune(readData(self:getStateKey("devistatorDevicesReady")) == 1)
			AiAgent(pMobile):healPrimaryHAMIfOutOfCombat()
		end
	end
end

function MustafarWorkingDroidFactory:onDevistatorCombatStart(pMobile, pArg)
	-- AiAgent sends a second STARTCOMBAT notification with itself as the argument.
	if (pMobile == nil or pArg ~= nil) then
		return 0
	end
	local id = SceneObject(pMobile):getObjectID()
	local slot = readStringData(id .. ":mustafarInteriorSlot")
	local pBuilding = getSceneObject(self.buildingId)
	if (slot == "" or readData("mustafarInterior:" .. slot) ~= id or pBuilding == nil) then
		return 0
	end
	local sequence = readData(self:getStateKey("devistatorStartSequence")) + 1
	writeData(self:getStateKey("devistatorStartSequence"), sequence)
	createEvent(1, "MustafarWorkingDroidFactory", "handleDevistatorCombatStart", pBuilding,
		slot .. "|" .. id .. "|" .. readData(self:getStateKey("instanceEpoch")) .. "|" .. sequence)
	return 0
end

function MustafarWorkingDroidFactory:handleDevistatorCombatStart(pBuilding, args)
	if (pBuilding == nil) then
		return
	end
	local slot, id, epoch, sequence = string.match(args, "^([%w_]+:%d+)|(%d+)|(%d+)|(%d+)$")
	id, epoch, sequence = tonumber(id), tonumber(epoch), tonumber(sequence)
	if (slot == nil or epoch ~= readData(self:getStateKey("instanceEpoch")) or readData("mustafarInterior:" .. slot) ~= id
		or sequence <= readData(self:getStateKey("devistatorHandledStart"))) then
		return
	end
	local pMobile = getSceneObject(id)
	if (pMobile == nil or CreatureObject(pMobile):isDead()) then
		return
	end
	if (readData(self:getStateKey("devistatorCombat")) == 1) then
		deleteData(self:getStateKey("repairDisabled"))
		writeData(self:getStateKey("devistatorEpoch"), readData(self:getStateKey("devistatorEpoch")) + 1)
		AiAgent(pMobile):setScriptDamageImmune(readData(self:getStateKey("devistatorDevicesReady")) == 1)
	end
	writeData(self:getStateKey("devistatorHandledStart"), sequence)
	self:refreshDevistatorCombat(pMobile)
end

function MustafarWorkingDroidFactory:watchDevistator(pBuilding, args)
	if (pBuilding == nil) then
		return
	end
	local slot, id = string.match(args, "^([%w_]+:%d+)|(%d+)$")
	if (slot == nil or readData("mustafarInterior:" .. slot) ~= tonumber(id)) then
		return
	end
	local pMobile = getSceneObject(readData("mustafarInterior:" .. slot))
	if (pMobile == nil or CreatureObject(pMobile):isDead()) then
		return
	end

	if (readData(self:getStateKey("devistatorDevicesReady")) == 1
		and (getSceneObject(readData(self:getStateKey("inhibitor"))) == nil
			or getSceneObject(readData(self:getStateKey("repair"))) == nil)) then
		printLuaError("MustafarWorkingDroidFactory: Devistator device missing; disabling repair protection")
		deleteData(self:getStateKey("devistatorDevicesReady"))
		deleteData(self:getStateKey("repairDisabled"))
		writeData(self:getStateKey("devistatorEpoch"), readData(self:getStateKey("devistatorEpoch")) + 1)
		AiAgent(pMobile):setScriptDamageImmune(false)
	end

	self:refreshDevistatorCombat(pMobile)
	createEvent(1000, "MustafarWorkingDroidFactory", "watchDevistator", pBuilding, args)
end

function MustafarWorkingDroidFactory:restoreRepair(pBuilding, epoch)
	if (pBuilding == nil or tonumber(epoch) ~= readData(self:getStateKey("devistatorEpoch"))
		or readData(self:getStateKey("repairDisabled")) ~= 1
		or readData(self:getStateKey("devistatorDevicesReady")) ~= 1
		or getSceneObject(readData(self:getStateKey("repair"))) == nil
		or getSceneObject(readData(self:getStateKey("inhibitor"))) == nil) then
		return
	end

	local pMobile = self:getDevistator()

	if (pMobile == nil or CreatureObject(pMobile):isDead()) then
		return
	end

	deleteData(self:getStateKey("repairDisabled"))
	writeData(self:getStateKey("devistatorEpoch"), readData(self:getStateKey("devistatorEpoch")) + 1)
	AiAgent(pMobile):setScriptDamageImmune(true)
	local pRepair = getSceneObject(readData(self:getStateKey("repair")))
	if (pRepair ~= nil) then
		SceneObject(pRepair):playEffect("clienteffect/amb_biogenics_reactor_bootup.cef", "")
	end
	self:broadcast(pBuilding, "@mustafar/working_droid_factory:rru_recharge")
end

function MustafarWorkingDroidFactory:setRoomLocked(pBuilding, roomName, locked)
	if (pBuilding == nil or not SceneObject(pBuilding):isBuildingObject()) then
		printLuaError("MustafarWorkingDroidFactory: missing Working Droid Factory building")
		return false
	end

	local pCell = BuildingObject(pBuilding):getNamedCell(roomName)

	if (pCell == nil) then
		printLuaError("MustafarWorkingDroidFactory: missing cell " .. roomName)
		return false
	end

	local cell = SceneObject(pCell)
	local cellID = cell:getObjectID()

	cell:setContainerInheritPermissionsFromParent(false)

	if (locked) then
		cell:setContainerDefaultDenyPermission(WALKIN)
		cell:clearContainerDefaultAllowPermission(WALKIN)
	else
		cell:clearContainerDefaultDenyPermission(WALKIN)
		cell:setContainerDefaultAllowPermission(WALKIN)
	end

	BuildingObject(pBuilding):broadcastSpecificCellPermissions(cellID)

	return true
end

function MustafarWorkingDroidFactory:getStateKey(name)
	return "mustafarWorkingDroidFactory:" .. self.buildingId .. ":" .. name
end

function MustafarWorkingDroidFactory:broadcast(pBuilding, message)
	for i = 1, BuildingObject(pBuilding):getTotalCellNumber(), 1 do
		local pCell = BuildingObject(pBuilding):getCell(i)

		if (pCell ~= nil) then
			local cellID = SceneObject(pCell):getObjectID()

			for _, id in ipairs(SceneObject(pCell):getContainerObjectIds()) do
				local pObject = getSceneObject(id)

				if (pObject ~= nil and SceneObject(pObject):isPlayerCreature()
					and SceneObject(pObject):getParentID() == cellID) then
					CreatureObject(pObject):sendSystemMessage(message)
				end
			end
		end
	end
end

function MustafarWorkingDroidFactory:queueBossKilled(pMobile, slot, mobileName)
	local pBuilding = getSceneObject(self.buildingId)
	if (pBuilding == nil) then
		printLuaError("MustafarWorkingDroidFactory: missing building while recording boss death")
		return
	end
	createEvent(1, "MustafarWorkingDroidFactory", "onBossKilled", pBuilding,
		mobileName .. "|" .. slot .. "|" .. SceneObject(pMobile):getObjectID() .. "|" .. readData(self:getStateKey("instanceEpoch")))
end

function MustafarWorkingDroidFactory:onBossKilled(pBuilding, args)
	if (pBuilding == nil) then
		return
	end
	local mobileName, slot, id, epoch = string.match(args, "^([%w_]+)|([%w_]+:%d+)|(%d+)|(%d+)$")
	id, epoch = tonumber(id), tonumber(epoch)
	if (slot == nil or epoch ~= readData(self:getStateKey("instanceEpoch")) or readData("mustafarInterior:" .. slot) ~= id) then
		return
	end
	local roomName = nil
	local message = nil

	if (mobileName == "working_master_droid_engineer") then
		self:resetAssembly(pBuilding, false)
		deleteStringData(id .. ":mustafarInteriorSlot")
		deleteData(id .. ":mustafarEngineerPvp")
		deleteData("mustafarInterior:" .. slot)
		writeData(self:getStateKey("engineerPhase"), 1)
		local pEngineer = getSceneObject(id)
		if (pEngineer ~= nil) then
			local engineer = SceneObject(pEngineer)
			writeStringData(self:getStateKey("engineerDeathPosition"),
				engineer:getPositionX() .. "|" .. engineer:getPositionZ() .. "|" .. engineer:getPositionY() .. "|" .. engineer:getParentID())
		else
			printLuaError("MustafarWorkingDroidFactory: missing engineer during fixer transition")
		end
		createEvent(3000, "MustafarWorkingDroidFactory", "startEngineerTransform", pBuilding, tostring(epoch))
		createEvent(33000, "MustafarWorkingDroidFactory", "spawnEngineerFixer", pBuilding, tostring(epoch))
		return
	elseif (mobileName == "working_super_repair_droid") then
		writeData(self:getStateKey("engineerPhase"), 2)
		roomName = "hall13"
		message = "@mustafar/working_droid_factory:mde_defeated"
	elseif (mobileName == "working_devistator") then
		roomName = "hall7"
		message = "@mustafar/working_droid_factory:devistator_defeated"
	elseif (mobileName == "working_doom_bringer") then
		local targetID = readData(self:getStateKey("doomTarget"))
		local pTarget = getSceneObject(targetID)
		if (targetID ~= 0 and pTarget == nil) then
			printLuaError("MustafarWorkingDroidFactory: Doom Bringer target disappeared; failing encounter")
			self:doomTargetDestroyed(pBuilding, targetID .. "|" .. epoch)
			return
		end
		local disabled = readStringPairWithObjectLocks(pTarget, nil,
			self:getStateKey("doomTargetDisabled"), self:getStateKey("doomTargetDisabled"))
		if (disabled == targetID .. "|" .. epoch and targetID ~= 0) then
			self:doomTargetDestroyed(pBuilding, disabled)
			return
		end
		writeData(self:getStateKey("doomPhase"), 3)
		deleteData(self:getStateKey("doomTarget"))
		deleteStringData(self:getStateKey("doomTargetDisabled"))
		if (pTarget ~= nil) then
			SceneObject(pTarget):destroyObjectFromWorld()
		end
		for _, pHand in ipairs(self:getDoomMobiles("working_hand_of_doom")) do
			self:setDoomHand(pHand, false, false, nil)
		end
		roomName = "centralroom28"
		message = "@mustafar/working_droid_factory:doom_defeated"
		MustafarInstances:awardBadgeToPlayersInside(pBuilding, MustafarInstances.badges.victory_odf)
	end

	if (roomName ~= nil) then
		deleteStringData(id .. ":mustafarInteriorSlot")
		deleteData(id .. ":mustafarInteriorPatrolIndex")
		deleteData("mustafarInterior:" .. slot)
		writeData(self:getStateKey(mobileName .. ":defeated"), 1)

		if (self:setRoomLocked(pBuilding, roomName, false)) then
			self:broadcast(pBuilding, message)
		end
	end
end

function MustafarWorkingDroidFactory:startEngineerTransform(pBuilding, epoch)
	if (pBuilding == nil or tonumber(epoch) ~= readData(self:getStateKey("instanceEpoch"))
		or readData(self:getStateKey("engineerPhase")) ~= 1) then
		return
	end
	local x, z, y, cell = string.match(readStringData(self:getStateKey("engineerDeathPosition")), "^([^|]+)|([^|]+)|([^|]+)|(%d+)$")
	x, z, y, cell = tonumber(x), tonumber(z), tonumber(y), tonumber(cell)
	if (cell == nil or x == nil or z == nil or y == nil) then
		return
	end
	local offsets = { { -1, -1 }, { 1, 1 }, { -1, 1 }, { 1, -1 } }
	local index = 0
	for repairId in string.gmatch(readStringData(self:getStateKey("assemblyRepairDroids")), "%d+") do
		local pRepair = getSceneObject(tonumber(repairId))
		index = index + 1
		if (pRepair ~= nil and offsets[index] ~= nil) then
			AiAgent(pRepair):setNextPosition(x + offsets[index][1], z, y + offsets[index][2], cell)
		end
	end
	createEvent(13000, "MustafarWorkingDroidFactory", "animateEngineerTransform", pBuilding, epoch .. "|0")
end

function MustafarWorkingDroidFactory:animateEngineerTransform(pBuilding, args)
	local epoch, stage = string.match(args, "^(%d+)|(%d+)$")
	epoch, stage = tonumber(epoch), tonumber(stage)
	if (pBuilding == nil or epoch == nil or epoch ~= readData(self:getStateKey("instanceEpoch"))
		or readData(self:getStateKey("engineerPhase")) ~= 1 or stage > 5) then
		return
	end
	local animations = {
		[0] = { "search", false, false, "nervous" },
		[1] = { false, "nervous", "wave2", false },
		[2] = { false, false, "conversation_1", false },
		[3] = { "yes", "yes", "conversation_1", "yes" },
		[4] = { "celebrate", "celebrate", "bow", "celebrate" },
	}
	local index = 0
	for repairId in string.gmatch(readStringData(self:getStateKey("assemblyRepairDroids")), "%d+") do
		index = index + 1
		local pRepair = getSceneObject(tonumber(repairId))
		if (pRepair ~= nil and index <= 4) then
			if (stage < 5 and animations[stage][index]) then
				CreatureObject(pRepair):doAnimation(animations[stage][index])
			elseif (stage == 5) then
				local x, z, y, cell = string.match(readStringData(self:getStateKey("engineerDeathPosition")),
					"^([^|]+)|([^|]+)|([^|]+)|(%d+)$")
				x, z, y, cell = tonumber(x), tonumber(z), tonumber(y), tonumber(cell)
				if (x ~= nil and z ~= nil and y ~= nil and cell ~= nil) then
					AiAgent(pRepair):setNextPosition(x, z, y, cell)
				end
				SceneObject(pRepair):playEffect("clienteffect/mus_relay_create.cef", "")
			end
		end
	end
	if (stage < 5) then
		createEvent(3000, "MustafarWorkingDroidFactory", "animateEngineerTransform", pBuilding, epoch .. "|" .. (stage + 1))
	end
end

function MustafarWorkingDroidFactory:spawnEngineerFixer(pBuilding, epoch)
	if (pBuilding == nil or tonumber(epoch) ~= readData(self:getStateKey("instanceEpoch"))
		or readData(self:getStateKey("engineerPhase")) ~= 1) then
		return
	end

	for index, spawn in ipairs(MustafarInteriorSpawnData.working_droid_factory.spawns) do
		if (spawn[1] == "working_super_repair_droid") then
			if (MustafarInteriorSpawns:spawnSlot(nil, "working_droid_factory:" .. index) == nil) then
				createEvent(10000, "MustafarWorkingDroidFactory", "spawnEngineerFixer", pBuilding, epoch)
			else
				for id in string.gmatch(readStringData(self:getStateKey("assemblyRepairDroids")), "%d+") do
					local pRepair = getSceneObject(tonumber(id))
					if (pRepair ~= nil) then
						SceneObject(pRepair):destroyObjectFromWorld()
					end
				end
				deleteStringData(self:getStateKey("assemblyRepairDroids"))
			end
			return
		end
	end
	printLuaError("MustafarWorkingDroidFactory: missing super repair droid spawn")
end

function MustafarWorkingDroidFactory:onTwinKilled(pMobile, slot, mobileName)
	local mobileID = SceneObject(pMobile):getObjectID()
	local twinName = mobileName == "working_hk_58_aurek" and "aurek"
		or mobileName == "working_hk_58_besh" and "besh"

	if (not twinName or readData("mustafarInterior:" .. slot) ~= mobileID) then
		return 1
	end

	local pBuilding = getSceneObject(self.buildingId)
	if (pBuilding == nil) then
		printLuaError("MustafarWorkingDroidFactory: missing building while recording twin death")
		return 1
	end

	writeStringData(self:getStateKey("observed:" .. twinName),
		slot .. "|" .. mobileID .. "|" .. getTimestampMilli() .. "|" .. readData(self:getStateKey("instanceEpoch")))
	createEvent(1, "MustafarWorkingDroidFactory", "reconcileTwins", pBuilding, "")
	return 1
end

function MustafarWorkingDroidFactory:reconcileTwins(pBuilding)
	if (pBuilding == nil or readData(self:getStateKey("twinsDefeated")) == 1) then
		return
	end

	local mobiles = {}
	for index, spawn in ipairs(MustafarInteriorSpawnData.working_droid_factory.spawns) do
		if (spawn[1] == "working_hk_58_aurek" or spawn[1] == "working_hk_58_besh") then
			local name = spawn[1] == "working_hk_58_aurek" and "aurek" or "besh"
			mobiles[name] = getSceneObject(readData("mustafarInterior:working_droid_factory:" .. index))
		end
	end
	local aurek, besh, snapshotTime = readStringPairWithObjectLocks(mobiles.aurek, mobiles.besh,
		self:getStateKey("observed:aurek"), self:getStateKey("observed:besh"))
	local observations = { aurek = aurek, besh = besh }
	local deaths = {}
	for _, name in ipairs({ "aurek", "besh" }) do
		local slot, id, time, epoch = string.match(observations[name], "^([%w_]+:%d+)|(%d+)|(%d+)|(%d+)$")
		id, time, epoch = tonumber(id), tonumber(time), tonumber(epoch)
		if (slot ~= nil and epoch == readData(self:getStateKey("instanceEpoch"))
			and readData("mustafarInterior:" .. slot) == id) then
			deaths[#deaths + 1] = { name = name, slot = slot, id = id, time = time }
		end
	end

	if (#deaths == 0) then
		return
	end

	table.sort(deaths, function(a, b) return a.time < b.time end)
	local first = deaths[1]
	local deadline = first.time + self.twinRespawnDelay * 1000
	local function clearDeath(death)
		deleteStringData(self:getStateKey("observed:" .. death.name))
		deleteStringData(death.id .. ":mustafarInteriorSlot")
		deleteData(death.id .. ":mustafarInteriorPatrolIndex")
		deleteData("mustafarInterior:" .. death.slot)
	end

	if (#deaths == 2 and deaths[2].time < deadline) then
		clearDeath(first)
		clearDeath(deaths[2])
		writeData(self:getStateKey("twinsDefeated"), 1)
		self:broadcast(pBuilding, "@mustafar/working_droid_factory:twin_defeated")
	elseif (snapshotTime >= deadline) then
		clearDeath(first)
		if (MustafarInteriorSpawns:spawnSlot(nil, first.slot) ~= nil) then
			self:broadcast(pBuilding, "@mustafar/working_droid_factory:twin_respawn")
		end
		self:reconcileTwins(pBuilding)
	else
		createEvent(math.max(1, deadline - getTimestampMilli()), "MustafarWorkingDroidFactory", "reconcileTwins", pBuilding, "")
	end
end

function MustafarWorkingDroidFactory:resetInstance(pBuilding, restoreBosses)
	self:resetAssembly(pBuilding, true)
	self:resetDoom()
	local pHK = getSceneObject(readData(self:getStateKey("hkObject")))
	if (pHK ~= nil) then
		SceneObject(pHK):destroyObjectFromWorld()
	end
	deleteData(self:getStateKey("hkObject"))
	for _, roomName in ipairs(self.gatedRooms) do
		self:setRoomLocked(pBuilding, roomName, true)
	end

	for key, terminal in pairs(self.terminals) do
		local available = getSceneObject(readData(self:getStateKey(key))) ~= nil

		if (not available) then
			printLuaError("MustafarWorkingDroidFactory: missing " .. key .. "; leaving " .. terminal.room .. " unlocked")
		end

		self:setRoomLocked(pBuilding, terminal.room, available)
	end

	for _, key in ipairs({ "twinsDefeated", "guardianUnlocked", "mainHallUnlocked",
		"working_devistator:defeated", "working_doom_bringer:defeated", "working_super_repair_droid:defeated",
		"repairDisabled", "devistatorCombat", "engineerPhase", "hkSpawned", "hkDetonated" }) do
		deleteData(self:getStateKey(key))
	end
	writeData(self:getStateKey("devistatorEpoch"), readData(self:getStateKey("devistatorEpoch")) + 1)
	writeData(self:getStateKey("instanceEpoch"), readData(self:getStateKey("instanceEpoch")) + 1)
	deleteStringData(self:getStateKey("engineerDeathPosition"))
	deleteStringData(self:getStateKey("observed:aurek"))
	deleteStringData(self:getStateKey("observed:besh"))
	if (restoreBosses) then
		for index, spawn in ipairs(MustafarInteriorSpawnData.working_droid_factory.spawns) do
			if (spawn[1] == "working_hk_58_aurek" or spawn[1] == "working_hk_58_besh"
				or spawn[1] == "working_devistator" or spawn[1] == "working_doom_bringer"
				or spawn[1] == "working_master_droid_engineer" or spawn[1] == "working_hand_of_doom") then
				local slot = "working_droid_factory:" .. index

				local pBoss = MustafarInteriorSpawns:spawnSlot(nil, slot)
				if (spawn[1] == "working_master_droid_engineer" and pBoss ~= nil) then
					CreatureObject(pBoss):setPvpStatusBitmask(0)
					AiAgent(pBoss):healPrimaryHAMIfOutOfCombat()
				end
			elseif (spawn[1] == "working_super_repair_droid") then
				local slot = "working_droid_factory:" .. index
				local id = readData("mustafarInterior:" .. slot)
				local pFixer = getSceneObject(id)
				deleteStringData(id .. ":mustafarInteriorSlot")
				deleteData("mustafarInterior:" .. slot)
				if (pFixer ~= nil) then
					SceneObject(pFixer):destroyObjectFromWorld()
				end
			end
		end

		createEvent(1000, "MustafarWorkingDroidFactory", "healDoomAfterReset", pBuilding,
			readData(self:getStateKey("instanceEpoch")) .. "|30")
	end

	local pDevistator = self:getDevistator()
	if (pDevistator ~= nil and not CreatureObject(pDevistator):isDead()) then
		AiAgent(pDevistator):setScriptDamageImmune(readData(self:getStateKey("devistatorDevicesReady")) == 1)
	end
end

MustafarMainHallTerminalMenuComponent = {}

function MustafarMainHallTerminalMenuComponent:fillObjectMenuResponse(pTerminal, pMenuResponse, pPlayer)
	local message = "@mustafar/decrepit_droid_factory:decrepit_open_main_hall"

	if (readData(MustafarWorkingDroidFactory:getStateKey("mainHallUnlocked")) == 1) then
		message = "@mustafar/decrepit_droid_factory:decrepit_not_locked"
	end

	LuaObjectMenuResponse(pMenuResponse):addRadialMenuItem(20, 3, message)
end

function MustafarMainHallTerminalMenuComponent:handleObjectMenuSelect(pTerminal, pPlayer, selectedID)
	if (pTerminal == nil or pPlayer == nil or selectedID ~= 20
		or SceneObject(pPlayer):getParentID() ~= SceneObject(pTerminal):getParentID()
		or not CreatureObject(pPlayer):isInRangeWithObject(pTerminal, 4)) then
		return
	end

	local factory = MustafarWorkingDroidFactory

	if (SceneObject(pTerminal):getObjectID() ~= readData(factory:getStateKey("mainHallTerminal"))) then
		return
	end

	if (readData(factory:getStateKey("mainHallUnlocked")) == 1) then
		CreatureObject(pPlayer):sendSystemMessage("@mustafar/decrepit_droid_factory:decrepit_not_locked")
	else
		local pBuilding = getSceneObject(factory.buildingId)

		if (factory:setRoomLocked(pBuilding, "mainroom27", false)) then
			writeData(factory:getStateKey("mainHallUnlocked"), 1)
			factory:broadcast(pBuilding, "@mustafar/decrepit_droid_factory:access_granted")
		end
	end
end

MustafarInstances.resetHandlers["working_droid_factory"] = function(instanceScreenplay, pBuilding)
	MustafarWorkingDroidFactory:resetInstance(pBuilding, true)
end

MustafarGuardianTerminalMenuComponent = {}

function MustafarGuardianTerminalMenuComponent:fillObjectMenuResponse(pTerminal, pMenuResponse, pPlayer)
	local message = "@mustafar/working_droid_factory:access_denied"

	if (readData(MustafarWorkingDroidFactory:getStateKey("guardianUnlocked")) == 1) then
		message = "@mustafar/decrepit_droid_factory:decrepit_not_locked"
	end

	LuaObjectMenuResponse(pMenuResponse):addRadialMenuItem(20, 3, message)
end

function MustafarGuardianTerminalMenuComponent:handleObjectMenuSelect(pTerminal, pPlayer, selectedID)
	if (pTerminal == nil or pPlayer == nil or selectedID ~= 20
		or SceneObject(pPlayer):getParentID() ~= SceneObject(pTerminal):getParentID()
		or not CreatureObject(pPlayer):isInRangeWithObject(pTerminal, 4)) then
		return
	end

	local factory = MustafarWorkingDroidFactory

	if (SceneObject(pTerminal):getObjectID() ~= readData(factory:getStateKey("guardianTerminal"))) then
		return
	end

	if (readData(factory:getStateKey("guardianUnlocked")) == 1) then
		CreatureObject(pPlayer):sendSystemMessage("@mustafar/decrepit_droid_factory:decrepit_not_locked")
	elseif (readData(factory:getStateKey("twinsDefeated")) ~= 1) then
		factory:broadcast(getSceneObject(factory.buildingId), "@mustafar/working_droid_factory:twin_kill_clue")
	else
		local pBuilding = getSceneObject(factory.buildingId)

		if (factory:setRoomLocked(pBuilding, "hall2", false)) then
			writeData(factory:getStateKey("guardianUnlocked"), 1)
			factory:broadcast(pBuilding, "@mustafar/decrepit_droid_factory:access_granted")
		end
	end
end

MustafarDevistatorInhibitorMenuComponent = {}

function MustafarWorkingDroidFactory:queueDeviceUse(device, pTerminal, pPlayer, selectedID)
	if (pTerminal == nil or pPlayer == nil or selectedID ~= 20) then
		return
	end
	local pBuilding = getSceneObject(self.buildingId)
	if (pBuilding == nil) then
		printLuaError("MustafarWorkingDroidFactory: missing building while using Devistator device")
		return
	end
	createEvent(1, "MustafarWorkingDroidFactory", "useDevice", pBuilding,
		device .. "|" .. SceneObject(pTerminal):getObjectID() .. "|" .. SceneObject(pPlayer):getObjectID()
		.. "|" .. readData(self:getStateKey("instanceEpoch")))
end

function MustafarWorkingDroidFactory:useDevice(pBuilding, args)
	if (pBuilding == nil) then
		return
	end
	local device, terminalId, playerId, epoch = string.match(args, "^(%a+)|(%d+)|(%d+)|(%d+)$")
	if (tonumber(epoch) ~= readData(self:getStateKey("instanceEpoch"))) then
		return
	end
	local pTerminal = getSceneObject(tonumber(terminalId) or 0)
	local pPlayer = getSceneObject(tonumber(playerId) or 0)
	if (device == "inhibitor") then
		MustafarDevistatorInhibitorMenuComponent:applyUse(pTerminal, pPlayer)
	elseif (device == "repair") then
		MustafarDevistatorRepairMenuComponent:applyUse(pTerminal, pPlayer)
	else
		printLuaError("MustafarWorkingDroidFactory: invalid Devistator device event")
	end
end

function MustafarDevistatorInhibitorMenuComponent:fillObjectMenuResponse(pTerminal, pMenuResponse, pPlayer)
	local factory = MustafarWorkingDroidFactory
	local pMobile = factory:getDevistator()
	local message = "@mustafar/working_droid_factory:inhibitor_inactive"
	if (pMobile ~= nil and not CreatureObject(pMobile):isDead()
		and readData(factory:getStateKey("devistatorDevicesReady")) == 1) then
		if (readData(factory:getStateKey("repairDisabled")) == 1) then
			message = "@mustafar/working_droid_factory:inhibitor_recharging"
		elseif (CreatureObject(pMobile):isInCombat()) then
			message = "@mustafar/working_droid_factory:inhibitor_collect"
		end
	end
	LuaObjectMenuResponse(pMenuResponse):addRadialMenuItem(20, 3, message)
end

function MustafarDevistatorInhibitorMenuComponent:handleObjectMenuSelect(pTerminal, pPlayer, selectedID)
	MustafarWorkingDroidFactory:queueDeviceUse("inhibitor", pTerminal, pPlayer, selectedID)
end

function MustafarDevistatorInhibitorMenuComponent:applyUse(pTerminal, pPlayer)
	if (pTerminal == nil or pPlayer == nil
		or SceneObject(pPlayer):getParentID() ~= SceneObject(pTerminal):getParentID()
		or not CreatureObject(pPlayer):isInRangeWithObject(pTerminal, 4)) then
		return
	end

	local factory = MustafarWorkingDroidFactory
	if (SceneObject(pTerminal):getObjectID() ~= readData(factory:getStateKey("inhibitor"))) then
		return
	end

	local pMobile = factory:getDevistator()
	if (pMobile == nil or CreatureObject(pMobile):isDead() or readData(factory:getStateKey("devistatorDevicesReady")) ~= 1) then
		CreatureObject(pPlayer):sendSystemMessage("@mustafar/working_droid_factory:inhibitor_inactive")
		return
	end

	factory:refreshDevistatorCombat(pMobile)
	if (readData(factory:getStateKey("repairDisabled")) == 1) then
		CreatureObject(pPlayer):sendSystemMessage("@mustafar/working_droid_factory:inhibitor_recharging")
	elseif (not CreatureObject(pMobile):isInCombat()) then
		CreatureObject(pPlayer):sendSystemMessage("@mustafar/working_droid_factory:inhibitor_inactive")
	else
		writeData(SceneObject(pPlayer):getObjectID() .. ":mustafarInhibitor", readData(factory:getStateKey("devistatorEpoch")))
		CreatureObject(pPlayer):sendSystemMessage("@mustafar/working_droid_factory:inhibitor_taken")
	end
end

MustafarDevistatorRepairMenuComponent = {}

function MustafarDevistatorRepairMenuComponent:fillObjectMenuResponse(pTerminal, pMenuResponse, pPlayer)
	local message = "@mustafar/working_droid_factory:rru_active"
	if (readData(MustafarWorkingDroidFactory:getStateKey("repairDisabled")) == 1) then
		message = "@mustafar/working_droid_factory:rru_inactive"
	end
	LuaObjectMenuResponse(pMenuResponse):addRadialMenuItem(20, 3, message)
end

function MustafarDevistatorRepairMenuComponent:handleObjectMenuSelect(pTerminal, pPlayer, selectedID)
	MustafarWorkingDroidFactory:queueDeviceUse("repair", pTerminal, pPlayer, selectedID)
end

function MustafarDevistatorRepairMenuComponent:applyUse(pTerminal, pPlayer)
	if (pTerminal == nil or pPlayer == nil
		or SceneObject(pPlayer):getParentID() ~= SceneObject(pTerminal):getParentID()
		or not CreatureObject(pPlayer):isInRangeWithObject(pTerminal, 4)) then
		return
	end

	local factory = MustafarWorkingDroidFactory
	if (SceneObject(pTerminal):getObjectID() ~= readData(factory:getStateKey("repair"))
		or readData(factory:getStateKey("devistatorDevicesReady")) ~= 1) then
		return
	end

	local pMobile = factory:getDevistator()
	if (pMobile == nil or CreatureObject(pMobile):isDead()) then
		return
	end
	factory:refreshDevistatorCombat(pMobile)
	if (readData(factory:getStateKey("repairDisabled")) == 1) then
		return
	end

	local inhibitorKey = SceneObject(pPlayer):getObjectID() .. ":mustafarInhibitor"
	local token = readData(inhibitorKey)
	deleteData(inhibitorKey)
	local epoch = readData(factory:getStateKey("devistatorEpoch"))
	if (token == 0 or token ~= epoch or not CreatureObject(pMobile):isInCombat()) then
		CreatureObject(pPlayer):sendSystemMessage("@mustafar/working_droid_factory:rru_clue")
		return
	end

	writeData(factory:getStateKey("repairDisabled"), 1)
	AiAgent(pMobile):setScriptDamageImmune(false)
	SceneObject(pTerminal):playEffect("clienteffect/cyborg_itm_powerdown.cef", "")
	local pBuilding = getSceneObject(factory.buildingId)
	if (pBuilding ~= nil) then
		factory:broadcast(pBuilding, "@mustafar/working_droid_factory:rru_falter")
	end
	createEvent(getRandomNumber(15, 28) * 1000, "MustafarWorkingDroidFactory", "restoreRepair", pBuilding, tostring(epoch))
end
