PatrolSpawner = ScreenPlay:new {
	screenplayName = "",
	zoneName = "",

	startDelay = 10, -- Minutes

	-- Seconds between re-issuing the current waypoint (recovers from leashing/idle wander)
	watchdogInterval = 30,

	-- Seconds to wait at each waypoint before walking to the next one
	waypointDelay = 1,

	-- Fixed x/y offsets per group member so a multi-mobile patrol walks together without stacking
	memberOffsets = {{0, 0}, {2.5, -2}, {-2.5, -2}, {0, -4}, {2.5, -6}, {-2.5, -6}},

	--[[ Patrol Data Table
		{
			spawn = {x, z, y},           -- spawn location (patrol spawner)
			pathType = "cycle",          -- "cycle" (1..n,1..n) or "oscillate" (1..n..1)
			count = 1,                   -- mobiles walking the route (each respawns independently)
			respawnMin = 600,            -- seconds
			respawnMax = 601,            -- seconds
			mobiles = {"mobile1", ...},  -- random candidate; duplicates weight the choice
			points = {{x, z, y}, ...},   -- ordered patrol waypoints
		}
	]]
	patrolData = {},
}

function PatrolSpawner:start()
	if (not isZoneEnabled(self.zoneName)) then
		return
	end

	createEvent(self.startDelay * 60 * 1000, self.screenplayName, "spawnAllPatrols", nil, "")
end

function PatrolSpawner:spawnAllPatrols()
	for i = 1, #self.patrolData, 1 do
		for m = 1, (self.patrolData[i].count or 1), 1 do
			self:spawnPatrol(nil, i .. ":" .. m)
		end
	end
end

-- slot is "patrolNum:member"
function PatrolSpawner:parseSlot(slot)
	local num, member = string.match(slot, "^(%d+):(%d+)$")

	return tonumber(num), tonumber(member)
end

