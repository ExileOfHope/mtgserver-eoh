JediTrials = ScreenPlay:new {
	padawanTrialsEnabled = true,
	knightTrialsEnabled = true,

	-- Object ID's of the various force shrines.
	forceShrineIds = {
		corellia = { 7345554, 7345568, 7345533, 7345540, 7345561 },
		dantooine = { 6045480, 6045501, 6045522, 6045494, 6045508 },
		dathomir = { 7325403, 7325410, 7325417, 7325424, 7325438 },
		endor = { 7255422, 7255429, 7255436, 7255443, 7255457 },
		lok = { 6625591, 6625598, 6625605, 6625619, 6625626 },
		naboo = { 7525395, 7525400, 7525447, 7525454 },
		rori = { 6885431, 6885438, 6885445, 6885452, 6885459 },
		talus = { 6535834, 6535841, 6535869, 6535891 },
		tatooine = { 5996497, 5996504, 5996539, 5996546, 5996560 },
		yavin4 = { 6845418, 6845425, 7665623, 7665630 }
	},

	shrinePlanets = { "corellia", "dantooine", "dathomir", "endor", "lok", "naboo", "rori", "talus", "tatooine", "yavin4" },

	COUNCIL_LIGHT = 1,
	COUNCIL_DARK = 2,

	-- Force Synergy IV grants Force Recovery (the regen meditation); the Meditative Discipline trial reward grants
	-- Force Meditate (the visions).
	ENHANCER_MEDITATION = { skill = "force_discipline_enhancements_synergy_04", ability = "forceRecovery" },
	VISION_MEDITATION = { skill = "force_trial_meditative_discipline", ability = "forceMeditate" },

	-- Ranks above Padawan: the rank number passed to jediRankPrereqsMet, the title skill the trial grants,
	-- and the screenplay data namespace that records the trial.
	RANKS = {
		knight = { key = "knight", rank = 3, title = "force_title_jedi_rank_03", data = "KnightTrials", name = "Jedi Knight" },
		guardian = { key = "guardian", rank = 4, title = "force_title_jedi_rank_04", data = "GuardianTrials", name = "Jedi Guardian" },
		master = { key = "master", rank = 5, title = "force_title_jedi_master", data = "MasterTrials", name = "Jedi Master" },
	},
	RANK_ORDER = { "knight", "guardian", "master" },

	-- 5th-generation saber schematics come only from the hidden trial skills.
	GEN5_SABERS = {
		{ skill = "force_trial_saber_onehand_gen5", schematic = "object/draft_schematic/weapon/lightsaber/lightsaber_one_hand_gen5.iff" },
		{ skill = "force_trial_saber_twohand_gen5", schematic = "object/draft_schematic/weapon/lightsaber/lightsaber_two_hand_gen5.iff" },
		{ skill = "force_trial_saber_polearm_gen5", schematic = "object/draft_schematic/weapon/lightsaber/lightsaber_polearm_gen5.iff" },
	},
}

function JediTrials:isPadawanTrialsReady(pPlayer)
	return pPlayer ~= nil and (CreatureObject(pPlayer):hasScreenPlayState(32, "VillageJediProgression") or CreatureObject(pPlayer):hasScreenPlayState(4, "JediShrineProgression"))
end

