-- Runs the NGE Mensix sequencer timelines (mustafarMensixSequenceData.lua) against the NPCs
-- spawned by MustafarMensix. A row is held back while its actor is still walking, which delays the
-- rest of that timeline so the actors stay in step.

MustafarMensixSequence = ScreenPlay:new {
	screenplayName = "MustafarMensixSequence",
	planet = "mustafar",
	enabled = { "must_cantina1", "must_cantina2", "must_droid2", "must_joker", "must_miner1", "must_miner_patrol",
		"must_mining_traveler", "must_technician_one", "must_waiting_one" },
	-- Seconds after server arrival, while the client is still catching up
	arrivalSlack = 1.5,
	-- Sequences checked in game with their own value
	sequenceSlack = { must_cantina1 = 1, must_miner_patrol = 1.5 },
	-- Moods the NGE per-NPC scripts set before their sequence begins
	startingMoods = { must_mining_traveler = { male_traveler = "sorry", female_traveler = "angry" } },
	-- Seconds to use instead of the source delay before the row with this time. NGE leaves 20 s for the walk
	-- to the miners' meeting; the arrival hold already waits for both, so the conversation can follow at once.
	-- Row 120 sends the first miner away; NGE's 5 s after the long last line leaves its bubble still up.
	rowGaps = { must_miner_patrol = { [83] = 1, [120] = 10 } },
	-- Seconds of walking before the waypoint is re-issued, and before the move is given up
	reissueInterval = 30,
	moveTimeout = 120,
}

registerScreenPlay("MustafarMensixSequence", false)

function MustafarMensixSequence:startAll()
	for _, name in ipairs(self.enabled) do
		for actorName, mood in pairs(self.startingMoods[name] or {}) do
			local pActor = self:getActor(actorName)

			if (pActor ~= nil) then
				CreatureObject(pActor):setMoodString(mood)
			end
		end

		writeData("mensix:seq:" .. name, 1)
		createEvent(MustafarMensixSequences[name][1].t * 1000, self.screenplayName, "step", nil, name)
	end
end

function MustafarMensixSequence:getActor(actorName)
	return getSceneObject(readData("mensix:actor:" .. actorName))
end

function MustafarMensixSequence:getNode(actorName)
	for _, node in ipairs(MustafarMensixData.nodes) do
		if (node.actor == actorName) then
			return node
		end
	end
end

function MustafarMensixSequence:getCellId(cellName)
	return MustafarMensix:getCellId(getSceneObject(MustafarMensixData.buildingId), cellName)
end

-- Cell-local position of an actor or waypoint
function MustafarMensixSequence:getPosition(targetName)
	local pTarget = self:getActor(targetName)

	if (pTarget ~= nil) then
		local target = SceneObject(pTarget)

		return target:getPositionX(), target:getPositionZ(), target:getPositionY(), target:getParentID()
	end

	local node = self:getNode(targetName)

	if (node == nil) then
		printLuaError("MustafarMensixSequence: unknown target " .. targetName)
		return nil
	end

	return node.x, node.z, node.y, self:getCellId(node.cell)
end

function MustafarMensixSequence:isMoving(actorName)
	return readData("mensix:moving:" .. actorName) == 1
end

-- The loop restart waits for everyone; any other row only for its own actor
function MustafarMensixSequence:isBlocked(rows, row)
	if (row.action ~= "goto") then
		return self:isMoving(row.actor)
	end

	for _, other in ipairs(rows) do
		if (other.actor ~= nil and self:isMoving(other.actor)) then
			return true
		end
	end

	return false
end

function MustafarMensixSequence:step(pNil, name)
	local rows = MustafarMensixSequences[name]
	local index = readData("mensix:seq:" .. name)
	local row = rows[index]

	if (row == nil) then
		return
	end

	if (self:isBlocked(rows, row)) then
		createEvent(1000, self.screenplayName, "step", nil, name)
		return
	end

	local nextIndex, delay

	if (row.action == "goto") then
		nextIndex = tonumber(row.data) + 1
		delay = rows[nextIndex].t
	else
		self:perform(name, row)
		nextIndex = index + 1

		if (rows[nextIndex] == nil) then
			return
		end

		local gaps = self.rowGaps[name]
		delay = (gaps and gaps[rows[nextIndex].t]) or (rows[nextIndex].t - row.t)
	end

	writeData("mensix:seq:" .. name, nextIndex)
	createEvent(math.max(math.floor(delay * 1000 + 0.5), 100), self.screenplayName, "step", nil, name)
