MustafarObiwanCave = ScreenPlay:new {
	planet = "mustafar",
	buildingId = 700003525,
	cellId = 700003526,
	-- NGE places the pedestal at y 0 and the crystal 1.5 above it, but the cave floor mesh is at y -0.248 at (57, 6), so the pedestal
	-- hovered about a quarter metre (2026-12-06 comparison with a recording of the fight). The pedestal is lowered to the mesh height.
	-- The crystal model's own origin is 2.0 m below its geometry (eqp_must_force_crystal_l0.msh y 2.0-2.69) and the altar's arms rise to
	-- 3.47 m, so NGE's +1.5 put it above the arms; the recording shows it inside them, so it now sits at the pedestal's own height.
	pedestalHeight = -0.25,
	crystalPosition = { 57, -0.25, 6 },
	-- NGE interrupts a force attack with one hit of 2000+. 2800 comes from the 2026-12-06 logs: player DPS about 1970 on the boss, about 5 hits
	-- in a 6 s window averaging about 2000-2400, and the sampled hits above 1400 (1444-3196) put about one hit in five above 2800,
	-- which should interrupt roughly half of the windups. Retuned to 2400 after the 2026-12-06 retest: a Jedi (hits 2800-3000) interrupted
	-- 4 of 5 windups while melee (hits 1030-2600) never did, so melee now gets a chance (about one hit in ten of its sample). Tune again after the next test.
	interruptDamage = 2400,
	moodMalevolent = 184, moodExasperated = 49, chatHowl = 45,
	-- NGE gives the player 15 s to interrupt a force attack; shortened to 6 s (matching his fs_dm_5 cadence) after the 2026-12-06 tests.
	windupDelay = 6000,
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

-- Speech from NGE obiwan_event_manager / obiwan_lair_boss (mustafar/obiwan_finale.stf). The delays below are
-- the NGE messageTo delays, re-based on this port's events.
function MustafarObiwanCave:say(who, key)
	local pSpeaker = getSceneObject(readData(self:key(who)))
	local pOwner = getSceneObject(readData(self:key("owner")))
	if (pSpeaker == nil or pOwner == nil) then return end
	-- NGE faces the speaker to the player before the lines (faceTo in obiwan_event_manager), so both stand turned to them.
	SceneObject(pSpeaker):faceObject(pOwner, true)
	local message = LuaStringIdChatParameter("@mustafar/obiwan_finale:" .. key)
	message:setTT(CreatureObject(pOwner):getFirstName())
	-- NGE lightsCameraAction: the dark Jedi howls with the malevolent mood, switching to exasperated at "nooo" (chat/mood_types.iff
	-- and chat/spatial_chat_types.iff 1-based row ids). Obi-Wan speaks with no mood. Explicit ids also stop the random spawn mood
	-- Core3 gives some NPCs from showing in the chat.
	local mood, chatType = 0, 0
	if (who == "boss") then
		if (key == "som_dark_jedi_nooo") then writeData(self:key("bossExasperated"), 1) end
		mood = readData(self:key("bossExasperated")) == 1 and self.moodExasperated or self.moodMalevolent
		chatType = self.chatHowl
	end
	spatialMoodChat(pSpeaker, message:_getObject(), mood, chatType)
end

function MustafarObiwanCave:sayLater(pBuilding, delay, who, key)
	createEvent(delay, "MustafarObiwanCave", "speak", pBuilding,
		readData(self:key("epoch")) .. "|" .. who .. "|" .. key)
end

function MustafarObiwanCave:speak(pBuilding, args)
	local epoch, who, key = string.match(args, "^(%d+)|(%a+)|([%w_]+)$")
	if (pBuilding == nil or tonumber(epoch) ~= readData(self:key("epoch")) or readData(self:key("owner")) == 0) then return end
	self:say(who, key)
end

-- NGE spawns the minions at the entry (9.4, -3.5) and runs them to a random point 1-4 m from (55, 6). From the entry the engine path
-- stalled at the antechamber corner, so (2026-12-06, from a recording of the fight, where they appear at the dark Jedi's hold
-- position and run in) they now start 1.5-3 m from his hold position (33, 4.7) and run to that home point. The floor mesh gives every
-- point of both discs a clear straight line to the other.
function MustafarObiwanCave:minionSpawnPosition()
	local angle = math.rad(getRandomNumber(0, 359))
	local radius = getRandomNumber(150, 300) / 100
	return 33 + radius * math.cos(angle), 4.7 + radius * math.sin(angle)
end

function MustafarObiwanCave:minionRoomPosition()
	local angle = math.rad(getRandomNumber(0, 359))
	local radius = getRandomNumber(1, 4)
	return 55 + radius * math.cos(angle), 6 + radius * math.sin(angle)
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
		"wave", "waveReady", "windup", "attack", "crystalUsed", "tauntToken", "praiseToken", "choiceToken", "fightTick", "bossExasperated" }) do
		deleteData(self:key(name))
	end
	for index = 1, 5 do
		deleteData(self:key("minion" .. index))
		deleteData(self:key("minionDead" .. index))
	end
