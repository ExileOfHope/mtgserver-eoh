-- Decrepit Droid Factory trial, ported from the NGE theme_park.dungeon.mustafar_trials.decrepit_droid_factory scripts.
--
-- Route: main hall terminal (hall1) -> code fragments from three data terminals -> code entry (mainroom27) unlocks hall2 ->
-- obscure both scanners, then the trap master (smallroom4) unlocks hall5 -> fire cell access (smallroom11) unlocks
-- smallroom12 -> environmental controller turns the heat off -> kill Colonel OR-5 (mediumroom10) to unlock hall13 ->
-- power core (smallroom20) wakes the Factory Guardian -> its death wins the trial and frees the final security terminal,
-- which unlocks centralroom28 and the end terminal.
--
-- Changes from NGE, agreed with the user (2026-12-08): the code lasts 120 s (NGE 20) and scanners stay obscured for 15 s
-- (NGE 4) so one player can do them; the heat cell burns 5% of maximum Health every 5 s (NGE 2,000) and stops when the
-- environmental controller is used (NGE ignored the flag); smallroom11 stays unlocked because nothing in NGE opens it.
-- The debuffs are mapped to Pre-CU stats in C++ (applyMustafarDecrepitDebuff).
MustafarDecrepitDroidFactory = ScreenPlay:new {
	planet = "mustafar",
	buildingId = 700003549,
	codeLifetime = 120,
	sensorObscureTime = 15,
	trapDuration = 45,
	trapDelay = 2,
	heatFraction = 0.05,
	heatInterval = 5,
	guardianFirstPulse = 4,
	guardianPulseInterval = 60,
	guardianTaintRange = 100,
	useRange = 4,
	-- Balance logging for playtests, as in the Working factory: every hit of at least logMinDamage goes to lua.log, plus a
	-- 5 s summary of damage in and out, the first player's Health and what is still alive. Set damageLog false to stop it.
	damageLog = true,
	logMinDamage = 1,
	-- Rooms locked on reset, and the terminal that opens each. A room whose terminal failed to spawn is left open.
	lockedRooms = {
		{ "mainroom27", "mainHall" },
		{ "hall2", "codeMaster" },
		{ "hall5", "trapMaster" },
		{ "smallroom12", "fireAccess" },
		{ "hall13", nil },
		{ "centralroom28", "finalSecurity" },
	},
	trapCells = { "smallroom4", "smallroom5" },
	trapMobiles = { "decrepit_blastromech", "decrepit_blastromech", "decrepit_battle_droid" },
	colonel = { mobile = "som_decrepit_colonel_or5", cell = "mediumroom10", position = { 63, -38, -50 }, yaw = 90 },
	guardian = { mobile = "som_decrepit_guardian", cell = "mainroom27", position = { 65.7, -24, -1.3 }, yaw = -90 },
	heatCell = "mediumroom10",
	terminals = {
		mainHall = { cell = "hall1", position = { 20.1561, -11.6521, 32.9993 }, yaw = 179.909, template = "access_controller" },
		data1 = { cell = "smallroom26", position = { 87.6575, -11.7154, -35.2566 }, yaw = -89.9544, template = "data_terminal", sequence = 1 },
		data2 = { cell = "smallroom23", position = { 31.9562, -12, 56.6959 }, yaw = -179.909, template = "data_terminal", sequence = 2 },
		data3 = { cell = "smallroom21", position = { 105.696, -12, 31.2636 }, yaw = -91.1002, template = "data_terminal", sequence = 3 },
		codeMaster = { cell = "mainroom27", position = { 88.0126, -11.7154, -14.1607 }, yaw = -89.9543, template = "access_controller" },
		trapMaster = { cell = "smallroom4", position = { 93.0999, -19.6205, -0.983778 }, yaw = 89.3814, template = "access_controller" },
		scanner1 = { cell = "smallroom4", position = { 99, -19.6703, -9.11545 }, yaw = -90.5273, template = "security_scanner", scanner = 1 },
		scanner2 = { cell = "smallroom4", position = { 99, -19.6205, 7.12086 }, yaw = 90.7094, template = "security_scanner", scanner = 2 },
		fireAccess = { cell = "smallroom11", position = { 79.8117, -38, -86.8533 }, yaw = 0, template = "access_controller" },
		environmental = { cell = "smallroom12", position = { 48.0129, -38, -86.9426 }, yaw = 0, template = "environmental_controller" },
		powerCore = { cell = "smallroom20", position = { 7.15079, -24, -1.20436 }, yaw = 90.5273, template = "master_power_core" },
		finalSecurity = { cell = "mainroom27", position = { 69.2167, -23.6592, 3.87901 }, yaw = 117.639, template = "security_controller" },
		endTerminal = { cell = "centralroom28", position = { 63.738, -22.7667, 7.09469 }, yaw = -92.8192, template = "system_controller" },
	},
	countdown = { "ten", "nine", "eight", "seven", "six", "five", "four", "three", "two", "one" },
	stf = "@mustafar/decrepit_droid_factory:",
}