function JediTrials:hasCompletedPadawanTasks(pPlayer)
	return pPlayer ~= nil and (CreatureObject(pPlayer):hasSkill("force_title_jedi_rank_02") or (tonumber(readScreenPlayData(pPlayer, "PadawanTrials", "trialsCompleted")) or 0) >= #padawanTrialQuests)
end

function JediTrials:isEligibleForPadawanTrials(pPlayer)
	if (pPlayer == nil or not self.padawanTrialsEnabled) then
		return false
	end

	return self:isPadawanTrialsReady(pPlayer) and not CreatureObject(pPlayer):hasSkill("force_title_jedi_rank_02") and tonumber(readScreenPlayData(pPlayer, "PadawanTrials", "completedTrials")) ~= 1
end

function JediTrials:isOnPadawanTrials(pPlayer)
	if (pPlayer == nil) then
		return false
	end

	return tonumber(readScreenPlayData(pPlayer, "PadawanTrials", "startedTrials")) == 1 and tonumber(readScreenPlayData(pPlayer, "PadawanTrials", "completedTrials")) ~= 1
end

function JediTrials:isEligibleForKnightTrials(pPlayer)
	if (pPlayer == nil or not self.knightTrialsEnabled) then
		return false
	end

	if (CreatureObject(pPlayer):hasSkill("force_rank_light_novice") or CreatureObject(pPlayer):hasSkill("force_rank_dark_novice")) or tonumber(readScreenPlayData(pPlayer, "KnightTrials", "completedTrials")) == 1 then
		return false
	end

	return CreatureObject(pPlayer):jediRankPrereqsMet(3, "")
end

function JediTrials:hasCompletedRankTrial(pPlayer, rankKey)
	local rankData = self.RANKS[rankKey]

	return pPlayer ~= nil and rankData ~= nil and tonumber(readScreenPlayData(pPlayer, rankData.data, "completedTrials")) == 1
end

-- Highest rank title held: "master", "guardian", "knight" or nil.
function JediTrials:getHeldRankKey(pPlayer)
	if (pPlayer == nil) then
		return nil
	end

	for i = #self.RANK_ORDER, 1, -1 do
		local rankKey = self.RANK_ORDER[i]

		if (CreatureObject(pPlayer):hasSkill(self.RANKS[rankKey].title)) then
			return rankKey
		end
	end

	return nil
end

-- Guardian and Master need the previous rank's title and trial, their own point gate, and not to have done the trial yet.
function JediTrials:isEligibleForRankTrial(pPlayer, rankKey)
	if (pPlayer == nil) then
		return false
	end

	if (rankKey == "knight") then
		return self:isEligibleForKnightTrials(pPlayer)
	end

	local rankData = self.RANKS[rankKey]

	if (rankData == nil) then
		return false
	end

	local previousKey = self.RANK_ORDER[rankData.rank - 3]
	local player = CreatureObject(pPlayer)

	if (not player:hasSkill(self.RANKS[previousKey].title) or not self:hasCompletedRankTrial(pPlayer, previousKey)) then
		return false
	end

	if (player:hasSkill(rankData.title) or self:hasCompletedRankTrial(pPlayer, rankKey)) then
		return false
	end

	return player:jediRankPrereqsMet(rankData.rank, "")
end

-- No grandfathering: Guardian and Master titles held without their completed trial are removed (Master first,
-- because it requires the Guardian title).
function JediTrials:revokeUntrialedTitles(pPlayer)
	local guardianEarned = self:hasCompletedRankTrial(pPlayer, "guardian")
	local keep = { master = guardianEarned and self:hasCompletedRankTrial(pPlayer, "master"), guardian = guardianEarned }

	for _, rankKey in ipairs({ "master", "guardian" }) do
		local rankData = self.RANKS[rankKey]

		if (CreatureObject(pPlayer):hasSkill(rankData.title) and not keep[rankKey]) then
			CreatureObject(pPlayer):surrenderSkill(rankData.title)
			CreatureObject(pPlayer):sendSystemMessage("Your " .. rankData.name .. " title has been removed. Complete the " .. rankData.name .. " trial to earn it.")
		end
	end
end

-- Schematic lists persist, and login only adds to them, so gen-5 schematics granted before the trial skills existed
-- (the old craftSaberAll group) stay until removed. removeRewardedSchematic rebuilds the whole list from the
-- player's skills, so one call clears every stale entry.
function JediTrials:removeStaleSaberSchematics(pPlayer)
	local pGhost = CreatureObject(pPlayer):getPlayerObject()

	if (pGhost == nil) then
		return
	end

	for _, saber in ipairs(self.GEN5_SABERS) do
		if (PlayerObject(pGhost):hasSchematic(saber.schematic) and not CreatureObject(pPlayer):hasSkill(saber.skill)) then
			PlayerObject(pGhost):removeRewardedSchematic(saber.schematic, true)
		end
	end
end

-- Ability lists persist, and login doesn't rebuild them, so characters made before the Force Meditate split still
-- hold Force Meditate from Force Synergy IV. Force Meditate leaves a player without the trial reward only once Force
-- Recovery is held: until the server's skills.iff grants forceRecovery, addAbility does nothing, and the Enhancer
-- keeps Force Meditate. That keeps their regen only on a binary from before the split: the split binary triples regen
-- only in Force Recovery, so it must start with the skills.iff that grants it.
function JediTrials:resyncMeditationAbilities(pPlayer)
	local pGhost = CreatureObject(pPlayer):getPlayerObject()

	if (pGhost == nil) then
		return
	end

	local enhancer = self.ENHANCER_MEDITATION
	local vision = self.VISION_MEDITATION
	local isEnhancer = CreatureObject(pPlayer):hasSkill(enhancer.skill)

	if (isEnhancer and not PlayerObject(pGhost):hasAbility(enhancer.ability)) then
		PlayerObject(pGhost):addAbility(enhancer.ability)
	end

	if (CreatureObject(pPlayer):hasSkill(vision.skill)) then
		if (not PlayerObject(pGhost):hasAbility(vision.ability)) then
			PlayerObject(pGhost):addAbility(vision.ability)
		end
	elseif (PlayerObject(pGhost):hasAbility(vision.ability) and (not isEnhancer or PlayerObject(pGhost):hasAbility(enhancer.ability))) then
		PlayerObject(pGhost):removeAbility(vision.ability)
	end
end

function JediTrials:isOnKnightTrials(pPlayer)
	if (pPlayer == nil) then
		return false
	end

	return tonumber(readScreenPlayData(pPlayer, "KnightTrials", "startedTrials")) == 1 and tonumber(readScreenPlayData(pPlayer, "KnightTrials", "completedTrials")) ~= 1
end

function JediTrials:onPlayerLoggedIn(pPlayer)
	self:revokeUntrialedTitles(pPlayer)
	self:removeStaleSaberSchematics(pPlayer)
	self:resyncMeditationAbilities(pPlayer)

	if (CreatureObject(pPlayer):hasSkill("force_title_jedi_rank_02") and tonumber(readScreenPlayData(pPlayer, "PadawanTrials", "completedTrials")) ~= 1) then
		writeScreenPlayData(pPlayer, "PadawanTrials", "completedTrials", 1)
	end

	if (CreatureObject(pPlayer):hasSkill("force_title_jedi_rank_03") and tonumber(readScreenPlayData(pPlayer, "KnightTrials", "completedTrials")) ~= 1) then
		writeScreenPlayData(pPlayer, "KnightTrials", "completedTrials", 1)
	end
	if (CreatureObject(pPlayer):hasSkill("force_title_jedi_rank_03")) then
		local ghost = CreatureObject(pPlayer):getPlayerObject()
		if (ghost ~= nil) then
			local council = PlayerObject(ghost):getFrsCouncil()
			if ((council == self.COUNCIL_LIGHT and not CreatureObject(pPlayer):hasSkill("force_rank_light_novice")) or (council == self.COUNCIL_DARK and not CreatureObject(pPlayer):hasSkill("force_rank_dark_novice")) or (council ~= self.COUNCIL_LIGHT and council ~= self.COUNCIL_DARK)) then
				printLuaError("JediTrials: Knight has inconsistent FRS council or rank skill: " .. SceneObject(pPlayer):getObjectID())
			end
		end
	end

	if (self:isOnPadawanTrials(pPlayer)) then
		PadawanTrials:onPlayerLoggedIn(pPlayer)
	end

	RankTrials:migrateLegacyKnight(pPlayer)
	RankTrials:onPlayerLoggedIn(pPlayer)
end

function JediTrials:droppedSkillDuringTrials(pPlayer, pSkill)
	if (pPlayer == nil) then
		return 1
	end

	if (pSkill == nil) then
		return 0
	end

	local droppedSkill = LuaSkill(pSkill)
	local skillName = droppedSkill:getName()

	if (self:isOnPadawanTrials(pPlayer) and not self:isEligibleForPadawanTrials(pPlayer)) then
		local sui = SuiMessageBox.new("JediTrials", "emptyCallback")
		sui.setTitle("@jedi_trials:padawan_trials_title")
		sui.setPrompt("@jedi_trials:padawan_trials_no_longer_eligible")
		sui.setOkButtonText("@jedi_trials:button_close")
		sui.sendTo(pPlayer)
	elseif (self:isOnKnightTrials(pPlayer) and not self:isEligibleForKnightTrials(pPlayer)) then
		local sui = SuiMessageBox.new("JediTrials", "emptyCallback")
		sui.setTitle("@jedi_trials:knight_trials_title")
		sui.setPrompt("@jedi_trials:knight_trials_no_longer_eligible")
		sui.setOkButtonText("@jedi_trials:button_close")
		sui.sendTo(pPlayer)
	end

	return 0
end

function JediTrials:unlockJediPadawan(pPlayer, dontSendSui)
	if (pPlayer == nil) then
		return
	end

	local pGhost = CreatureObject(pPlayer):getPlayerObject()

	if (pGhost == nil) then
		return
	end

	if (CreatureObject(pPlayer):hasSkill("force_title_jedi_rank_02")) then
		return
	end
	if (not self:hasCompletedPadawanTasks(pPlayer)) then
		printLuaError("JediTrials:unlockJediPadawan called before all trials were completed for " .. SceneObject(pPlayer):getObjectID())
		CreatureObject(pPlayer):sendSystemMessage("Complete all Padawan trials before seeking Mellichae.")
		return
	end
	if (not CreatureObject(pPlayer):hasScreenPlayState(32, "VillageJediProgression")) then
		JediShrineProgression:startOutro(pPlayer)
		return
	end

	if (not self:awardPadawanRankOne(pPlayer)) then
		return
	end

	if (not CreatureObject(pPlayer):hasSkill("force_title_jedi_rank_02")) then
		awardSkill(pPlayer, "force_title_jedi_rank_02")
	end
	if (not CreatureObject(pPlayer):hasSkill("force_title_jedi_rank_02")) then
		printLuaError("JediTrials:unlockJediPadawan failed to award rank 2 for " .. SceneObject(pPlayer):getObjectID())
		CreatureObject(pPlayer):sendSystemMessage("Your Padawan rank could not be awarded. Please contact a CSR.")
		return
	end

	writeScreenPlayData(pPlayer, "PadawanTrials", "completedTrials", 1)

	CreatureObject(pPlayer):playEffect("clienteffect/trap_electric_01.cef", "")
	CreatureObject(pPlayer):playMusicMessage("sound/music_become_jedi.snd")

	PlayerObject(pGhost):setJediState(2)

	if (dontSendSui == nil or dontSendSui == false) then
		local sui = SuiMessageBox.new("JediTrials", "emptyCallback") -- No callback
		sui.setTitle("@jedi_trials:padawan_trials_title")
		sui.setPrompt("@jedi_trials:padawan_trials_completed")
		sui.sendTo(pPlayer)
	end

	local pInventory = SceneObject(pPlayer):getSlottedObject("inventory")

	if (pInventory == nil or SceneObject(pInventory):isContainerFullRecursive()) then
		CreatureObject(pPlayer):sendSystemMessage("@jedi_spam:inventory_full_jedi_robe")
	else
		local pInventory = CreatureObject(pPlayer):getSlottedObject("inventory")
		local pItem = giveItem(pInventory, "object/tangible/wearables/robe/robe_jedi_padawan.iff", -1)
	end

	sendMail("system", "@jedi_spam:welcome_subject", "@jedi_spam:welcome_body", CreatureObject(pPlayer):getFirstName())
end

function JediTrials:awardPadawanRankOne(pPlayer)
	if (not CreatureObject(pPlayer):hasSkill("force_title_jedi_rank_01")) then
		local key = SceneObject(pPlayer):getObjectID() .. ":padawanTrialRankAward"
		writeData(key, 1)
		local success, awardError = pcall(awardSkill, pPlayer, "force_title_jedi_rank_01")
		deleteData(key)
		if (not success) then
			error(awardError)
		end
	end

	if (not CreatureObject(pPlayer):hasSkill("force_title_jedi_rank_01")) then
		printLuaError("JediTrials:awardPadawanRankOne failed for " .. SceneObject(pPlayer):getObjectID())
		CreatureObject(pPlayer):sendSystemMessage("Your Jedi trial skill could not be awarded. Please contact a CSR.")
		return false
	end

	return true
end

-- Awards a rank's title at the end of its trial. completedTrials is written before the award, because
-- canLearnSkill only lets the Guardian and Master titles be learned once their trial is complete; a failed award
-- removes it again so the shrine can retry.
function JediTrials:unlockRank(pPlayer, rankKey)
	local rankData = self.RANKS[rankKey]

	if (pPlayer == nil or rankData == nil) then
		return false
	end

	local pGhost = CreatureObject(pPlayer):getPlayerObject()

	if (pGhost == nil) then
		return false
	end

	local knightUnlock = nil

	if (rankKey == "knight") then
		knightUnlock = self:getKnightUnlock(self:getJediCouncil(pPlayer))

		if (knightUnlock == nil) then
			printLuaError("Invalid council type in JediTrials:unlockRank")
			return false
		end
	end

	if (not self:awardRankTitle(pPlayer, rankData)) then
		return false
	end

	if (rankKey == "knight") then
		self:finishKnightUnlock(pPlayer, pGhost, knightUnlock)
	else
		self:finishRankUnlock(pPlayer, rankData)
	end

	return true
end

function JediTrials:awardRankTitle(pPlayer, rankData)
	writeScreenPlayData(pPlayer, rankData.data, "completedTrials", 1)

	local success, awardError = true, nil

	if (not CreatureObject(pPlayer):hasSkill(rankData.title)) then
		success, awardError = pcall(awardSkill, pPlayer, rankData.title)
	end

	if (CreatureObject(pPlayer):hasSkill(rankData.title)) then
		return true
	end

	deleteScreenPlayData(pPlayer, rankData.data, "completedTrials")

	local reason = ""

	if (not success) then
		reason = ": " .. tostring(awardError)
	end

	printLuaError("JediTrials:unlockRank failed to award " .. rankData.title .. " for " .. SceneObject(pPlayer):getObjectID() .. reason)
	CreatureObject(pPlayer):sendSystemMessage("Your " .. rankData.name .. " rank could not be awarded. Please contact a CSR.")

	return false
end

function JediTrials:getKnightUnlock(councilType)
	if (councilType == self.COUNCIL_LIGHT) then
		return {
			robe = "object/tangible/wearables/robe/robe_jedi_light_s01.iff",
			music = "sound/music_become_light_jedi.snd",
			text = "@jedi_trials:knight_trials_completed_light",
			enclaveLoc = { -5575, 4905, "yavin4" },
			enclaveName = "Light Jedi Enclave",
			jediState = 4,
			faction = FACTIONREBEL,
		}
	elseif (councilType == self.COUNCIL_DARK) then
		return {
			robe = "object/tangible/wearables/robe/robe_jedi_dark_s01.iff",
			music = "sound/music_become_dark_jedi.snd",
			text = "@jedi_trials:knight_trials_completed_dark",
			enclaveLoc = { 5079, 305, "yavin4" },
			enclaveName = "Dark Jedi Enclave",
			jediState = 8,
			faction = FACTIONIMPERIAL,
		}
	end

	return nil
end

function JediTrials:finishKnightUnlock(pPlayer, pGhost, unlock)
	CreatureObject(pPlayer):playMusicMessage(unlock.music)
	playClientEffectLoc(pPlayer, "clienteffect/trap_electric_01.cef", CreatureObject(pPlayer):getZoneName(), CreatureObject(pPlayer):getPositionX(), CreatureObject(pPlayer):getPositionZ(), CreatureObject(pPlayer):getPositionY(), CreatureObject(pPlayer):getParentID())

	PlayerObject(pGhost):addWaypoint(unlock.enclaveLoc[3], unlock.enclaveName, "", unlock.enclaveLoc[1], 0, unlock.enclaveLoc[2], WAYPOINT_YELLOW, true, true, 0)
	PlayerObject(pGhost):setJediState(unlock.jediState)
	PlayerObject(pGhost):setFrsCouncil(self:getJediCouncil(pPlayer))
	PlayerObject(pGhost):setFrsRank(0)
	CreatureObject(pPlayer):setFactionStatus(2) -- Overt
	CreatureObject(pPlayer):setFaction(unlock.faction)

	local sui = SuiMessageBox.new("JediTrials", "emptyCallback") -- No callback
	sui.setTitle("@jedi_trials:knight_trials_title")
	sui.setPrompt(unlock.text)
	sui.sendTo(pPlayer)

	local pInventory = SceneObject(pPlayer):getSlottedObject("inventory")

	if (pInventory == nil or SceneObject(pInventory):isContainerFullRecursive()) then
		CreatureObject(pPlayer):sendSystemMessage("@jedi_spam:inventory_full_jedi_robe")
	else
		giveItem(pInventory, unlock.robe, -1)
	end
end

-- Guardian and Master: the title's robes come from the shrine's recovery list, which follows the held rank.
function JediTrials:finishRankUnlock(pPlayer, rankData)
	if (self:getJediCouncil(pPlayer) == self.COUNCIL_LIGHT) then
		CreatureObject(pPlayer):playMusicMessage("sound/music_become_light_jedi.snd")
	else
		CreatureObject(pPlayer):playMusicMessage("sound/music_become_dark_jedi.snd")
	end

	playClientEffectLoc(pPlayer, "clienteffect/trap_electric_01.cef", CreatureObject(pPlayer):getZoneName(), CreatureObject(pPlayer):getPositionX(), CreatureObject(pPlayer):getPositionZ(), CreatureObject(pPlayer):getPositionY(), CreatureObject(pPlayer):getParentID())

	local sui = SuiMessageBox.new("JediTrials", "emptyCallback") -- No callback
	sui.setTitle(RankTrials.TEXT[rankData.key].title)
	sui.setPrompt("You have completed the trials of the " .. rankData.name .. ".")
	sui.sendTo(pPlayer)

	ForceShrineMenuComponent:recoverRobe(pPlayer)
end

-- GM tools re-run the Knight unlock to restore a Knight's council, faction and enclave waypoint.
function JediTrials:unlockJediKnight(pPlayer)
	return self:unlockRank(pPlayer, "knight")
end

function JediTrials:emptyCallback(pPlayer)
-- Do nothing.
end

function JediTrials:createClosestShrineWaypoint(pPlayer)
	local playerID = SceneObject(pPlayer):getObjectID()
	local shrineID = readData(playerID .. ":jediShrineWaypointID")

	local pShrine = getSceneObject(shrineID)

	if (pShrine ~= nil) then
		SceneObject(pShrine):destroyObjectFromWorld()
	end

	deleteData(playerID .. ":jediShrineWaypointID")

	pShrine = self:getNearestForceShrine(pPlayer)

	if (pShrine == nil) then
		return
	end

	self:createShrineWaypoint(pPlayer, pShrine)
end

function JediTrials:createShrineWaypoint(pPlayer, pShrine)
	local pGhost = CreatureObject(pPlayer):getPlayerObject()

	if (pGhost ~= nil) then
		local zoneName = SceneObject(pShrine):getZoneName()
		local waypointID = PlayerObject(pGhost):addWaypoint(zoneName, zoneName:gsub("^%l", string.upper) .. " Force Shrine", "", SceneObject(pShrine):getWorldPositionX(), 0, SceneObject(pShrine):getWorldPositionY(), WAYPOINT_YELLOW, true, true, 0)
		writeData(SceneObject(pPlayer):getObjectID() .. ":jediShrineWaypointID", waypointID)
	end
end

function JediTrials:getRandomDifferentShrinePlanet(pPlayer)
	local shrinePlanet = self.shrinePlanets[getRandomNumber(1, #self.shrinePlanets)]
	local playerPlanet = SceneObject(pPlayer):getZoneName()
	local attempts = 0

	while (shrinePlanet == playerPlanet or not isZoneEnabled(shrinePlanet)) and attempts <= 50 do
		shrinePlanet = self.shrinePlanets[getRandomNumber(1, #self.shrinePlanets)]
		attempts = attempts + 1
	end

	if (attempts >= 50) then
		printLuaError("JediTrials:getRandomDifferentShrinePlanet failed to grab random shrine planet after 50 attempts.")
		return nil
	end

	return shrinePlanet
end

function JediTrials:getRandomShrineOnPlanet(planet)
	local shrineList = self.forceShrineIds[planet]
	if (shrineList == nil or #shrineList == 0) then
		printLuaError("JediTrials:getRandomShrineOnPlanet received an invalid planet.")
		return nil
	end
	local shrineID = shrineList[getRandomNumber(1, #shrineList)]
	local pShrine = getSceneObject(shrineID)
	local attempts = 0

	while pShrine == nil and attempts <= 50 do
		shrineID = shrineList[getRandomNumber(1, #shrineList)]
		pShrine = getSceneObject(shrineID)
		attempts = attempts + 1
	end

	if (attempts >= 50) then
		printLuaError("JediTrials:getRandomShrineOnPlanet failed to grab random shrine after 50 attempts.")
		return nil
	end

	return pShrine
end

function JediTrials:getNearestForceShrine(pPlayer)
	if (pPlayer == nil) then
		return nil
	end

	local planet = SceneObject(pPlayer):getZoneName()
	local onValidPlanet = false

	for i = 1, #self.shrinePlanets, 1 do
		if (self.shrinePlanets[i] == planet) then
			onValidPlanet = true
		end
	end

	if (not onValidPlanet) then
		planet = "naboo"
	end

	local pClosestShrine = nil
	local lastDist = 128000 -- Initialize as anything higher than a SWG zone.

	for i = 1, #self.forceShrineIds[planet], 1 do
		local shrineID = self.forceShrineIds[planet][i]
		local pShrine = getSceneObject(shrineID)

		if (pShrine ~= nil) then
			local curDist = SceneObject(pPlayer):getDistanceTo(pShrine)

			if (lastDist > curDist) then
				lastDist = curDist
				pClosestShrine = pShrine
			end
		end
	end

	return pClosestShrine
end

function JediTrials:setStartedTrials(pPlayer)
	if (self:isEligibleForPadawanTrials(pPlayer)) then
		writeScreenPlayData(pPlayer, "PadawanTrials", "startedTrials", 1)
	elseif (self:isEligibleForKnightTrials(pPlayer)) then
		writeScreenPlayData(pPlayer, "KnightTrials", "startedTrials", 1)
	end
end

function JediTrials:getTrialStateName(pPlayer, number)
	if (number == 0) then
		return nil
	elseif (self:isOnPadawanTrials(pPlayer)) then
		return "JediTrial:" .. padawanTrialQuests[number].trialName
	else
		printLuaError("JediTrials:getTrialStateName, player " .. SceneObject(pPlayer):getCustomObjectName() .. " is not currently on padawan trials (trial " .. number .. " sent)")
		return nil
	end
end

function JediTrials:setTrialPlanetAndCity(pPlayer, planet, city)
	writeScreenPlayData(pPlayer, "JediTrials", "trialLocPlanet", planet)
	writeScreenPlayData(pPlayer, "JediTrials", "trialLocCity", city)
end

function JediTrials:getTrialPlanetAndCity(pPlayer)
	local planet = readScreenPlayData(pPlayer, "JediTrials", "trialLocPlanet")
	local city = readScreenPlayData(pPlayer, "JediTrials", "trialLocCity")

	return { planet, city }
end

function JediTrials:setTrialLocation(pPlayer, x, z, y)
	writeScreenPlayData(pPlayer, "JediTrials", "trialLocX", x)
	writeScreenPlayData(pPlayer, "JediTrials", "trialLocZ", z)
	writeScreenPlayData(pPlayer, "JediTrials", "trialLocY", y)
end

function JediTrials:getTrialLocation(pPlayer)
	local locX = tonumber(readScreenPlayData(pPlayer, "JediTrials", "trialLocX"))
	local locZ = tonumber(readScreenPlayData(pPlayer, "JediTrials", "trialLocZ"))
	local locY = tonumber(readScreenPlayData(pPlayer, "JediTrials", "trialLocY"))

	if (locX == nil or locX == 0 or locY == nil or locY == 0) then
		return nil
	end

	return { locX, locZ, locY }
end

function JediTrials:hasTrialArea(pPlayer)
	local locData = self:getTrialLocation(pPlayer)

	if (locData == nil) then
		return false
	end

	local playerID = SceneObject(pPlayer):getObjectID()

	local areaID = readData(playerID .. ":mainLocSpawnAreaID")
	local pArea = getSceneObject(areaID)

	if (pArea == nil) then
		areaID = readData(playerID .. ":destroyAreaID")
		pArea = getSceneObject(areaID)
	end

	if (pArea == nil) then
		areaID = readData(playerID .. ":targetLocSpawnAreaID")
		pArea = getSceneObject(areaID)
	end

	return pArea ~= nil
end

function JediTrials:setCurrentTrial(pPlayer, num)
	writeScreenPlayData(pPlayer, "JediTrials", "currentTrial", num)
end

function JediTrials:getCurrentTrial(pPlayer)
	return tonumber(readScreenPlayData(pPlayer, "JediTrials", "currentTrial"))
end

function JediTrials:setJediCouncil(pPlayer, num)
	writeScreenPlayData(pPlayer, "JediTrials", "JediCouncil", num)
end

function JediTrials:getJediCouncil(pPlayer)
	return tonumber(readScreenPlayData(pPlayer, "JediTrials", "JediCouncil"))
end

function JediTrials:setTrialFailureCount(pPlayer, num)
	writeScreenPlayData(pPlayer, "JediTrials", "failureCount", num)
end

function JediTrials:getTrialsCompleted(pPlayer)
	if (self:isOnPadawanTrials(pPlayer)) then
		local completed = tonumber(readScreenPlayData(pPlayer, "PadawanTrials", "trialsCompleted"))

		if (completed == nil) then
			writeScreenPlayData(pPlayer, "PadawanTrials", "trialsCompleted", 0)
			return 0
		else
			return completed
		end
	elseif (self:isOnKnightTrials(pPlayer)) then
		return #RankTrials:getStepsDone(pPlayer, "knight")
	else
		return 0
	end
end

function JediTrials:setTrialsCompleted(pPlayer, num)
	if (self:isOnPadawanTrials(pPlayer)) then
		writeScreenPlayData(pPlayer, "PadawanTrials", "trialsCompleted", num)
	end
end

function JediTrials:resetTrialData(pPlayer, trialType)
	if (trialType == "padawan") then
		deleteScreenPlayData(pPlayer, "PadawanTrials", "trialsCompleted")
		deleteScreenPlayData(pPlayer, "PadawanTrials", "startedTrials")
	elseif (trialType == "knight") then
		deleteScreenPlayData(pPlayer, "KnightTrials", "trialsCompleted")
		deleteScreenPlayData(pPlayer, "KnightTrials", "startedTrials")
		deleteScreenPlayData(pPlayer, "JediTrials", "JediCouncil")
	end

	deleteScreenPlayData(pPlayer, "JediTrials", "currentTrial")
	deleteScreenPlayData(pPlayer, "JediTrials", "failureCount")
end

function JediTrials:getTrialFailureCount(pPlayer)
	return tonumber(readScreenPlayData(pPlayer, "JediTrials", "failureCount"))
end

function JediTrials:getTrialNumByName(pPlayer, name)
	local trialTable

	if (self:isOnPadawanTrials(pPlayer)) then
		trialTable = padawanTrialQuests
	else
		return -1
	end

	for i = 1, #trialTable, 1 do
		if trialTable[i].trialName == name then
			return i
		end
	end

	return -1
end

function JediTrials:completePadawanForTesting(pPlayer)
	writeScreenPlayData(pPlayer, "PadawanTrials", "startedTrials", 1)
	self:setTrialsCompleted(pPlayer, #padawanTrialQuests)
	VillageJediManagerCommon.setJediProgressionScreenPlayState(pPlayer, VILLAGE_JEDI_PROGRESSION_DEFEATED_MELLIACHAE)
	self:unlockJediPadawan(pPlayer, true)
end

function JediTrials:completeKnightForTesting(pPlayer, councilType)
	local stepNames = {}

	for _, step in ipairs(rankTrialQuests.knight) do
		table.insert(stepNames, step.trialName)
	end

	writeScreenPlayData(pPlayer, "KnightTrials", "startedTrials", 1)
	writeScreenPlayData(pPlayer, "KnightTrials", "stepsDone", table.concat(stepNames, ","))
	writeScreenPlayData(pPlayer, "JediTrials", "JediCouncil", councilType)
	self:unlockJediKnight(pPlayer)

	local enclaveLoc

	if (isZoneEnabled("yavin4")) then
		if (councilType == self.COUNCIL_LIGHT) then
			enclaveLoc = { -5575, 0, 4905 }
		else
			enclaveLoc = { 5079, 0, 305 }
		end

		local player = CreatureObject(pPlayer)

		if (player:isRidingMount()) then
			player:dismount()
		end
		SceneObject(pPlayer):switchZone("yavin4", enclaveLoc[1], enclaveLoc[2], enclaveLoc[3], 0)
	end
end