end

function MustafarObiwanCave:initialize(pBuilding)
	local pPedestal = spawnSceneObject(self.planet, "object/tangible/quest/som_kenobi_final_crystal_pedestal.iff",
		57, self.pedestalHeight, 6, self.cellId, math.rad(-90))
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

-- Testing diagnostics (2026-12-06): Vartonis was reported as engaging but dealing no damage and using no abilities.
-- Every 5 s of the fight, log both sides' health pools, the boss state, and the last interrupt/force attack result.
function MustafarObiwanCave:logFight()
	local tick = readData(self:key("fightTick")) + 1
	writeData(self:key("fightTick"), tick)
	if (tick % 5 ~= 0) then return end
	local pBoss, pOwner = getSceneObject(readData(self:key("boss"))), self:ownerInside()
	if (pBoss == nil or pOwner == nil) then return end
	-- CreatureObject(p) wrappers are shared, so read each object's values before wrapping the next one.
	local function pools(p)
		local c = CreatureObject(p)
		return c:getHAM(0) .. "/" .. c:getHAM(3) .. "/" .. c:getHAM(6)
	end
	local bossWeapon = CreatureObject(pBoss):getWeaponType()
	local bossPools, bossCombat, bossPvp = pools(pBoss), tostring(CreatureObject(pBoss):isInCombat()), CreatureObject(pBoss):getPvpStatusBitmask()
	printLuaError("MustafarObiwanCave fight: phase " .. readData(self:key("phase")) .. " boss HAM " .. bossPools
		.. " weaponType " .. bossWeapon .. " inCombat " .. bossCombat .. " pvp " .. bossPvp .. "; player HAM " .. pools(pOwner)
		.. "; force attack token " .. readData(self:key("windup")) .. " queued " .. readData(self:key("attack")))
end

function MustafarObiwanCave:watch(pBuilding)
	if (pBuilding == nil) then return end
	local phase = readData(self:key("phase"))
	if (phase == 0 and MustafarInstances:hasPlayersInside(pBuilding)) then
		self:initialize(pBuilding)
	elseif (phase == 1) then
		local pCell = getSceneObject(self.cellId)
		if (pCell ~= nil) then
			for i = 0, SceneObject(pCell):getContainerObjectsSize() - 1 do
				local pPlayer = SceneObject(pCell):getContainerObject(i)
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
		elseif (phase == 5 or phase == 7) then
			self:logFight()
		end
		if (phase == 5) then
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
	-- Core3 gives about 30% of faction-less NPCs a random mood when they spawn; keep his chat and animation neutral.
	CreatureObject(pObiwan):setMoodString("neutral")
	writeData(self:key("obiwan"), self:remember(pObiwan))
	writeData(self:key("owner"), SceneObject(pPlayer):getObjectID())
	writeData(self:key("phase"), 2)
	self:say("obiwan", "som_obi_crystal_speech1")
	self:sayLater(pBuilding, 5000, "obiwan", "som_obi_crystal_speech2")
	createEvent(11000, "MustafarObiwanCave", "spawnBoss", pBuilding, tostring(readData(self:key("epoch"))))
