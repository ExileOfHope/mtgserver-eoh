MustafarUplinkCave = ScreenPlay:new {
	planet = "mustafar",
	buildingId = 700003509,
	cellId = 700003510,
	path = {
		{ -105, -1, 124 }, { -106, -2, 79 }, { -78, -2, 71 },
		{ -56, 0, 40 }, { -70, -1, 0 }, { -54, -1, -30 },
		{ -8, -2, -1 }, { -82, 0, -5 }, { -99, -3, -45 },
		{ -101, -2, -73 }, { -102, -3, -26 },
	},
	lairs = {
		{ -100, -6, 37 }, { -71, -1, -1 },
		{ -36, -3, -27 }, { -93, -3, -44 },
	},
	foremanSpawners = {
		{ -74, 0, 75 }, { -6, -1, 0 }, { -102, 0, -87 },
	},
}

registerScreenPlay("MustafarUplinkCave", true)

function MustafarUplinkCave:key(name)
	return "mustafarUplink:" .. name
end

function MustafarUplinkCave:start()
	if (not isZoneEnabled(self.planet)) then
		return
	end
	local pBuilding = getSceneObject(self.buildingId)
	if (pBuilding == nil) then
		printLuaError("MustafarUplinkCave: missing building")
		return
	end
	createObserver(ENTEREDBUILDING, "MustafarUplinkCave", "onEnter", pBuilding)
end

function MustafarUplinkCave:onEnter(pBuilding, pPlayer)
	if (pBuilding ~= nil and pPlayer ~= nil and SceneObject(pPlayer):isPlayerCreature()) then
		createEvent(1, "MustafarUplinkCave", "begin", pBuilding, "")
	end
	return 0
end

function MustafarUplinkCave:remember(pObject)
	local id = SceneObject(pObject):getObjectID()
	writeStringData(self:key("objects"), readStringData(self:key("objects")) .. id .. ",")
	return id
end

function MustafarUplinkCave:forget(id)
	local key = self:key("objects")
	writeStringData(key, (string.gsub(readStringData(key), "%f[%d]" .. id .. ",", "")))
	deleteStringData(id .. ":uplinkRole")
	deleteData(id .. ":uplinkEpoch")
	deleteData(id .. ":uplinkIndex")
	deleteData(id .. ":uplinkSlot")
	deleteData(id .. ":uplinkExplodeAt")
	deleteData(id .. ":uplinkTarget")
	deleteData(id .. ":uplinkMoveAt")
	deleteData(id .. ":uplinkVulnerableAt")
	deleteStringData(id .. ":uplinkDisabled")
end

function MustafarUplinkCave:reset(pBuilding)
	writeData(self:key("epoch"), readData(self:key("epoch")) + 1)
	deleteData(self:key("phase"))
	for id in string.gmatch(readStringData(self:key("objects")), "%d+") do
		local pObject = getSceneObject(tonumber(id))
		deleteStringData(id .. ":uplinkRole")
		deleteData(id .. ":uplinkEpoch")
		deleteData(id .. ":uplinkIndex")
		deleteData(id .. ":uplinkSlot")
		deleteData(id .. ":uplinkExplodeAt")
		deleteData(id .. ":uplinkTarget")
		deleteData(id .. ":uplinkMoveAt")
		deleteData(id .. ":uplinkVulnerableAt")
		deleteStringData(id .. ":uplinkDisabled")
		if (pObject ~= nil) then
			SceneObject(pObject):destroyObjectFromWorld()
		end
	end
	deleteStringData(self:key("objects"))
	for index = 1, #self.path do
		deleteData(self:key("relay" .. index))
	end
	for index = 1, #self.lairs do
		deleteData(self:key("lair" .. index))
		deleteData(self:key("soldierEnabled" .. index))
		for slot = 1, 8 do
			deleteData(self:key("bug" .. index .. ":" .. slot))
			deleteData(self:key("bugReady" .. index .. ":" .. slot))
			if (slot <= 3) then
				deleteData(self:key("soldier" .. index .. ":" .. slot))
				deleteData(self:key("soldierReady" .. index .. ":" .. slot))
			end
		end
	end
	for index = 1, #self.foremanSpawners do
		for slot = 1, 2 do
			deleteData(self:key("foremanDrone" .. index .. ":" .. slot))
			deleteData(self:key("foremanDroneReady" .. index .. ":" .. slot))
		end
		for index = 1, 4 do
			deleteData(self:key("guard" .. index))
		end
	end
	for _, name in ipairs({ "droid", "droidReady", "droidMoveAt", "pathIndex", "pathDirection", "foreman", "repairAt" }) do
		deleteData(self:key(name))
	end