function PatrolSpawner:getMemberOffset(member)
	return self.memberOffsets[((member - 1) % #self.memberOffsets) + 1]
end

function PatrolSpawner:spawnPatrol(pNil, slot)
	local name = self.screenplayName
	local num, member = self:parseSlot(slot)
	local patrol = num ~= nil and self.patrolData[num] or nil

	if (patrol == nil or not isZoneEnabled(self.zoneName)) then
		return
	end

	local offset = self:getMemberOffset(member)
	local mobile = patrol.mobiles[getRandomNumber(#patrol.mobiles)]
	local x = patrol.spawn[1] + offset[1]
	local y = patrol.spawn[3] + offset[2]
	local pMobile = spawnMobile(self.zoneName, mobile, 0, x, getWorldFloor(x, y, self.zoneName), y, 0, 0)

	if (pMobile == nil) then
		Logger:log(name .. ": unable to spawn patrol mobile " .. mobile .. " for patrol " .. slot, LT_ERROR)
		createEvent(getRandomNumber(patrol.respawnMin, patrol.respawnMax) * 1000, name, "spawnPatrol", nil, slot)
		return
	end

	local mobileID = SceneObject(pMobile):getObjectID()

	writeData(name .. ":patrol:" .. slot .. ":mobile", mobileID)
	writeStringData(mobileID .. ":" .. name .. ":patrolSlot", slot)
	writeData(mobileID .. ":" .. name .. ":patrolIndex", 1)
	writeData(mobileID .. ":" .. name .. ":patrolStep", 1)

	-- Stationary stops idle wandering/pathing home so only the scripted route moves the mobile
	AiAgent(pMobile):addObjectFlag(AI_STATIONARY)

	createObserver(DESTINATIONREACHED, name, "patrolDestinationReached", pMobile)
	createObserver(OBJECTDESTRUCTION, name, "patrolMobileKilled", pMobile)

	self:moveToCurrentPoint(pMobile)
	createEvent(self.watchdogInterval * 1000, name, "patrolWatchdog", pMobile, "")
end

function PatrolSpawner:getSlot(pMobile)
	return readStringData(SceneObject(pMobile):getObjectID() .. ":" .. self.screenplayName .. ":patrolSlot")
end

function PatrolSpawner:isCurrentPatrolMobile(pMobile)
	if (pMobile == nil or not SceneObject(pMobile):isAiAgent() or CreatureObject(pMobile):isDead()) then
		return false
	end

	local slot = self:getSlot(pMobile)

	return slot ~= "" and readData(self.screenplayName .. ":patrol:" .. slot .. ":mobile") == SceneObject(pMobile):getObjectID()
end

-- Returns the current waypoint world x, y including this member's offset
function PatrolSpawner:getCurrentPoint(pMobile)
	local num, member = self:parseSlot(self:getSlot(pMobile))
	local point = self.patrolData[num].points[readData(SceneObject(pMobile):getObjectID() .. ":" .. self.screenplayName .. ":patrolIndex")]
	local offset = self:getMemberOffset(member)

	return point[1] + offset[1], point[3] + offset[2]
end

function PatrolSpawner:moveToCurrentPoint(pMobile)
	if (not self:isCurrentPatrolMobile(pMobile) or AiAgent(pMobile):isInCombat()) then
		return
	end

	local x, y = self:getCurrentPoint(pMobile)
	local z = getWorldFloor(x, y, self.zoneName)

	-- Creatures walk straight home after noticing a player or a fight, so home is always the point this one is walking to
	AiAgent(pMobile):setHomeLocation(x, z, y, nil)

	-- Drop any idle-tree random wander points so the scripted route owns movement
	AiAgent(pMobile):clearPatrolPoints()
	AiAgent(pMobile):setNextPosition(x, z, y, 0)
end

function PatrolSpawner:advancePatrol(pMobile)
	local name = self.screenplayName
	local mobileID = SceneObject(pMobile):getObjectID()
	local num = self:parseSlot(self:getSlot(pMobile))
	local patrol = self.patrolData[num]
	local count = #patrol.points
	local index = readData(mobileID .. ":" .. name .. ":patrolIndex")
	local step = readData(mobileID .. ":" .. name .. ":patrolStep")

	if (count < 2) then
		return
	end

	if (patrol.pathType == "oscillate") then
		if (index + step > count or index + step < 1) then
			step = -step
		end

		index = index + step
	else
		index = (index % count) + 1
	end

	writeData(mobileID .. ":" .. name .. ":patrolIndex", index)
	writeData(mobileID .. ":" .. name .. ":patrolStep", step)
end

function PatrolSpawner:patrolDestinationReached(pMobile)
	if (not self:isCurrentPatrolMobile(pMobile)) then
		return 1
	end

	-- Destination can also be the leash home point; only advance when the waypoint itself was reached
	local x, y = self:getCurrentPoint(pMobile)
	local dx = SceneObject(pMobile):getWorldPositionX() - x
	local dy = SceneObject(pMobile):getWorldPositionY() - y

	if ((dx * dx) + (dy * dy) <= 25) then
		self:advancePatrol(pMobile)
	end

	createEvent(self.waypointDelay * 1000, self.screenplayName, "moveToCurrentPoint", pMobile, "")

	return 0
end

function PatrolSpawner:patrolWatchdog(pMobile)
	if (not self:isCurrentPatrolMobile(pMobile)) then
		return
	end

	self:moveToCurrentPoint(pMobile)

	createEvent(self.watchdogInterval * 1000, self.screenplayName, "patrolWatchdog", pMobile, "")
end

function PatrolSpawner:patrolMobileKilled(pMobile, pKiller)
	if (pMobile == nil) then
		return 1
	end

	local name = self.screenplayName
	local mobileID = SceneObject(pMobile):getObjectID()
	local slot = self:getSlot(pMobile)

	deleteStringData(mobileID .. ":" .. name .. ":patrolSlot")
	deleteData(mobileID .. ":" .. name .. ":patrolIndex")
	deleteData(mobileID .. ":" .. name .. ":patrolStep")

	local num = self:parseSlot(slot)
	local patrol = num ~= nil and self.patrolData[num] or nil

	if (patrol == nil or readData(name .. ":patrol:" .. slot .. ":mobile") ~= mobileID) then
		return 1
	end

	deleteData(name .. ":patrol:" .. slot .. ":mobile")
	createEvent(getRandomNumber(patrol.respawnMin, patrol.respawnMax) * 1000, name, "spawnPatrol", nil, slot)

	return 1
end