end

function MustafarMensixSequence:perform(name, row)
	local pActor = self:getActor(row.actor)

	if (pActor == nil) then
		return
	end

	if (row.action == "moveTo") then
		-- NGE ignores a moveTo that names neither speed
		if (row.data == "walk" or row.data == "run") then
			self:startMove(pActor, name, row.actor, row.target, row.data == "run")
		end
	elseif (row.action == "faceTo") then
		self:faceTarget(pActor, row.target)
	elseif (row.action == "animation") then
		CreatureObject(pActor):doAnimation(row.data)
	elseif (row.action == "say") then
		spatialChat(pActor, "@" .. name .. ":" .. row.data)
	elseif (row.action == "setAnimationMood") then
		CreatureObject(pActor):setMoodString(row.data)
	elseif (row.action == "effect") then
		local x, z, y, cellID = self:getPosition(row.target)

		if (x ~= nil) then
			playClientEffectLoc(pActor, row.data, self.planet, x, z, y, cellID)
		end
	end
end

function MustafarMensixSequence:faceTarget(pActor, targetName)
	local pTarget = self:getActor(targetName)

	if (pTarget ~= nil) then
		SceneObject(pActor):faceObject(pTarget, true)
		return
	end

	local x, _, y = self:getPosition(targetName)

	if (x ~= nil) then
		local actor = SceneObject(pActor)

		-- Heading is measured from +y toward +x
		actor:updateDirection(math.atan(x - actor:getPositionX(), y - actor:getPositionY()))
	end
end

function MustafarMensixSequence:moveToTarget(pActor, targetName)
	local x, z, y, cellID = self:getPosition(targetName)

	if (x == nil) then
		return false
	end

	AiAgent(pActor):clearPatrolPoints()
	AiAgent(pActor):setNextPosition(x, z, y, cellID)

	return true
end

function MustafarMensixSequence:startMove(pActor, name, actorName, targetName, running)
	AiAgent(pActor):setRunning(running == true)

	if (not self:moveToTarget(pActor, targetName)) then
		return
	end

	writeData("mensix:moving:" .. actorName, 1)
	writeData("mensix:walked:" .. actorName, 0)
	createEvent(1000, self.screenplayName, "watchMove", pActor, actorName .. "|" .. targetName .. "|" .. name)
end

function MustafarMensixSequence:watchMove(pActor, args)
	local actorName, targetName, name = string.match(args, "^([^|]+)|([^|]+)|(.+)$")

	if (pActor == nil) then
		deleteData("mensix:moving:" .. actorName)
		return
	end

	local x, _, y, cellID = self:getPosition(targetName)
	local actor = SceneObject(pActor)
	local dx = actor:getPositionX() - x
	local dy = actor:getPositionY() - y

	if (actor:getParentID() == cellID and (dx * dx) + (dy * dy) <= 4) then
		local slack = self.sequenceSlack[name] or self.arrivalSlack

		createEvent(slack * 1000, self.screenplayName, "finishMove", nil, actorName)
		return
	end

	-- NPCs do not move with no player near, so that time is not counted against the move
	if (AiAgent(pActor):getNumberOfPlayersInRange() == 0) then
		createEvent(1000, self.screenplayName, "watchMove", pActor, args)
		return
	end

	local walked = readData("mensix:walked:" .. actorName) + 1

	if (walked >= self.moveTimeout) then
		printLuaError("MustafarMensixSequence: " .. actorName .. " never reached " .. targetName)
		deleteData("mensix:moving:" .. actorName)
		return
	end

	writeData("mensix:walked:" .. actorName, walked)

	if (walked % self.reissueInterval == 0) then
		self:moveToTarget(pActor, targetName)
	end

	createEvent(1000, self.screenplayName, "watchMove", pActor, args)
end

function MustafarMensixSequence:finishMove(pNil, actorName)
	deleteData("mensix:moving:" .. actorName)
end