end

function MustafarUplinkCave:begin(pBuilding)
	if (pBuilding == nil or readData(self:key("phase")) ~= 0
		or not MustafarInstances:hasPlayersInside(pBuilding)) then
		return
	end
	self:reset(pBuilding)
	local now = getTimestampMilli()
	for index, pos in ipairs(self.lairs) do
		local pLair = spawnSceneObject(self.planet,
			"object/tangible/dungeon/mustafar/uplink_trial/beetle_lair.iff",
			pos[1], pos[2], pos[3], self.cellId, 0)
		if (pLair == nil) then
			printLuaError("MustafarUplinkCave: failed to spawn lair " .. index .. "; retrying")
			self:reset(pBuilding)
			createEvent(10000, "MustafarUplinkCave", "begin", pBuilding, "")
			return
		end
		local id = self:remember(pLair)
		writeData(self:key("lair" .. index), id)
		writeData(id .. ":uplinkIndex", index)
		writeData(id .. ":uplinkEpoch", readData(self:key("epoch")))
		TangibleObject(pLair):setMaxCondition(50000)
		TangibleObject(pLair):setPvpStatusBitmask(ATTACKABLE)
		createObserver(OBJECTDISABLED, "MustafarUplinkCave", "onLairDisabled", pLair)
		for slot = 1, 8 do
			writeData(self:key("bugReady" .. index .. ":" .. slot), now + (5 + (slot - 1) * 20) * 1000)
		end
	end
	writeData(self:key("phase"), 1)
	writeData(self:key("droidReady"), now + 25000)
	writeData(self:key("repairAt"), now + 10000)
	createEvent(1000, "MustafarUplinkCave", "tick", pBuilding, tostring(readData(self:key("epoch"))))
end

function MustafarUplinkCave:onLairDisabled(pLair)
	if (pLair == nil) then
		return 1
	end
	local id = SceneObject(pLair):getObjectID()
	local index = readData(id .. ":uplinkIndex")
	local epoch = readData(id .. ":uplinkEpoch")
	local pBuilding = getSceneObject(self.buildingId)
	if (index > 0 and pBuilding ~= nil) then
		writeStringData(id .. ":uplinkDisabled", "1")
		createEvent(1, "MustafarUplinkCave", "destroyLair", pBuilding, index .. "|" .. id .. "|" .. epoch)
	end
	return 1
end

function MustafarUplinkCave:destroyLair(pBuilding, args)
	local index, id, epoch = string.match(args, "^(%d+)|(%d+)|(%d+)$")
	index, id, epoch = tonumber(index), tonumber(id), tonumber(epoch)
	if (pBuilding == nil or index == nil or epoch ~= readData(self:key("epoch"))
		or readData(self:key("lair" .. index)) ~= id) then
		return
	end
	local pLair = getSceneObject(id)
	if (pLair ~= nil) then
		SceneObject(pLair):playEffect("clienteffect/combat_explosion_lair_large.cef", "")
		SceneObject(pLair):destroyObjectFromWorld()
	end
	self:forget(id)
	deleteData(self:key("lair" .. index))
	if (readData(self:key("phase")) == 1) then
		writeData(self:key("soldierEnabled" .. index), 1)
		local now = getTimestampMilli()
		for slot = 1, 3 do
			writeData(self:key("soldierReady" .. index .. ":" .. slot), now + (5 + (slot - 1) * 20) * 1000)
		end
	end
end