end

-- NGE obiwan_event_manager choreography, ported for testing (2026-12-06; remove it if movement proves problematic):
--   dark Jedi: moveBossToPostureLoc (run to (53, 5) one second after he spawns, for his crystal speech) and moveBossToHomeLoc
--     (back to (31, 6) after the speech, after the first wave call, after the second wave and before the third);
--   Obi-Wan: posture (53.8, 5.9) just after the boss spawns, out of the way (48, 9) five seconds after each wave call, forward to
--     (53.8, 5.9) for the "be careful" comment after wave 2 and home to (54, 6) five seconds later, and to the crystal-suck point
--     (60.5, 15.7) two seconds after the player takes the crystal. He turns to face the player 6-7 s after each move.
-- Timings are the NGE messageTo delays re-based on this port's events.
MustafarObiwanCave.locations = {
	boss = { posture = { 53, 5 }, home = { 31, 6 } },
	obiwan = { posture = { 53.8, 5.9 }, away = { 48, 9 }, comment = { 53.8, 5.9 }, home = { 54, 6 }, crystal = { 60.5, 15.7 } },
}

function MustafarObiwanCave:moveNpc(pBuilding, args)
	local epoch, who, where = string.match(args, "^(%d+)|(%a+)|(%a+)$")
	local target = self.locations[who] and self.locations[who][where]
	local phase = readData(self:key("phase"))
	if (pBuilding == nil or target == nil or tonumber(epoch) ~= readData(self:key("epoch"))) then return end
	if (who == "boss" and (phase == 4 or phase == 5 or phase == 6 or phase == 7 or phase == 8 or phase == 9)) then return end
	local pNpc = getSceneObject(readData(self:key(who)))
	if (pNpc == nil or CreatureObject(pNpc):isDead() or (who == "boss" and CreatureObject(pNpc):isInCombat())) then return end
	local pCell = getSceneObject(self.cellId)
	if (pCell ~= nil) then
		AiAgent(pNpc):setHomeLocation(target[1], 0, target[2], pCell)
	end
	AiAgent(pNpc):setRunning(true)
	AiAgent(pNpc):setNextPosition(target[1], 0, target[2], self.cellId)
	createEvent(8000, "MustafarObiwanCave", "logNpcPosition", pBuilding, args)
	createEvent(who == "obiwan" and 6500 or 10000, "MustafarObiwanCave", "faceNpc", pBuilding, epoch .. "|" .. who .. "|" .. where)
end

-- NGE obiwanFacePlayer: he turns to the player once he has arrived.
function MustafarObiwanCave:faceNpc(pBuilding, args)
	local epoch, who = string.match(args, "^(%d+)|(%a+)|%a+$")
	local pNpc, pOwner = getSceneObject(readData(self:key(who or "obiwan"))), self:ownerInside()
	if (pNpc ~= nil and who == "boss" and CreatureObject(pNpc):isInCombat()) then return end
	if (pBuilding == nil or pNpc == nil or pOwner == nil or tonumber(epoch) ~= readData(self:key("epoch"))) then return end
	SceneObject(pNpc):faceObject(pOwner, true)
end

-- Testing diagnostic: where each NPC actually ended up after a move order.
function MustafarObiwanCave:logNpcPosition(pBuilding, args)
	local epoch, who, where = string.match(args, "^(%d+)|(%a+)|(%a+)$")
	local pNpc = getSceneObject(readData(self:key(who or "boss")))
	if (pBuilding == nil or pNpc == nil or tonumber(epoch) ~= readData(self:key("epoch"))) then return end
	local target = self.locations[who][where]
	printLuaError("MustafarObiwanCave: " .. who .. " move to " .. where .. " (" .. target[1] .. ", " .. target[2] .. ") ended at ("
		.. SceneObject(pNpc):getPositionX() .. ", " .. SceneObject(pNpc):getPositionY() .. ")")