registerScreenPlay("MustafarDecrepitDroidFactory", true)

function MustafarDecrepitDroidFactory:getStateKey(name)
	return "mustafarDecrepitDroidFactory:" .. self.buildingId .. ":" .. name
end

function MustafarDecrepitDroidFactory:epoch()
	return readData(self:getStateKey("instanceEpoch"))
end

function MustafarDecrepitDroidFactory:start()
	if (not isZoneEnabled(self.planet)) then
		return
	end

	local pBuilding = getSceneObject(self.buildingId)

	if (pBuilding == nil or not SceneObject(pBuilding):isBuildingObject()) then
		printLuaError("MustafarDecrepitDroidFactory: missing Decrepit Droid Factory building")
		return
	end

	for key, terminal in pairs(self.terminals) do
		self:setupTerminal(pBuilding, key, terminal)
	end

	self:resetInstance(pBuilding)
	createEvent(self.heatInterval * 1000, "MustafarDecrepitDroidFactory", "heatTick", pBuilding, "")

	if (self.damageLog) then
		createEvent(1000, "MustafarDecrepitDroidFactory", "logTick", pBuilding, "")
	end
end

-- Damage logging -----------------------------------------------------------------------------------------------------

-- Watch an object's damage for the balance log. A flag per object stops duplicate observers when it is watched again.
function MustafarDecrepitDroidFactory:watch(pObject, role)
	if (not self.damageLog or pObject == nil) then return end
	local id = SceneObject(pObject):getObjectID()
	if (readStringData(id .. ":decrepitLogRole") == "") then
		createObserver(DAMAGERECEIVED, "MustafarDecrepitDroidFactory", "onDamageLogged", pObject)
	end
	writeStringData(id .. ":decrepitLogRole", role)
end

function MustafarDecrepitDroidFactory:onDamageLogged(pObject, pAttacker, damage)
	if (not self.damageLog or pObject == nil or damage == nil or damage < self.logMinDamage) then
		return 0
	end
	local target = readStringData(SceneObject(pObject):getObjectID() .. ":decrepitLogRole")
	local attacker = "unknown"
	if (pAttacker ~= nil) then
		attacker = readStringData(SceneObject(pAttacker):getObjectID() .. ":decrepitLogRole")
		if (attacker == "") then attacker = "other" end
	end
	local direction = target == "player" and "In" or "Out"
	writeData(self:getStateKey("log" .. direction), readData(self:getStateKey("log" .. direction)) + damage)
	writeData(self:getStateKey("log" .. direction .. "Hits"), readData(self:getStateKey("log" .. direction .. "Hits")) + 1)
	printLuaError("MustafarDecrepitDroidFactory: hit " .. attacker .. " -> " .. target .. " " .. math.floor(damage))
	return 0
end