function MustafarUplinkCave:spawnMobile(role, index, slot, name, pos, now)
	local pMobile = spawnMobile(self.planet, name, 0, pos[1], pos[2], pos[3], 0, self.cellId)
	if (pMobile == nil) then
		printLuaError("MustafarUplinkCave: failed to spawn " .. name)
		return nil
	end
	local id = self:remember(pMobile)
	writeStringData(id .. ":uplinkRole", role)
	writeData(id .. ":uplinkIndex", index)
	writeData(id .. ":uplinkSlot", slot)
	writeData(id .. ":uplinkEpoch", readData(self:key("epoch")))
	createObserver(OBJECTDESTRUCTION, "MustafarUplinkCave", "onMobileKilled", pMobile)
	if (role == "droid") then
		AiAgent(pMobile):addObjectFlag(AI_NOAIAGGRO)
		AiAgent(pMobile):addObjectFlag(AI_FOLLOW)
		AiAgent(pMobile):setMovementState(AI_PATROLLING)
	else
		AiAgent(pMobile):setScriptDamageImmune(true)
		writeData(id .. ":uplinkVulnerableAt", now + ((role == "bug" or role == "soldier") and 8000 or 4000))
	end
	return pMobile
end

function MustafarUplinkCave:onMobileKilled(pMobile)
	if (pMobile == nil) then
		return 1
	end
	local id = SceneObject(pMobile):getObjectID()
	local role = readStringData(id .. ":uplinkRole")
	local pBuilding = getSceneObject(self.buildingId)
	if (role ~= "" and pBuilding ~= nil) then
		createEvent(1, "MustafarUplinkCave", "handleDeath", pBuilding,
			id .. "|" .. readData(id .. ":uplinkEpoch"))
	end
	return 1
end

function MustafarUplinkCave:handleDeath(pBuilding, args)
	local id, epoch = string.match(args, "^(%d+)|(%d+)$")
	id, epoch = tonumber(id), tonumber(epoch)
	if (pBuilding == nil or id == nil or epoch ~= readData(self:key("epoch"))
		or readData(id .. ":uplinkEpoch") ~= epoch) then
		return
	end
	local role = readStringData(id .. ":uplinkRole")
	if (role == "foreman" and readData(self:key("foreman")) == id and readData(self:key("phase")) == 2) then
		self:win(pBuilding)
	elseif (role == "droid" and readData(self:key("droid")) == id and readData(self:key("phase")) == 1) then
		deleteData(self:key("droid"))
		writeData(self:key("droidReady"), getTimestampMilli() + 10000)
		createEvent(10000, "MustafarUplinkCave", "cleanupDroid", pBuilding, id .. "|" .. epoch)
	elseif (role == "bug" or role == "soldier" or role == "foremanDrone" or role == "guard") then
		deleteData(id .. ":uplinkTarget")
		writeData(id .. ":uplinkExplodeAt", getTimestampMilli() + 5000)
		local pMobile = getSceneObject(id)
		if (pMobile ~= nil) then
			SceneObject(pMobile):playEffect("clienteffect/mus_kubaza_warning.cef", "")
		end
	end
end

function MustafarUplinkCave:cleanupDroid(pBuilding, args)
	local id, epoch = string.match(args, "^(%d+)|(%d+)$")
	id, epoch = tonumber(id), tonumber(epoch)
	if (pBuilding == nil or id == nil or epoch ~= readData(self:key("epoch"))
		or readData(id .. ":uplinkEpoch") ~= epoch or readData(self:key("droid")) == id) then
		return
	end
	local pDroid = getSceneObject(id)
	if (pDroid ~= nil) then
		SceneObject(pDroid):destroyObjectFromWorld()
	end
	self:forget(id)
end

function MustafarUplinkCave:poolKey(role, index, slot)
	return role .. index .. ":" .. slot
end

function MustafarUplinkCave:releaseMobile(id, role, index, slot, now)
	local key = self:poolKey(role, index, slot)
	if (readData(self:key(key)) == id) then
		deleteData(self:key(key))
		local delay = role == "bug" and getRandomNumber(30, 60)
			or role == "soldier" and getRandomNumber(75, 100) or 3
		writeData(self:key(role .. "Ready" .. index .. ":" .. slot), now + delay * 1000)
	end
	local pMobile = getSceneObject(id)
	if (pMobile ~= nil) then
		SceneObject(pMobile):destroyObjectFromWorld()
	end
	self:forget(id)
end

function MustafarUplinkCave:distanceSquared(pObject, pOther)
	if (SceneObject(pObject):getParentID() ~= SceneObject(pOther):getParentID()) then
		return math.huge
	end
	local a, b = SceneObject(pObject), SceneObject(pOther)
	return (a:getPositionX() - b:getPositionX()) ^ 2
		+ (a:getPositionY() - b:getPositionY()) ^ 2
		+ (a:getPositionZ() - b:getPositionZ()) ^ 2