end

function MustafarObiwanCave:scheduleMove(pBuilding, delay, who, where)
	createEvent(delay, "MustafarObiwanCave", "moveNpc", pBuilding, readData(self:key("epoch")) .. "|" .. who .. "|" .. where)
end

function MustafarObiwanCave:spawnBoss(pBuilding, epoch)
	if (pBuilding == nil or tonumber(epoch) ~= readData(self:key("epoch")) or readData(self:key("phase")) ~= 2) then
		return
	end
	-- NGE spawns the dark Jedi at the entry (9, 0, -3.5) and walks him to the hang-back location; see minionRoomPosition.
	local pBoss = spawnMobile(self.planet, "som_dark_jedi_boss", 0, 33, 0, 4.7, 88, self.cellId)
	if (pBoss == nil) then
		printLuaError("MustafarObiwanCave: failed to spawn dark Jedi; retrying")
		createEvent(10000, "MustafarObiwanCave", "spawnBoss", pBuilding, epoch)
		return
	end
	CreatureObject(pBoss):setMoodString("neutral")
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
	self:scheduleMove(pBuilding, 1000, "boss", "posture")
	self:scheduleMove(pBuilding, 2000, "obiwan", "posture")
	self:scheduleMove(pBuilding, 50000, "boss", "home")
	self:sayLater(pBuilding, 26000, "boss", "som_dark_jedi_crystal_speech1")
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
		self:say("boss", "som_dark_jedi_attack_minions_" .. wave)
		self:scheduleMove(pBuilding, 5000, "obiwan", "away")
	end
	local allSpawned = true
	for index, name in ipairs(self.waves[wave]) do
		if (readData(self:key("minion" .. index)) == 0 and readData(self:key("minionDead" .. index)) == 0) then
			local x, y = self:minionSpawnPosition()
			local pMinion = spawnMobile(self.planet, name, 0, x, 0, y, 0, self.cellId)
			if (pMinion == nil) then
				allSpawned = false
				printLuaError("MustafarObiwanCave: failed to spawn minion " .. name .. "; retrying")
			else
				local homeX, homeY = self:minionRoomPosition()
				local pCell = getSceneObject(self.cellId)
				if (pCell ~= nil) then
					AiAgent(pMinion):setHomeLocation(homeX, 0, homeY, pCell)
				end
				-- Aggressive minions engaged the player from the spawn point instead of running: hold their aggression
				-- (no pvp flags, as the dark Jedi is held) until they have run to their home point; engageMinion restores it.
				local id = self:remember(pMinion)
				writeData(id .. ":obiPvp", CreatureObject(pMinion):getPvpStatusBitmask())
				writeStringData(id .. ":obiHome", homeX .. "|" .. homeY)
				CreatureObject(pMinion):setPvpStatusBitmask(0)
				local pOwnerNow = self:ownerInside()
				if (pOwnerNow ~= nil) then SceneObject(pMinion):faceObject(pOwnerNow, true) end
				AiAgent(pMinion):setRunning(true)
				AiAgent(pMinion):setNextPosition(homeX, 0, homeY, self.cellId)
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
		-- Testing diagnostic: where the minion got to before it was released.
		printLuaError("MustafarObiwanCave: minion " .. id .. " released at (" .. SceneObject(pMinion):getPositionX() .. ", "
			.. SceneObject(pMinion):getPositionY() .. ") for home " .. readStringData(id .. ":obiHome"))
		CreatureObject(pMinion):setPvpStatusBitmask(readData(id .. ":obiPvp"))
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
		self:sayLater(pBuilding, 8000, "boss", "som_dark_jedi_cannot_defeat_me")
		self:sayLater(pBuilding, 11000, "obiwan", "som_obi_be_careful")
		self:scheduleMove(pBuilding, 18000, "boss", "home")
		createEvent(14000, "MustafarObiwanCave", "spawnWave", pBuilding, epoch .. "|2")
	elseif (wave == 2) then
		self:sayLater(pBuilding, 8000, "boss", "som_dark_jedi_destroy_you_myself")
		self:sayLater(pBuilding, 13000, "obiwan", "som_obi_be_careful2")
		self:scheduleMove(pBuilding, 9000, "obiwan", "comment")
		self:scheduleMove(pBuilding, 18000, "obiwan", "home")
		self:sayLater(pBuilding, 25000, "boss", "som_dark_jedi_snap_you_half")
		createEvent(31000, "MustafarObiwanCave", "startFight", pBuilding, epoch .. "|1")
	else
		self:sayLater(pBuilding, 8000, "boss", "som_dark_jedi_nooo")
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
		SceneObject(pOwner):playEffect("clienteffect/mustafar/som_force_crystal_buff.cef", "")
		createObserver(PLAYERKILLED, "MustafarObiwanCave", "onOwnerBuffCleanup", pOwner)
		createObserver(LOGGEDOUT, "MustafarObiwanCave", "onOwnerBuffCleanup", pOwner)
		createObserver(ZONESWITCHED, "MustafarObiwanCave", "onOwnerBuffCleanup", pOwner)
	end
	CreatureObject(pBoss):setPvpStatusBitmask(readData(self:key("bossPvp")))
	AiAgent(pBoss):setScriptNonlethalDamage(round == 1)
	AiAgent(pBoss):setScriptDamageImmune(false)
	AiAgent(pBoss):addDefender(pOwner)
	AiAgent(pBoss):setFollowObject(pOwner)
	-- Make sure the saber is drawn (the equip step of the AI tree did not always run for a script-started fight).
	AiAgent(pBoss):equipPrimaryWeapon()
	writeData(self:key("phase"), round == 1 and 5 or 7)
	createEvent(getRandomNumber(10, 20) * 1000, "MustafarObiwanCave", "windup", pBuilding, tostring(epoch))
	local token = readData(self:key("tauntToken")) + 1
	writeData(self:key("tauntToken"), token)
	writeData(self:key("praiseToken"), token)
	createEvent(getRandomNumber(10, 30) * 1000, "MustafarObiwanCave", "taunt", pBuilding, epoch .. "|" .. token)
	createEvent(getRandomNumber(15, 30) * 1000, "MustafarObiwanCave", "praise", pBuilding, epoch .. "|" .. token)
