-- Mustafar interior combat spawns converted from the NGE dungeon spawn tables (mustafarInteriorSpawnData.lua).
-- Static mobiles stand at their NGE position and heading; entries with a patrol loop their cell waypoints.
-- Ordinary slots respawn after respawnTime; Working Factory encounter bosses reset with the instance.

MustafarInteriorSpawns = ScreenPlay:new {
	planet = "mustafar",
	respawnTime = 600,

	-- Seconds between re-issuing the current patrol waypoint (recovers from combat/leashing)
	watchdogInterval = 30,
	waypointDelay = 2,
}

registerScreenPlay("MustafarInteriorSpawns", true)

function MustafarInteriorSpawns:start()
	if (not isZoneEnabled(self.planet)) then
		return
	end

	for key, instance in pairs(MustafarInteriorSpawnData) do
		for i = 1, #instance.spawns, 1 do
			self:spawnSlot(nil, key .. ":" .. i)
		end
	end
end

-- slot is "instanceKey:spawnIndex"
function MustafarInteriorSpawns:getSlotData(slot)
	local key, index = string.match(slot, "^([%w_]+):(%d+)$")
	local instance = MustafarInteriorSpawnData[key]

	if (instance == nil) then
		return nil, nil
	end

	return instance, instance.spawns[tonumber(index)]
end

function MustafarInteriorSpawns:getCellId(instance, cellName)
	local pBuilding = getSceneObject(instance.buildingId)

	if (pBuilding == nil or not SceneObject(pBuilding):isBuildingObject()) then
		return 0
	end

	local pCell = BuildingObject(pBuilding):getNamedCell(cellName)

	if (pCell == nil) then
		return 0
	end

	return SceneObject(pCell):getObjectID()
end