end

function MustafarUplinkCave:explode(pMobile, damage)
	SceneObject(pMobile):playEffect("clienteffect/exp_ap_landmine.cef", "")
	local pCell = getSceneObject(self.cellId)
	if (pCell == nil) then return end
	local cell = SceneObject(pCell)
	for i = 0, cell:getContainerObjectsSize() - 1 do
		local pTarget = cell:getContainerObject(i)
		if (pTarget ~= nil and (SceneObject(pTarget):isPlayerCreature()
			or (SceneObject(pTarget):isAiAgent() and AiAgent(pTarget):isPet()))
			and not CreatureObject(pTarget):isDead() and self:distanceSquared(pMobile, pTarget) <= 49) then
			CreatureObject(pTarget):inflictDamage(pMobile, 0, damage, 1)
		end
	end
end

function MustafarUplinkCave:spawnPool(role, index, slot, pos, now)
	local name
	if (role == "bug") then
		name = getRandomNumber(0, 9) > 7 and "som_link_lava_beetle_worker" or "som_link_lava_beetle_drone"
	elseif (role == "soldier") then
		name = "som_link_lava_beetle_soldier"
	else
		name = "som_link_lava_beetle_drone"
	end
	local pMobile = self:spawnMobile(role, index, slot, name, pos, now)
	if (pMobile ~= nil) then
		writeData(self:key(self:poolKey(role, index, slot)), SceneObject(pMobile):getObjectID())
	else
		writeData(self:key(role .. "Ready" .. index .. ":" .. slot), now + 10000)
	end
end

function MustafarUplinkCave:tickPool(role, index, slot, enabled, pos, now)
	local key = self:poolKey(role, index, slot)
	local id = readData(self:key(key))
	local pMobile = getSceneObject(id)
	if (id ~= 0 and pMobile == nil) then
		self:releaseMobile(id, role, index, slot, now)
		id = 0
	elseif (pMobile ~= nil) then
		local explodeAt = readData(id .. ":uplinkExplodeAt")
		if (explodeAt > 0 and now >= explodeAt) then
			local target = readData(id .. ":uplinkTarget")
			if (role == "bug" and target > 0 and CreatureObject(pMobile):isInCombat()
				and not CreatureObject(pMobile):isDead()) then
				deleteData(id .. ":uplinkExplodeAt")
				deleteData(id .. ":uplinkTarget")
			else
				self:explode(pMobile, role == "foremanDrone" and 2500 or 500)
				if (role == "bug" and target > 0) then
					local relayID = readData(self:key("relay" .. target))
					local pRelay = getSceneObject(relayID)
					if (pRelay ~= nil and self:distanceSquared(pMobile, pRelay) <= 25) then
						SceneObject(pRelay):destroyObjectFromWorld()
						deleteData(self:key("relay" .. target))
						self:forget(relayID)
					end
				end
				self:releaseMobile(id, role, index, slot, now)
				id, pMobile = 0, nil
			end
		elseif (not CreatureObject(pMobile):isDead()) then
			self:controlMobile(pMobile, role, now)
		end
	end
	if (id == 0 and enabled and now >= readData(self:key(role .. "Ready" .. index .. ":" .. slot))) then
		self:spawnPool(role, index, slot, pos, now)
	end
end