end

-- NGE obiwan_lair_boss randomTaunter / randomPraiser: while the dark Jedi fights, he taunts every 10-30 s (with a
-- laugh half the time) and Obi-Wan encourages every 15-30 s.
function MustafarObiwanCave:fighting(epoch, token, tokenKey)
	local phase = readData(self:key("phase"))
	return tonumber(epoch) == readData(self:key("epoch")) and tonumber(token) == readData(self:key(tokenKey))
		and (phase == 5 or phase == 7)
end

function MustafarObiwanCave:taunt(pBuilding, args)
	local epoch, token = string.match(args, "^(%d+)|(%d+)$")
	if (pBuilding == nil or not self:fighting(epoch, token, "tauntToken")) then return end
	local pOwner = self:ownerInside()
	if (pOwner ~= nil and getRandomNumber(1, 10) > 5) then
		SceneObject(pOwner):playEffect("clienteffect/mustafar/som_dark_jedi_laugh.cef", "")
	end
	self:say("boss", "som_dark_jedi_you_die_" .. getRandomNumber(1, 15))
	createEvent(getRandomNumber(10, 30) * 1000, "MustafarObiwanCave", "taunt", pBuilding, args)
end

function MustafarObiwanCave:praise(pBuilding, args)
	local epoch, token = string.match(args, "^(%d+)|(%d+)$")
	if (pBuilding == nil or not self:fighting(epoch, token, "praiseToken")) then return end
	self:say("obiwan", "som_obiwan_sayings_" .. getRandomNumber(1, 10))
	createEvent(getRandomNumber(15, 30) * 1000, "MustafarObiwanCave", "praise", pBuilding, args)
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
	-- A bleed or disease still ticking on him pulled him back into combat while he was holding position.
	CreatureObject(pBoss):clearDots()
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
	CreatureObject(pBoss):clearDots()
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
	self:scheduleMove(pBuilding, 1000, "boss", "home")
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
	-- NGE jedi_special_9's fs_buff_def_1_6 (Shien stance: expertise_stance flag + private_taunt_bonus 20, no other effect) has no
	-- NPC-usable Core3 equivalent (Force buffs need a player object), so only its visual is reproduced, at the start of each windup.
	SceneObject(pBoss):playEffect("clienteffect/pl_force_resist_poison_self.cef", "")
	CreatureObject(pBoss):doAnimation(self.forceAttacks[attack][3])
	self:say("obiwan", "som_obi_lookout_special")
	createEvent(self.windupDelay, "MustafarObiwanCave", "executeForceAttack", pBuilding, epoch .. "|" .. token)