function MustafarInteriorSpawns:spawnSlot(pNil, slot)
	local instance, spawn = self:getSlotData(slot)

	if (spawn == nil or not isZoneEnabled(self.planet)) then
		return
	end

	if (instance.buildingId == MustafarWorkingDroidFactory.buildingId) then
		local factory = MustafarWorkingDroidFactory

		if ((spawn[1] == "working_hk_58_aurek" or spawn[1] == "working_hk_58_besh")
			and readData(factory:getStateKey("twinsDefeated")) == 1) then
			return
		elseif ((spawn[1] == "working_devistator" or spawn[1] == "working_doom_bringer")
			and readData(factory:getStateKey(spawn[1] .. ":defeated")) == 1) then
			return
		elseif (spawn[1] == "working_hand_of_doom" and readData(factory:getStateKey("doomPhase")) ~= 0) then
			return
		elseif (spawn[1] == "working_master_droid_engineer" and readData(factory:getStateKey("engineerPhase")) ~= 0) then
			return
		elseif (spawn[1] == "working_super_repair_droid" and readData(factory:getStateKey("engineerPhase")) ~= 1) then
			return
		elseif (spawn[1] == "working_blastromech" or spawn[1] == "working_assassin_droid"
			or spawn[1] == "working_detonation_droid" or spawn[1] == "working_repair_droid") then
			return
		end
	end

	local pExisting = getSceneObject(readData("mustafarInterior:" .. slot))

	if (pExisting ~= nil and SceneObject(pExisting):isAiAgent() and not CreatureObject(pExisting):isDead()) then
		return pExisting
	end
	if (pExisting ~= nil) then
		local existingID = SceneObject(pExisting):getObjectID()
		deleteStringData(existingID .. ":mustafarInteriorSlot")
		deleteData(existingID .. ":mustafarInteriorPatrolIndex")
	end

	local placement = spawn
	local cellID = nil
	if (instance.buildingId == MustafarWorkingDroidFactory.buildingId and spawn[1] == "working_super_repair_droid") then
		local x, z, y, cell = string.match(readStringData(MustafarWorkingDroidFactory:getStateKey("engineerDeathPosition")),
			"^([^|]+)|([^|]+)|([^|]+)|(%d+)$")
		x, z, y, cell = tonumber(x), tonumber(z), tonumber(y), tonumber(cell)
		if (x ~= nil and z ~= nil and y ~= nil and cell ~= nil) then
			placement = { spawn[1], spawn[2], x - 1, z, y - 1, spawn[6] }
			cellID = cell
		else
			for _, candidate in ipairs(instance.spawns) do
				if (candidate[1] == "working_master_droid_engineer") then
					placement = { spawn[1], candidate[2], candidate[3] - 1, candidate[4], candidate[5] - 1, spawn[6] }
					break
				end
			end
		end
	end
	cellID = cellID or self:getCellId(instance, placement[2])

	if (cellID == 0) then
		printLuaError("MustafarInteriorSpawns: no cell " .. spawn[2] .. " in building " .. instance.buildingId .. " for slot " .. slot)
		return
	end

	local pMobile = spawnMobile(self.planet, spawn[1], 0, placement[3], placement[4], placement[5], placement[6], cellID)

	if (pMobile == nil) then
		printLuaError("MustafarInteriorSpawns: unable to spawn " .. spawn[1] .. " for slot " .. slot)
		createEvent(self.respawnTime * 1000, "MustafarInteriorSpawns", "spawnSlot", nil, slot)
		return
	end

	local mobileID = SceneObject(pMobile):getObjectID()

	writeData("mustafarInterior:" .. slot, mobileID)
	writeStringData(mobileID .. ":mustafarInteriorSlot", slot)

	-- Stationary stops idle wandering; patrols are moved only by the scripted route below.
	AiAgent(pMobile):addObjectFlag(AI_STATIONARY)

	createObserver(OBJECTDESTRUCTION, "MustafarInteriorSpawns", "onMobileKilled", pMobile)

	if (instance.buildingId == MustafarSherKar.buildingId) then
		MustafarSherKar:onSpawn(pMobile, spawn[1])
	end

	if (instance.buildingId == MustafarWorkingDroidFactory.buildingId) then
		MustafarWorkingDroidFactory:watch(pMobile, spawn[1])
	end

	if (MustafarDecrepitDroidFactory ~= nil and instance.buildingId == MustafarDecrepitDroidFactory.buildingId) then
		MustafarDecrepitDroidFactory:watch(pMobile, spawn[1])
	end

	if (instance.buildingId == MustafarWorkingDroidFactory.buildingId and spawn[1] == "working_devistator") then
		local factory = MustafarWorkingDroidFactory
		AiAgent(pMobile):setScriptDamageImmune(readData(factory:getStateKey("devistatorDevicesReady")) == 1)
		createObserver(STARTCOMBAT, "MustafarWorkingDroidFactory", "onDevistatorCombatStart", pMobile)
		createEvent(1000, "MustafarWorkingDroidFactory", "watchDevistator", getSceneObject(factory.buildingId), slot .. "|" .. mobileID)
	elseif (instance.buildingId == MustafarWorkingDroidFactory.buildingId and spawn[1] == "working_master_droid_engineer") then
		writeData(mobileID .. ":mustafarEngineerPvp", CreatureObject(pMobile):getPvpStatusBitmask())
		CreatureObject(pMobile):setPvpStatusBitmask(0)
		createEvent(1000, "MustafarWorkingDroidFactory", "watchEngineer", getSceneObject(instance.buildingId), slot .. "|" .. mobileID)
	elseif (instance.buildingId == MustafarWorkingDroidFactory.buildingId
		and (spawn[1] == "working_doom_bringer" or spawn[1] == "working_hand_of_doom")) then
		writeData(mobileID .. ":mustafarDoomPvp", CreatureObject(pMobile):getPvpStatusBitmask())
		CreatureObject(pMobile):setPvpStatusBitmask(0)
	end

	if (spawn.patrol ~= nil) then
		writeData(mobileID .. ":mustafarInteriorPatrolIndex", 1)
		createObserver(DESTINATIONREACHED, "MustafarInteriorSpawns", "patrolDestinationReached", pMobile)
		self:moveToCurrentPoint(pMobile)
		createEvent(self.watchdogInterval * 1000, "MustafarInteriorSpawns", "patrolWatchdog", pMobile, "")
	end

	return pMobile
end

function MustafarInteriorSpawns:isCurrentSlotMobile(pMobile)
	if (pMobile == nil or not SceneObject(pMobile):isAiAgent() or CreatureObject(pMobile):isDead()) then
		return false
	end

	local mobileID = SceneObject(pMobile):getObjectID()
	local slot = readStringData(mobileID .. ":mustafarInteriorSlot")

	return slot ~= "" and readData("mustafarInterior:" .. slot) == mobileID
end