-- Every second: watch players that have come in, and every 5 s with traffic log damage out and in, the first player's
-- Health and how many hostile mobiles are alive.
function MustafarDecrepitDroidFactory:logTick(pBuilding)
	if (not self.damageLog or pBuilding == nil) then return end
	createEvent(1000, "MustafarDecrepitDroidFactory", "logTick", pBuilding, "")
	local players, alive, health, maxHealth = 0, 0, 0, 0
	self:forEachObject(pBuilding, nil, function(pObject)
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
	printLuaError("MustafarDecrepitDroidFactory fight: out " .. math.floor(out) .. " (" .. outHits .. " hits, "
		.. math.floor(out / 5) .. "/s) in " .. math.floor(into) .. " (" .. inHits .. " hits, " .. math.floor(into / 5)
		.. "/s) player Health " .. health .. "/" .. maxHealth .. " alive: mobiles " .. alive)
end

function MustafarDecrepitDroidFactory:getCellId(pBuilding, cellName)
	local pCell = BuildingObject(pBuilding):getNamedCell(cellName)

	if (pCell == nil) then
		return 0
	end

	return SceneObject(pCell):getObjectID()
end

function MustafarDecrepitDroidFactory:setupTerminal(pBuilding, key, terminal)
	if (getSceneObject(readData(self:getStateKey(key))) ~= nil) then
		return true
	end

	local cellId = self:getCellId(pBuilding, terminal.cell)

	if (cellId == 0) then
		printLuaError("MustafarDecrepitDroidFactory: missing terminal cell " .. terminal.cell)
		return false
	end

	local position = terminal.position
	local template = "object/tangible/dungeon/mustafar/decrepit_droid_factory/" .. terminal.template .. ".iff"
	local pTerminal = spawnSceneObject(self.planet, template, position[1], position[2], position[3], cellId, math.rad(terminal.yaw))

	if (pTerminal == nil) then
		printLuaError("MustafarDecrepitDroidFactory: failed to spawn " .. key)
		return false
	end

	local id = SceneObject(pTerminal):getObjectID()
	SceneObject(pTerminal):setObjectMenuComponent("MustafarDecrepitTerminalMenuComponent")
	writeStringData(id .. ":decrepitTerminal", key)
	writeData(self:getStateKey(key), id)
	return true
end

function MustafarDecrepitDroidFactory:getTerminal(key)
	return getSceneObject(readData(self:getStateKey(key)))
end

function MustafarDecrepitDroidFactory:setRoomLocked(pBuilding, roomName, locked)
	local pCell = BuildingObject(pBuilding):getNamedCell(roomName)

	if (pCell == nil) then
		printLuaError("MustafarDecrepitDroidFactory: missing cell " .. roomName)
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
	writeData(self:getStateKey("unlocked:" .. roomName), locked and 0 or 1)
	return true
end

function MustafarDecrepitDroidFactory:isUnlocked(roomName)
	return readData(self:getStateKey("unlocked:" .. roomName)) == 1
end

function MustafarDecrepitDroidFactory:unlockRoom(pBuilding, roomName)
	if (self:isUnlocked(roomName)) then
		return false
	end

	if (self:setRoomLocked(pBuilding, roomName, false)) then
		self:broadcast(pBuilding, self.stf .. "access_granted")
		return true
	end

	return false
end

-- Calls callback(pObject) for everything in the given cells (all cells when cellNames is nil).
function MustafarDecrepitDroidFactory:forEachObject(pBuilding, cellNames, callback)
	local cells = {}

	if (cellNames == nil) then
		local building = BuildingObject(pBuilding)
		for i = 1, building:getTotalCellNumber(), 1 do
			local pCell = building:getCell(i)
			if (pCell ~= nil) then cells[#cells + 1] = pCell end
		end
	else
		for _, name in ipairs(cellNames) do
			local pCell = BuildingObject(pBuilding):getNamedCell(name)
			if (pCell ~= nil) then cells[#cells + 1] = pCell end
		end
	end

	for _, pCell in ipairs(cells) do
		for _, id in ipairs(SceneObject(pCell):getContainerObjectIds()) do
			local pObject = getSceneObject(id)
			if (pObject ~= nil) then callback(pObject) end
		end
	end
end

function MustafarDecrepitDroidFactory:getPlayers(pBuilding, cellNames)
	local players = {}

	self:forEachObject(pBuilding, cellNames, function(pObject)
		if (SceneObject(pObject):isPlayerCreature() and not CreatureObject(pObject):isDead()) then
			players[#players + 1] = pObject
		end
	end)

	return players
end

function MustafarDecrepitDroidFactory:broadcast(pBuilding, message)
	self:forEachObject(pBuilding, nil, function(pObject)
		if (SceneObject(pObject):isPlayerCreature()) then
			CreatureObject(pObject):sendSystemMessage(message)
		end
	end)
end

function MustafarDecrepitDroidFactory:flyText(key, text)
	local pTerminal = self:getTerminal(key)

	if (pTerminal ~= nil) then
		SceneObject(pTerminal):showFlyText("mustafar/decrepit_droid_factory", text, 255, 255, 0)
	end
end

function MustafarDecrepitDroidFactory:spawnBoss(pBuilding, data, stateKey)
	local cellId = self:getCellId(pBuilding, data.cell)

	if (cellId == 0) then
		printLuaError("MustafarDecrepitDroidFactory: missing cell " .. data.cell .. " for " .. data.mobile)
		return nil
	end

	local position = data.position
	local pMobile = spawnMobile(self.planet, data.mobile, 0, position[1], position[2], position[3], data.yaw, cellId)

	if (pMobile == nil) then
		printLuaError("MustafarDecrepitDroidFactory: failed to spawn " .. data.mobile)
		return nil
	end

	local id = SceneObject(pMobile):getObjectID()
	writeData(self:getStateKey(stateKey), id)
	writeData(id .. ":decrepitEpoch", self:epoch())
	self:watch(pMobile, data.mobile)
	return pMobile
end

function MustafarDecrepitDroidFactory:isAlive(pMobile)
	return pMobile ~= nil and not CreatureObject(pMobile):isDead()
end

function MustafarDecrepitDroidFactory:destroyTracked(stateKey)
	local id = readData(self:getStateKey(stateKey))
	local pObject = getSceneObject(id)

	deleteData(self:getStateKey(stateKey))

	if (pObject ~= nil) then
		deleteData(id .. ":decrepitEpoch")
		SceneObject(pObject):destroyObjectFromWorld()
	end
end

-- Mobiles from this epoch only: a kill queued before a reset must not open the new run's doors.
function MustafarDecrepitDroidFactory:isCurrent(pMobile)
	return pMobile ~= nil and readData(SceneObject(pMobile):getObjectID() .. ":decrepitEpoch") == self:epoch()
end

-- Code terminals --------------------------------------------------------------------------------------------------------

-- NGE code_terminal_slave: the first read after the code expires makes a new six-digit code.
function MustafarDecrepitDroidFactory:getCode(pBuilding)
	local now = getTimestampMilli()

	if (now < readData(self:getStateKey("codeExpires"))) then
		return readData(self:getStateKey("code"))
	end

	local code = getRandomNumber(100000, 999999)
	local generation = readData(self:getStateKey("codeGeneration")) + 1

	writeData(self:getStateKey("code"), code)
	writeData(self:getStateKey("codeExpires"), now + self.codeLifetime * 1000)
	writeData(self:getStateKey("codeGeneration"), generation)

	for i = 1, #self.countdown do
		createEvent((self.codeLifetime - #self.countdown + i - 1) * 1000, "MustafarDecrepitDroidFactory", "codeCountdown", pBuilding,
			self:epoch() .. "|" .. generation .. "|" .. i)
	end

	return code
end

function MustafarDecrepitDroidFactory:codeCountdown(pBuilding, args)
	local epoch, generation, index = string.match(args, "^(%d+)|(%d+)|(%d+)$")

	if (tonumber(epoch) ~= self:epoch() or tonumber(generation) ~= readData(self:getStateKey("codeGeneration"))
		or self:isUnlocked("hall2")) then
		return
	end

	local text = self.countdown[tonumber(index)]

	for _, key in ipairs({ "codeMaster", "data1", "data2", "data3" }) do
		self:flyText(key, text)
	end
end

function MustafarDecrepitDroidFactory:getCodePortion(code, sequence)
	local digits = string.format("%06d", code)
	local portion = ""

	for i = 1, 6 do
		if (i == sequence * 2 - 1 or i == sequence * 2) then
			portion = portion .. string.sub(digits, i, i)
		else
			portion = portion .. "."
		end
	end

	return portion
end

function MustafarDecrepitDroidFactory:readCodePortion(pBuilding, pPlayer, sequence)
	local code = self:getCode(pBuilding)
	local remaining = math.max(1, math.ceil((readData(self:getStateKey("codeExpires")) - getTimestampMilli()) / 1000))

	-- slave_text_body hard-codes NGE's 10 s, so the body is built here with the real time left.
	local sui = SuiMessageBox.new("MustafarDecrepitDroidFactory", "noCallback")
	sui.setTitle(self.stf .. "slave_text_title")
	sui.setPrompt("This code will automatically reset in " .. remaining .. " seconds.\n\nCode Portion: " .. self:getCodePortion(code, sequence))
	sui.setTargetNetworkId(SceneObject(pPlayer):getObjectID())
	sui.hideCancelButton()
	sui.sendTo(pPlayer)
end

function MustafarDecrepitDroidFactory:noCallback(pPlayer, pSui, eventIndex, args)
end

function MustafarDecrepitDroidFactory:openCodeEntry(pTerminal, pPlayer)
	local sui = SuiInputBox.new("MustafarDecrepitDroidFactory", "codeEntryCallback")
	sui.setTargetNetworkId(SceneObject(pTerminal):getObjectID())
	sui.setForceCloseDistance(16)
	sui.setTitle(self.stf .. "code_entry_title")
	sui.setPrompt(self.stf .. "code_entry_prompt")
	sui.sendTo(pPlayer)
end

function MustafarDecrepitDroidFactory:codeEntryCallback(pPlayer, pSui, eventIndex, args)
	if (pPlayer == nil or eventIndex == 1) then
		return
	end

	local pTerminal = self:getTerminal("codeMaster")
	local pBuilding = getSceneObject(self.buildingId)

	if (pTerminal == nil or pBuilding == nil or self:isUnlocked("hall2")
		or SceneObject(pPlayer):getParentID() ~= SceneObject(pTerminal):getParentID()) then
		return
	end

	if (getTimestampMilli() >= readData(self:getStateKey("codeExpires"))) then
		CreatureObject(pPlayer):sendSystemMessage(self.stf .. "reset_security_code")
	elseif (tonumber(args) ~= readData(self:getStateKey("code"))) then
		CreatureObject(pPlayer):sendSystemMessage(self.stf .. "invalid_code")
	else
		self:unlockRoom(pBuilding, "hall2")
	end
end

-- Trap room -------------------------------------------------------------------------------------------------------------

function MustafarDecrepitDroidFactory:isScannerObscured(index)
	return getTimestampMilli() < readData(self:getStateKey("scannerObscured" .. index))
end

function MustafarDecrepitDroidFactory:obscureScanner(pBuilding, pPlayer, index)
	writeData(self:getStateKey("scannerObscured" .. index), getTimestampMilli() + self.sensorObscureTime * 1000)
	local generation = readData(self:getStateKey("scannerGeneration" .. index)) + 1
	writeData(self:getStateKey("scannerGeneration" .. index), generation)
	CreatureObject(pPlayer):sendSystemMessage(self.stf .. "sensor_obscured")
	createEvent(self.sensorObscureTime * 1000, "MustafarDecrepitDroidFactory", "scannerReset", pBuilding,
		self:epoch() .. "|" .. index .. "|" .. generation)
end

function MustafarDecrepitDroidFactory:scannerReset(pBuilding, args)
	local epoch, index, generation = string.match(args, "^(%d+)|(%d+)|(%d+)$")

	if (tonumber(epoch) == self:epoch() and tonumber(generation) == readData(self:getStateKey("scannerGeneration" .. index))) then
		self:flyText("scanner" .. index, "sensor_reset")
	end
end

-- NGE trap_terminal_master: any scanner still active trips the trap; otherwise hall5 opens.
function MustafarDecrepitDroidFactory:useTrapMaster(pBuilding, pPlayer)
	if (getTimestampMilli() < readData(self:getStateKey("trapUntil"))) then
		CreatureObject(pPlayer):sendSystemMessage(self.stf .. "trap_active")
		return
	end

	if (self:isScannerObscured(1) and self:isScannerObscured(2)) then
		self:unlockRoom(pBuilding, "hall5")
		return
	end

	writeData(self:getStateKey("trapUntil"), getTimestampMilli() + self.trapDuration * 1000)
	self:broadcast(pBuilding, self.stf .. "trap_triggered")
	createEvent(self.trapDelay * 1000, "MustafarDecrepitDroidFactory", "springTrap", pBuilding, tostring(self:epoch()))
end

function MustafarDecrepitDroidFactory:springTrap(pBuilding, args)
	if (tonumber(args) ~= self:epoch()) then
		return
	end

	local players = self:getPlayers(pBuilding, self.trapCells)

	for _, pPlayer in ipairs(players) do
		if (CreatureObject(pPlayer):applyMustafarDecrepitDebuff("biological_suppression")) then
			CreatureObject(pPlayer):sendSystemMessage("A biological suppression field halves your Health, Action and Mind.")
		end
	end

	local pTerminal = self:getTerminal("trapMaster")
	local spawned = {}

	for _, name in ipairs(self.trapMobiles) do
		local pAnchor = players[getRandomNumber(1, math.max(1, #players))] or pTerminal

		if (pAnchor ~= nil) then
			local anchor = SceneObject(pAnchor)
			local pMobile = spawnMobile(self.planet, name, 0, anchor:getPositionX(), anchor:getPositionZ(), anchor:getPositionY(),
				0, anchor:getParentID())

			if (pMobile == nil) then
				printLuaError("MustafarDecrepitDroidFactory: failed to spawn trap droid " .. name)
			else
				spawned[#spawned + 1] = SceneObject(pMobile):getObjectID()
				self:watch(pMobile, "trap_" .. name)

				if (SceneObject(pAnchor):isPlayerCreature()) then
					CreatureObject(pMobile):engageCombat(pAnchor)
				end
			end
		end
	end

	local existing = readStringData(self:getStateKey("trapMobiles"))

	for _, id in ipairs(spawned) do
		existing = existing .. id .. ","
	end

	writeStringData(self:getStateKey("trapMobiles"), existing)
end

-- Heat cell and Colonel OR-5 --------------------------------------------------------------------------------------------

function MustafarDecrepitDroidFactory:spawnColonel(pBuilding)
	local pColonel = self:spawnBoss(pBuilding, self.colonel, "colonel")

	if (pColonel ~= nil) then
		createObserver(OBJECTDESTRUCTION, "MustafarDecrepitDroidFactory", "onColonelKilled", pColonel)
	end
end

function MustafarDecrepitDroidFactory:onColonelKilled(pColonel, pKiller)
	if (self:isCurrent(pColonel)) then
		createEvent(1, "MustafarDecrepitDroidFactory", "colonelDefeated", getSceneObject(self.buildingId), tostring(self:epoch()))
	end

	return 1
end

function MustafarDecrepitDroidFactory:colonelDefeated(pBuilding, args)
	if (pBuilding ~= nil and tonumber(args) == self:epoch()) then
		self:unlockRoom(pBuilding, "hall13")
	end
end

-- NGE fire cell: everyone in mediumroom10 burns while the heat is on and OR-5 lives.
function MustafarDecrepitDroidFactory:heatTick(pBuilding)
	if (pBuilding == nil) then
		return
	end

	createEvent(self.heatInterval * 1000, "MustafarDecrepitDroidFactory", "heatTick", pBuilding, "")

	local pColonel = getSceneObject(readData(self:getStateKey("colonel")))

	if (readData(self:getStateKey("heatOff")) == 1 or not self:isAlive(pColonel)) then
		return
	end

	for _, pPlayer in ipairs(self:getPlayers(pBuilding, { self.heatCell })) do
		local damage = math.floor(CreatureObject(pPlayer):getMaxHAM(0) * self.heatFraction)
		CreatureObject(pPlayer):inflictDamage(pColonel, 0, damage, 1)
	end
end

-- Factory Guardian ------------------------------------------------------------------------------------------------------

function MustafarDecrepitDroidFactory:spawnGuardian(pBuilding)
	local pGuardian = self:spawnBoss(pBuilding, self.guardian, "guardian")

	if (pGuardian == nil) then
		return false
	end

	createObserver(STARTCOMBAT, "MustafarDecrepitDroidFactory", "onGuardianCombat", pGuardian)
	createObserver(OBJECTDESTRUCTION, "MustafarDecrepitDroidFactory", "onGuardianKilled", pGuardian)
	return true
end

function MustafarDecrepitDroidFactory:onGuardianCombat(pGuardian, pArg)
	if (not self:isCurrent(pGuardian) or readData(self:getStateKey("guardianPulsing")) == 1) then
		return 0
	end

	writeData(self:getStateKey("guardianPulsing"), 1)
	createEvent(self.guardianFirstPulse * 1000, "MustafarDecrepitDroidFactory", "guardianPulse", getSceneObject(self.buildingId),
		tostring(self:epoch()))
	return 0
end

-- NGE guardian combat loop: hunted on its target, taint on every player within 100 m.
function MustafarDecrepitDroidFactory:guardianPulse(pBuilding, args)
	if (pBuilding == nil or tonumber(args) ~= self:epoch()) then
		return
	end

	local pGuardian = getSceneObject(readData(self:getStateKey("guardian")))

	if (not self:isAlive(pGuardian) or not CreatureObject(pGuardian):isInCombat()) then
		deleteData(self:getStateKey("guardianPulsing"))
		return
	end

	local pTarget = CreatureObject(pGuardian):getMainDefender()

	if (pTarget ~= nil and SceneObject(pTarget):isPlayerCreature()
		and CreatureObject(pTarget):applyMustafarDecrepitDebuff("hunted")) then
		CreatureObject(pTarget):sendSystemMessage("The Factory Guardian has marked you as hunted.")
	end

	for _, pPlayer in ipairs(self:getPlayers(pBuilding, nil)) do
		if (CreatureObject(pPlayer):isInRangeWithObject(pGuardian, self.guardianTaintRange)
			and CreatureObject(pPlayer):applyMustafarDecrepitDebuff("guardian_taint")) then
			CreatureObject(pPlayer):sendSystemMessage("The Factory Guardian's taint weakens your defenses.")
		end
	end

	createEvent(self.guardianPulseInterval * 1000, "MustafarDecrepitDroidFactory", "guardianPulse", pBuilding, args)
end

function MustafarDecrepitDroidFactory:onGuardianKilled(pGuardian, pKiller)
	if (self:isCurrent(pGuardian)) then
		createEvent(1, "MustafarDecrepitDroidFactory", "guardianDefeated", getSceneObject(self.buildingId), tostring(self:epoch()))
	end

	return 1
end

function MustafarDecrepitDroidFactory:guardianDefeated(pBuilding, args)
	if (pBuilding == nil or tonumber(args) ~= self:epoch()) then
		return
	end

	writeData(self:getStateKey("guardianDefeated"), 1)
	deleteData(self:getStateKey("guardianPulsing"))
	self:win(pBuilding)
end

function MustafarDecrepitDroidFactory:win(pBuilding)
	if (readData(self:getStateKey("won")) == 1) then
		return
	end

	writeData(self:getStateKey("won"), 1)
	self:broadcast(pBuilding, self.stf .. "factory_active")
	MustafarInstances:awardBadgeToPlayersInside(pBuilding, MustafarInstances.badges.victory_ddf)
end

function MustafarDecrepitDroidFactory:exitConfirmCallback(pPlayer, pSui, eventIndex, args)
	if (pPlayer == nil or eventIndex == 1) then
		return
	end

	local pTerminal = self:getTerminal("endTerminal")

	if (pTerminal ~= nil and SceneObject(pPlayer):getParentID() == SceneObject(pTerminal):getParentID()) then
		MustafarInstances:exitInstance(pPlayer, "decrepit_droid_factory")
	end
end

-- Terminal use ----------------------------------------------------------------------------------------------------------

-- Returns the radial label for a terminal, or nil for none.
function MustafarDecrepitDroidFactory:getMenuLabel(key)
	local terminal = self.terminals[key]

	if (terminal == nil) then
		return nil
	elseif (key == "mainHall") then
		return self:isUnlocked("mainroom27") and "decrepit_not_locked" or "decrepit_open_main_hall"
	elseif (terminal.sequence ~= nil) then
		return "get_access_snip"
	elseif (key == "codeMaster") then
		return self:isUnlocked("hall2") and "decrepit_not_locked" or "enter_second_floor_code"
	elseif (key == "trapMaster") then
		return self:isUnlocked("hall5") and "decrepit_not_locked" or "open_third_floor"
	elseif (terminal.scanner ~= nil) then
		return self:isScannerObscured(terminal.scanner) and "sensor_obscured" or "sensor_obscure"
	elseif (key == "fireAccess") then
		return self:isUnlocked("smallroom12") and "environmental_granted" or "access_environmental"
	elseif (key == "environmental") then
		return readData(self:getStateKey("heatOff")) == 1 and "heat_effect_disabled" or "disable_heat_effect"
	elseif (key == "powerCore") then
		return readData(self:getStateKey("guardianSpawned")) == 1 and "core_active" or "activate_core"
	elseif (key == "finalSecurity") then
		if (self:isUnlocked("centralroom28")) then
			return "decrepit_not_locked"
		end
		return readData(self:getStateKey("guardianDefeated")) == 1 and "disable_guardian_lock" or "guardian_lock_on"
	elseif (key == "endTerminal") then
		return readData(self:getStateKey("won")) == 1 and "decrepit_exit" or "activate_factory"
	end

	return nil
end

function MustafarDecrepitDroidFactory:useTerminal(key, pTerminal, pPlayer)
	local pBuilding = getSceneObject(self.buildingId)
	local terminal = self.terminals[key]
	local player = CreatureObject(pPlayer)

	if (pBuilding == nil or terminal == nil) then
		return
	end

	if (key == "mainHall") then
		if (not self:unlockRoom(pBuilding, "mainroom27")) then
			player:sendSystemMessage(self.stf .. "decrepit_not_locked")
		end
	elseif (terminal.sequence ~= nil) then
		self:readCodePortion(pBuilding, pPlayer, terminal.sequence)
	elseif (key == "codeMaster") then
		if (self:isUnlocked("hall2")) then
			player:sendSystemMessage(self.stf .. "decrepit_not_locked")
		else
			self:openCodeEntry(pTerminal, pPlayer)
		end
	elseif (key == "trapMaster") then
		if (self:isUnlocked("hall5")) then
			player:sendSystemMessage(self.stf .. "decrepit_not_locked")
		else
			self:useTrapMaster(pBuilding, pPlayer)
		end
	elseif (terminal.scanner ~= nil) then
		if (self:isScannerObscured(terminal.scanner)) then
			player:sendSystemMessage(self.stf .. "sensor_obscured")
		else
			self:obscureScanner(pBuilding, pPlayer, terminal.scanner)
		end
	elseif (key == "fireAccess") then
		if (self:isUnlocked("smallroom12")) then
			player:sendSystemMessage(self.stf .. "environmental_granted")
		elseif (self:setRoomLocked(pBuilding, "smallroom12", false)) then
			self:broadcast(pBuilding, self.stf .. "environmental_granted")
		end
	elseif (key == "environmental") then
		if (readData(self:getStateKey("heatOff")) ~= 1) then
			writeData(self:getStateKey("heatOff"), 1)
		end
		player:sendSystemMessage(self.stf .. "heat_effect_disabled")
	elseif (key == "powerCore") then
		if (readData(self:getStateKey("guardianSpawned")) ~= 1 and self:spawnGuardian(pBuilding)) then
			writeData(self:getStateKey("guardianSpawned"), 1)
			self:broadcast(pBuilding, self.stf .. "guardian_spawned")
		end
		player:sendSystemMessage(self.stf .. "core_active")
	elseif (key == "finalSecurity") then
		if (self:isUnlocked("centralroom28")) then
			player:sendSystemMessage(self.stf .. "decrepit_not_locked")
		elseif (readData(self:getStateKey("guardianDefeated")) ~= 1) then
			player:sendSystemMessage(self.stf .. "guardian_lock_on")
		else
			self:unlockRoom(pBuilding, "centralroom28")
		end
	elseif (key == "endTerminal") then
		if (readData(self:getStateKey("won")) ~= 1) then
			self:win(pBuilding)
		else
			local sui = SuiMessageBox.new("MustafarDecrepitDroidFactory", "exitConfirmCallback")
			sui.setTitle(self.stf .. "decrepit_exit")
			sui.setPrompt(self.stf .. "decrepit_exit_confirm")
			sui.setTargetNetworkId(SceneObject(pTerminal):getObjectID())
			sui.setForceCloseDistance(16)
			sui.sendTo(pPlayer)
		end
	end
end

-- Reset -----------------------------------------------------------------------------------------------------------------

function MustafarDecrepitDroidFactory:resetInstance(pBuilding)
	if (pBuilding == nil) then
		return
	end

	writeData(self:getStateKey("instanceEpoch"), self:epoch() + 1)

	for _, room in ipairs(self.lockedRooms) do
		local roomName, key = room[1], room[2]
		local locked = key == nil or self:getTerminal(key) ~= nil

		if (not locked) then
			printLuaError("MustafarDecrepitDroidFactory: missing " .. key .. "; leaving " .. roomName .. " unlocked")
		end

		self:setRoomLocked(pBuilding, roomName, locked)
	end

	for _, key in ipairs({ "code", "codeExpires", "scannerObscured1", "scannerObscured2", "trapUntil", "heatOff",
		"guardianSpawned", "guardianDefeated", "guardianPulsing", "won" }) do
		deleteData(self:getStateKey(key))
	end

	for id in string.gmatch(readStringData(self:getStateKey("trapMobiles")), "(%d+),") do
		local pMobile = getSceneObject(tonumber(id))
		if (pMobile ~= nil) then
			SceneObject(pMobile):destroyObjectFromWorld()
		end
	end

	deleteStringData(self:getStateKey("trapMobiles"))
	self:destroyTracked("guardian")
	self:destroyTracked("colonel")
	self:spawnColonel(pBuilding)
end

MustafarInstances.resetHandlers["decrepit_droid_factory"] = function(instanceScreenplay, pBuilding)
	MustafarDecrepitDroidFactory:resetInstance(pBuilding)
end

MustafarDecrepitTerminalMenuComponent = {}

function MustafarDecrepitTerminalMenuComponent:fillObjectMenuResponse(pTerminal, pMenuResponse, pPlayer)
	local factory = MustafarDecrepitDroidFactory
	local label = factory:getMenuLabel(readStringData(SceneObject(pTerminal):getObjectID() .. ":decrepitTerminal"))

	if (label ~= nil) then
		LuaObjectMenuResponse(pMenuResponse):addRadialMenuItem(20, 3, factory.stf .. label)
	end
end

function MustafarDecrepitTerminalMenuComponent:handleObjectMenuSelect(pTerminal, pPlayer, selectedID)
	local factory = MustafarDecrepitDroidFactory

	if (pTerminal == nil or pPlayer == nil or selectedID ~= 20
		or SceneObject(pPlayer):getParentID() ~= SceneObject(pTerminal):getParentID()
		or not CreatureObject(pPlayer):isInRangeWithObject(pTerminal, factory.useRange)) then
		return 0
	end

	local key = readStringData(SceneObject(pTerminal):getObjectID() .. ":decrepitTerminal")

	if (key == "" or readData(factory:getStateKey(key)) ~= SceneObject(pTerminal):getObjectID()) then
		return 0
	end

	factory:useTerminal(key, pTerminal, pPlayer)
	return 0
end