end

function MustafarObiwanCave:onBossDamaged(pBoss, pAttacker, damage)
	if (damage ~= nil and damage > 1000) then
		printLuaError("MustafarObiwanCave: boss hit " .. damage)
	end
	if (pBoss ~= nil and damage ~= nil and damage > self.interruptDamage) then
		local token = readData(self:key("windup"))
		if (readData(self:key("attack")) ~= 0 and token > 0) then
			local id = SceneObject(pBoss):getObjectID()
			if (readStringData(id .. ":obiInterrupted") ~= tostring(token)) then
				printLuaError("MustafarObiwanCave: force attack interrupted by a hit of " .. damage)
				writeStringData(id .. ":obiInterrupted", tostring(token))
				self:say("obiwan", "som_obi_block_special")
			end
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
		local amount = getRandomNumber(attack[1], attack[2])
		CreatureObject(pOwner):inflictDamage(pBoss, 0, amount, 1)
		printLuaError("MustafarObiwanCave: force attack " .. attack[3] .. " landed for " .. amount)
	else
		printLuaError("MustafarObiwanCave: force attack " .. attack[3] .. " was interrupted")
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
	-- NGE intermission 5 and obiRepeatsDestroyCrystal (the NGE choice opens about 10 s after the death; here it is immediate).
	self:say("obiwan", "som_obi_won_congrats")
	self:sayLater(pBuilding, 3000, "obiwan", "som_obi_destroy_crystal")
	local token = readData(self:key("choiceToken")) + 1
	writeData(self:key("choiceToken"), token)
	createEvent(getRandomNumber(20, 40) * 1000 + 3000, "MustafarObiwanCave", "repeatDestroyCrystal", pBuilding,
		readData(self:key("epoch")) .. "|" .. token)
end

function MustafarObiwanCave:repeatDestroyCrystal(pBuilding, args)
	local epoch, token = string.match(args, "^(%d+)|(%d+)$")
	if (pBuilding == nil or tonumber(epoch) ~= readData(self:key("epoch")) or tonumber(token) ~= readData(self:key("choiceToken"))
		or readData(self:key("phase")) ~= 8) then return end
	self:say("obiwan", "som_obi_destroy_crystal_short")
	createEvent(getRandomNumber(20, 40) * 1000, "MustafarObiwanCave", "repeatDestroyCrystal", pBuilding, args)
end