function MustafarInteriorSpawns:getCurrentPoint(pMobile)
	local mobileID = SceneObject(pMobile):getObjectID()
	local instance, spawn = self:getSlotData(readStringData(mobileID .. ":mustafarInteriorSlot"))

	if (spawn == nil or spawn.patrol == nil) then
		return nil, 0
	end

	local point = spawn.patrol[readData(mobileID .. ":mustafarInteriorPatrolIndex")]

	return point, self:getCellId(instance, point[1])
end

function MustafarInteriorSpawns:moveToCurrentPoint(pMobile)
	if (not self:isCurrentSlotMobile(pMobile) or AiAgent(pMobile):isInCombat()) then
		return
	end

	local point, cellID = self:getCurrentPoint(pMobile)

	if (point == nil or cellID == 0) then
		return
	end

	-- Creatures walk straight home after noticing a player or a fight, so home is always the point this one is walking to
	AiAgent(pMobile):setHomeLocation(point[2], point[3], point[4], getSceneObject(cellID))

	AiAgent(pMobile):clearPatrolPoints()
	AiAgent(pMobile):setNextPosition(point[2], point[3], point[4], cellID)
end

function MustafarInteriorSpawns:patrolDestinationReached(pMobile)
	if (not self:isCurrentSlotMobile(pMobile)) then
		return 1
	end

	local mobileID = SceneObject(pMobile):getObjectID()
	local point, cellID = self:getCurrentPoint(pMobile)

	if (point == nil) then
		return 1
	end

	-- Destination can also be the leash home point; only advance when the waypoint itself was reached.
	local dx = SceneObject(pMobile):getPositionX() - point[2]
	local dy = SceneObject(pMobile):getPositionY() - point[4]

	if (SceneObject(pMobile):getParentID() == cellID and (dx * dx) + (dy * dy) <= 4) then
		local _, spawn = self:getSlotData(readStringData(mobileID .. ":mustafarInteriorSlot"))
		local index = readData(mobileID .. ":mustafarInteriorPatrolIndex")

		writeData(mobileID .. ":mustafarInteriorPatrolIndex", (index % #spawn.patrol) + 1)
	end

	createEvent(self.waypointDelay * 1000, "MustafarInteriorSpawns", "moveToCurrentPoint", pMobile, "")

	return 0
end

function MustafarInteriorSpawns:patrolWatchdog(pMobile)
	if (not self:isCurrentSlotMobile(pMobile)) then
		return
	end

	self:moveToCurrentPoint(pMobile)

	createEvent(self.watchdogInterval * 1000, "MustafarInteriorSpawns", "patrolWatchdog", pMobile, "")
end

function MustafarInteriorSpawns:onMobileKilled(pMobile, pKiller)
	if (pMobile == nil) then
		return 1
	end

	local mobileID = SceneObject(pMobile):getObjectID()
	local slot = readStringData(mobileID .. ":mustafarInteriorSlot")
	local instance, spawn = self:getSlotData(slot)

	if (slot == "" or readData("mustafarInterior:" .. slot) ~= mobileID) then
		deleteStringData(mobileID .. ":mustafarInteriorSlot")
		deleteData(mobileID .. ":mustafarInteriorPatrolIndex")
		return 1
	end

	if (instance ~= nil and spawn ~= nil and instance.buildingId == MustafarWorkingDroidFactory.buildingId) then
		if (spawn[1] == "working_hk_58_aurek" or spawn[1] == "working_hk_58_besh") then
			return MustafarWorkingDroidFactory:onTwinKilled(pMobile, slot, spawn[1])
		elseif (spawn[1] == "working_hand_of_doom") then
			MustafarWorkingDroidFactory:queueDoomHandKilled(pMobile, slot)
			return 1
		elseif (spawn[1] == "working_devistator" or spawn[1] == "working_doom_bringer"
			or spawn[1] == "working_master_droid_engineer" or spawn[1] == "working_super_repair_droid") then
			MustafarWorkingDroidFactory:queueBossKilled(pMobile, slot, spawn[1])
			return 1
		end
	end

	deleteStringData(mobileID .. ":mustafarInteriorSlot")
	deleteData(mobileID .. ":mustafarInteriorPatrolIndex")

	deleteData("mustafarInterior:" .. slot)
	createEvent(self.respawnTime * 1000, "MustafarInteriorSpawns", "spawnSlot", nil, slot)

	return 1
end