function MustafarUplinkCave:controlMobile(pMobile, role, now)
	local id = SceneObject(pMobile):getObjectID()
	local vulnerableAt = readData(id .. ":uplinkVulnerableAt")
	if (vulnerableAt > 0 and now >= vulnerableAt) then
		AiAgent(pMobile):setScriptDamageImmune(false)
		deleteData(id .. ":uplinkVulnerableAt")
	end
	if (vulnerableAt > now or CreatureObject(pMobile):isInCombat()) then
		return
	end
	if (role == "foremanDrone") then
		local pForeman = getSceneObject(readData(self:key("foreman")))
		if (pForeman == nil or CreatureObject(pForeman):isDead()) then
			return
		end
		if (self:distanceSquared(pMobile, pForeman) < 49) then
			CreatureObject(pForeman):healDamage(10000, 0)
			AiAgent(pForeman):addTimedSkillModBuff("mustafar_uplink_enrage", "combat_haste", 50, 18)
			writeData(id .. ":uplinkExplodeAt", now)
		elseif (now >= readData(id .. ":uplinkMoveAt")) then
			AiAgent(pMobile):clearPatrolPoints()
			AiAgent(pMobile):setNextPosition(SceneObject(pForeman):getPositionX(), SceneObject(pForeman):getPositionZ(),
				SceneObject(pForeman):getPositionY(), self.cellId)
			writeData(id .. ":uplinkMoveAt", now + 5000)
		end
	elseif (role == "bug") then
		for index = 1, #self.path do
			local pRelay = getSceneObject(readData(self:key("relay" .. index)))
			if (pRelay ~= nil and self:distanceSquared(pMobile, pRelay) <= 25) then
				if (readData(id .. ":uplinkExplodeAt") == 0) then
					writeData(id .. ":uplinkTarget", index)
					writeData(id .. ":uplinkExplodeAt", now + 5000)
				end
				return
			end
		end
		if (now >= readData(id .. ":uplinkMoveAt")) then
			local point = self.path[getRandomNumber(1, #self.path)]
			AiAgent(pMobile):clearPatrolPoints()
			AiAgent(pMobile):setNextPosition(point[1], point[2], point[3], self.cellId)
			writeData(id .. ":uplinkMoveAt", now + 30000)
		end
	elseif (role == "soldier") then
		local targets = {}
		for _, pPlayer in ipairs(SceneObject(pMobile):getPlayersInRange(192) or {}) do
			if (SceneObject(pPlayer):getParentID() == self.cellId and not CreatureObject(pPlayer):isDead()) then
				targets[#targets + 1] = pPlayer
			end
		end
		local pDroid = getSceneObject(readData(self:key("droid")))
		if (pDroid ~= nil and not CreatureObject(pDroid):isDead()) then
			targets[#targets + 1] = pDroid
		end
		if (#targets > 0) then
			local target = targets[getRandomNumber(1, #targets)]
			AiAgent(pMobile):addDefender(target)
			AiAgent(pMobile):setFollowObject(target)
		end
	end
end

function MustafarUplinkCave:moveDroid(pDroid, now)
	local index = readData(self:key("pathIndex"))
	local point = self.path[index]
	if (point ~= nil) then
		AiAgent(pDroid):clearPatrolPoints()
		AiAgent(pDroid):setNextPosition(point[1], point[2], point[3], self.cellId)
		writeData(self:key("droidMoveAt"), now + 30000)
	end
end

function MustafarUplinkCave:onDroidArrived(pDroid)
	if (pDroid ~= nil) then
		local id = SceneObject(pDroid):getObjectID()
		local pBuilding = getSceneObject(self.buildingId)
		if (pBuilding ~= nil) then
			createEvent(1, "MustafarUplinkCave", "advanceDroid", pBuilding,
				id .. "|" .. readData(id .. ":uplinkEpoch"))
		end
	end
	return 0
end

function MustafarUplinkCave:advanceDroid(pBuilding, args)
	local id, epoch = string.match(args, "^(%d+)|(%d+)$")
	id, epoch = tonumber(id), tonumber(epoch)
	if (pBuilding == nil or id == nil) then return end
	local pDroid = getSceneObject(id)
	local index = readData(self:key("pathIndex"))
	local point = self.path[index]
	if (epoch ~= readData(self:key("epoch"))
		or readData(self:key("phase")) ~= 1 or readData(self:key("droid")) ~= id
		or pDroid == nil or CreatureObject(pDroid):isDead() or point == nil) then
		return
	end
	local mobile = SceneObject(pDroid)
	if (mobile:getParentID() ~= self.cellId or (mobile:getPositionX() - point[1]) ^ 2
		+ (mobile:getPositionY() - point[3]) ^ 2 > 4) then
		return
	end
	if (getSceneObject(readData(self:key("relay" .. index))) == nil) then
		local pRelay = spawnSceneObject(self.planet, "object/tangible/dungeon/mustafar/uplink_trial/relay_object.iff",
			point[1], point[2], point[3], self.cellId, 0)
		if (pRelay == nil) then
			printLuaError("MustafarUplinkCave: failed to spawn relay " .. index)
			createEvent(10000, "MustafarUplinkCave", "advanceDroid", pBuilding, args)
			return
		end
		writeData(self:key("relay" .. index), self:remember(pRelay))
		SceneObject(pRelay):playEffect("clienteffect/mus_relay_create.cef", "")
	end
	local count = 0
	for i = 1, #self.path do
		if (getSceneObject(readData(self:key("relay" .. i))) ~= nil) then
			count = count + 1
		end
	end
	if (count == #self.path) then
		self:beginForeman(pBuilding)
		return
	end
	local direction = readData(self:key("pathDirection"))
	if (index == #self.path) then direction = 2 end
	if (index == 1) then direction = 1 end
	writeData(self:key("pathDirection"), direction)
	writeData(self:key("pathIndex"), index + (direction == 1 and 1 or -1))
	self:moveDroid(pDroid, getTimestampMilli())
end

function MustafarUplinkCave:beginForeman(pBuilding)
	local now = getTimestampMilli()
	local pForeman = self:spawnMobile("foreman", 0, 0, "som_link_lava_beetle_foreman", { -58, -5, 11 }, now)
	if (pForeman == nil) then
		createEvent(10000, "MustafarUplinkCave", "retryForeman", pBuilding, tostring(readData(self:key("epoch"))))
		return
	end
	writeData(self:key("foreman"), SceneObject(pForeman):getObjectID())
	writeData(self:key("phase"), 2)
	for index = 1, 4 do
		self:spawnGuard(pBuilding, readData(self:key("epoch")) .. "|" .. index)
	end
	for index = 1, #self.lairs do
		deleteData(self:key("soldierEnabled" .. index))
		for slot = 1, 3 do
			local id = readData(self:key(self:poolKey("soldier", index, slot)))
			if (id ~= 0) then
				self:releaseMobile(id, "soldier", index, slot, now)
			end
		end
	end
	for index = 1, #self.foremanSpawners do
		for slot = 1, 2 do
			writeData(self:key("foremanDroneReady" .. index .. ":" .. slot), now + (5 + (slot - 1) * 20) * 1000)
		end
	end
	local pDroid = getSceneObject(readData(self:key("droid")))
	if (pDroid ~= nil) then
		AiAgent(pDroid):setScriptDamageImmune(true)
		AiAgent(pDroid):clearPatrolPoints()
	end
	self:broadcast(pBuilding, "@mustafar/uplink_cave:foreman_spawn")
end

function MustafarUplinkCave:spawnGuard(pBuilding, args)
	local epoch, index = string.match(args, "^(%d+)|(%d+)$")
	epoch, index = tonumber(epoch), tonumber(index)
	if (pBuilding == nil or index == nil or epoch ~= readData(self:key("epoch"))
		or readData(self:key("phase")) ~= 2 or readData(self:key("guard" .. index)) ~= 0) then
		return
	end
	local offsets = { { -10, -10 }, { -10, 10 }, { 10, -10 }, { 10, 10 } }
	local offset = offsets[index]
	if (offset == nil) then return end
	local pGuard = self:spawnMobile("guard", 0, 0, "som_link_lava_beetle_defender",
		{ -58 + offset[1], -5, 11 + offset[2] }, getTimestampMilli())
	if (pGuard ~= nil) then
		writeData(self:key("guard" .. index), SceneObject(pGuard):getObjectID())
	else
		createEvent(10000, "MustafarUplinkCave", "spawnGuard", pBuilding, args)
	end
end

function MustafarUplinkCave:retryForeman(pBuilding, epoch)
	if (pBuilding ~= nil and tonumber(epoch) == readData(self:key("epoch")) and readData(self:key("phase")) == 1) then
		self:beginForeman(pBuilding)
	end
end

function MustafarUplinkCave:broadcast(pBuilding, message)
	local pCell = getSceneObject(self.cellId)
	if (pCell == nil) then return end
	local cell = SceneObject(pCell)
	for i = 0, cell:getContainerObjectsSize() - 1 do
		local pPlayer = cell:getContainerObject(i)
		if (pPlayer ~= nil and SceneObject(pPlayer):isPlayerCreature()) then
			CreatureObject(pPlayer):sendSystemMessage(message)
		end
	end
end

function MustafarUplinkCave:win(pBuilding)
	writeData(self:key("phase"), 3)
	for index = 1, #self.foremanSpawners do
		for slot = 1, 2 do
			local id = readData(self:key(self:poolKey("foremanDrone", index, slot)))
			if (id ~= 0) then
				self:releaseMobile(id, "foremanDrone", index, slot, getTimestampMilli())
			end
		end
	end
	self:broadcast(pBuilding, "The uplink has been established.")
	MustafarInstances:awardBadgeToPlayersInside(pBuilding, MustafarInstances.badges.victory_kubaza)
end

function MustafarUplinkCave:tick(pBuilding, epoch)
	local phase = readData(self:key("phase"))
	if (pBuilding == nil or tonumber(epoch) ~= readData(self:key("epoch")) or phase == 0) then
		return
	end
	local now = getTimestampMilli()
	if (phase == 1) then
		local droidID = readData(self:key("droid"))
		local pDroid = getSceneObject(droidID)
		if (droidID ~= 0 and pDroid == nil) then
			deleteData(self:key("droid"))
			writeData(self:key("droidReady"), now + 10000)
		elseif (droidID == 0 and now >= readData(self:key("droidReady"))) then
			pDroid = self:spawnMobile("droid", 0, 0, "som_link_relay_droid", { -81, 0, 128 }, now)
			if (pDroid ~= nil) then
				writeData(self:key("droid"), SceneObject(pDroid):getObjectID())
				writeData(self:key("pathIndex"), 1)
				writeData(self:key("pathDirection"), 1)
				writeData(self:key("droidMoveAt"), now + 25000)
				createObserver(DESTINATIONREACHED, "MustafarUplinkCave", "onDroidArrived", pDroid)
			else
				writeData(self:key("droidReady"), now + 10000)
			end
		elseif (pDroid ~= nil and not CreatureObject(pDroid):isDead()
			and now >= readData(self:key("droidMoveAt"))) then
			self:moveDroid(pDroid, now)
		end
	end
	for index, pos in ipairs(self.lairs) do
		local lairID = readData(self:key("lair" .. index))
		local pLair = getSceneObject(lairID)
		local enabled = false
		if (pLair ~= nil) then
			local disabled = readStringPairWithObjectLocks(pLair, nil, lairID .. ":uplinkDisabled", "")
			enabled = disabled ~= "1"
			if (enabled and now >= readData(self:key("repairAt"))) then
				local tangible = TangibleObject(pLair)
				tangible:setConditionDamage(math.max(0, tangible:getConditionDamage() - 2000))
			end
		end
		for slot = 1, 8 do
			self:tickPool("bug", index, slot, enabled, pos, now)
		end
		for slot = 1, 3 do
			local point = self.path[getRandomNumber(1, #self.path)]
			self:tickPool("soldier", index, slot, phase == 1 and readData(self:key("soldierEnabled" .. index)) == 1, point, now)
		end
	end
	if (now >= readData(self:key("repairAt"))) then
		writeData(self:key("repairAt"), now + 10000)
	end
	for index, pos in ipairs(self.foremanSpawners) do
		for slot = 1, 2 do
			self:tickPool("foremanDrone", index, slot, phase == 2, pos, now)
		end
	end
	local pForeman = getSceneObject(readData(self:key("foreman")))
	if (pForeman ~= nil and not CreatureObject(pForeman):isDead()) then
		self:controlMobile(pForeman, "foreman", now)
	end
	for index = 1, 4 do
		local id = readData(self:key("guard" .. index))
		local pGuard = getSceneObject(id)
		if (pGuard ~= nil) then
			local explodeAt = readData(id .. ":uplinkExplodeAt")
			if (explodeAt > 0 and now >= explodeAt) then
				self:explode(pGuard, 500)
				SceneObject(pGuard):destroyObjectFromWorld()
				self:forget(id)
				deleteData(self:key("guard" .. index))
			elseif (not CreatureObject(pGuard):isDead()) then
				self:controlMobile(pGuard, "guard", now)
			end
		end
	end
	createEvent(1000, "MustafarUplinkCave", "tick", pBuilding, epoch)
end

MustafarInstances.resetHandlers["uplink_cave"] = function(_, pBuilding)
	MustafarUplinkCave:reset(pBuilding)
end