function MustafarObiwanCave:completeChoice(pBuilding, args)
	local epoch, playerId, crystalId, choice = string.match(args, "^(%d+)|(%d+)|(%d+)|(%d+)$")
	epoch, playerId, crystalId, choice = tonumber(epoch), tonumber(playerId), tonumber(crystalId), tonumber(choice)
	-- Testing diagnostics (2026-12-06): every early exit is logged so a stuck finale can be traced.
	local reason
	if (pBuilding == nil) then
		reason = "no building"
	elseif (epoch ~= readData(self:key("epoch"))) then
		reason = "stale epoch " .. tostring(epoch) .. " vs " .. readData(self:key("epoch"))
	elseif (readData(self:key("phase")) ~= 8) then
		reason = "phase is " .. readData(self:key("phase")) .. ", expected 8"
	elseif (playerId ~= readData(self:key("owner"))) then
		reason = "player " .. tostring(playerId) .. " is not owner " .. readData(self:key("owner"))
	elseif (crystalId ~= readData(self:key("crystal"))) then
		reason = "crystal " .. tostring(crystalId) .. " is not " .. readData(self:key("crystal"))
	elseif (choice ~= 20 and choice ~= 21) then
		reason = "bad choice " .. tostring(choice)
	end
	if (reason ~= nil) then
		printLuaError("MustafarObiwanCave:completeChoice rejected: " .. reason)
		return
	end
	local pPlayer, pCrystal = self:ownerInside(), getSceneObject(crystalId)
	if (pPlayer == nil) then
		reason = "owner is not inside the cave cell"
	elseif (pCrystal == nil) then
		reason = "crystal object not found"
	elseif (CreatureObject(pPlayer):isDead() or CreatureObject(pPlayer):isIncapacitated()) then
		reason = "owner is dead or incapacitated"
	elseif (not SceneObject(pPlayer):isInRangeWithObject(pCrystal, 8)) then
		reason = "owner is more than 8 m from the crystal"
	end
	if (reason ~= nil) then
		printLuaError("MustafarObiwanCave:completeChoice rejected: " .. reason)
		if (pPlayer ~= nil) then
			CreatureObject(pPlayer):sendSystemMessage("The crystal does not respond: " .. reason .. ".")
		end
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
	-- Ground effects: the crystal is destroyed on the next line and would take an attached effect with it.
	local pos = self.crystalPosition
	playClientEffectLoc(pCrystal, choice == 20 and "clienteffect/mustafar/som_force_crystal_destruction.cef"
		or "clienteffect/pl_force_healing.cef", self.planet, pos[1], pos[2] + 1.5, pos[3], self.cellId)
	SceneObject(pCrystal):destroyObjectFromWorld()
	deleteData(self:key("crystal"))
	CreatureObject(pPlayer):sendSystemMessage("Your crystal reward has been placed in your inventory.")
	-- NGE obiCongratulatesPlayer / obiScoldsPlayer + playerGetsCrystal + obiLeaves (reward and timing compressed).
	if (choice == 20) then
		self:say("obiwan", "som_obi_congratulates_player")
		self:sayLater(pBuilding, 5000, "obiwan", "som_obi_may_force_you")
	else
		self:say("obiwan", "som_obi_disappointed_cont")
		self:scheduleMove(pBuilding, 2000, "obiwan", "crystal")
		self:sayLater(pBuilding, 5000, "obiwan", "som_obi_take_now")
		self:sayLater(pBuilding, 20000, "obiwan", "som_obi_may_force_you")
	end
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
				.. SceneObject(pCrystal):getObjectID() .. "|" .. string.format("%d", selectedID))
		end
	elseif (selectedID == 20 or selectedID == 21) then
		printLuaError("MustafarObiwanCrystalMenuComponent: selection " .. tostring(selectedID) .. " rejected; phase "
			.. readData(cave:key("phase")) .. ", owner " .. readData(cave:key("owner")))
	end
	return 0
end

MustafarInstances.resetHandlers["obiwan_crystal_cave"] = function(_, pBuilding)
	MustafarObiwanCave:reset(pBuilding)
end
