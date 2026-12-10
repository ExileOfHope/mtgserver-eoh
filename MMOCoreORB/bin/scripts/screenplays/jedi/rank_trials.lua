-- One runner for the Knight, Guardian and Master trials. Each rank's steps are listed, in order, in
-- rankTrialQuests (trialData.lua). Progress is kept by step name in the rank's data namespace
-- (JediTrials.RANKS[rank].data):
--   startedTrials   1 once the trial has been offered
--   currentStep     the step in progress; it keeps the name of the last finished step while the next one waits
--                   (for example on a wrong-faction warning); empty until the player begins at their shrine
--   stepsDone       comma list of finished step names
--   completedTrials 1 once the title has been awarded
-- Hunts keep their count in the shared JediTrials huntTarget / huntTargetCount / huntTargetGoal keys.
--
-- Journal: each rank is a journal quest (quest/jedi_trial_<rank>, tables and strings in mtg_precu_balance.tre); a
-- step's journalTask is its row, and a council variant may name its own row. The quest opens when the trial is
-- offered, each step's row opens when the step begins and is ticked off when it is done, and the title completes the
-- quest. Losing the trial removes the quest.
--
-- Arc contract: the step screenplay named by step.arc exposes :startStep(pPlayer, step) and :cleanup(pPlayer), and
-- calls RankTrials:completeStep(pPlayer, step.trialName) when the player finishes the step.
RankTrials = ScreenPlay:new {
	ARC_TYPES = { [TRIAL_COLLECT] = true, [TRIAL_RETRIEVE] = true, [TRIAL_ARC] = true, [TRIAL_HUNT_CHAIN] = true, [TRIAL_DUEL] = true },

	-- crc32_mpeg2 of "quest/jedi_trial_<rank>" (misc/quest_crc_string_table.iff).
	QUEST_CRC = { knight = 1315315226, guardian = 59186578, master = 73945860 },

	TEXT = {
		knight = {
			title = "@jedi_trials:knight_trials_title",
			startQuery = "@jedi_trials:knight_trials_start_query",
			removed = "@jedi_trials:knight_trials_being_removed",
		},
		guardian = {
			title = "Trials of the Jedi Guardian",
			startQuery = "Do you wish to begin the trials of the Jedi Guardian?",
			removed = "You no longer meet the requirements of the Jedi Guardian, and your progress in its trials has been removed.",
		},
		master = {
			title = "Trials of the Jedi Master",
			startQuery = "Do you wish to begin the trials of the Jedi Master?",
			removed = "You no longer meet the requirements of the Jedi Master, and your progress in its trials has been removed.",
		},
	},
}

local function getText(id)
	if (string.sub(id, 1, 1) == "@") then
		return getStringId(id)
	end

	return id
end

function RankTrials:getDataName(rankKey)
	return JediTrials.RANKS[rankKey].data
end

local function getGhost(pPlayer)
	local pGhost = CreatureObject(pPlayer):getPlayerObject()

	if (pGhost == nil) then
		return nil
	end

	return PlayerObject(pGhost)
end

-- Shows the rank's journal quest when it isn't showing: a fresh quest (activateJournalQuest also opens row 0, which
-- is closed again) with the steps already done ticked off, so a restarted trial or progress from before the journal
-- shows correctly.
function RankTrials:openJournal(pPlayer, rankKey, notify)
	local ghost = getGhost(pPlayer)
	local crc = self.QUEST_CRC[rankKey]

	if (ghost == nil or crc == nil or ghost:isJournalQuestActive(crc)) then
		return
	end

	ghost:clearJournalQuest(crc, false)
	ghost:activateJournalQuest(crc, notify == true)
	ghost:clearJournalQuestTask(crc, 0, false)

	for _, step in ipairs(rankTrialQuests[rankKey]) do
		local task = self:resolveStep(pPlayer, step).journalTask

		if (task ~= nil and self:isStepDone(pPlayer, rankKey, step.trialName)) then
			ghost:activateJournalQuestTask(crc, task, false)
			ghost:completeJournalQuestTask(crc, task, false)
		end
	end
end

-- Opens (done false) or ticks off (done true) a resolved step's journal row.
function RankTrials:updateJournalTask(pPlayer, rankKey, step, done, notify)
	self:openJournal(pPlayer, rankKey, notify)

	local ghost = getGhost(pPlayer)

	if (ghost == nil or step.journalTask == nil) then
		return
	end

	local crc = self.QUEST_CRC[rankKey]

	if (done) then
		-- A row completes only while open.
		ghost:activateJournalQuestTask(crc, step.journalTask, false)
		ghost:completeJournalQuestTask(crc, step.journalTask, notify == true)
	else
		ghost:activateJournalQuestTask(crc, step.journalTask, notify == true)
	end
end

-- The rank whose trial the player has started and not completed, lowest first.
function RankTrials:getActiveRankKey(pPlayer)
	if (pPlayer == nil) then
		return nil
	end

	for _, rankKey in ipairs(JediTrials.RANK_ORDER) do
		local dataName = self:getDataName(rankKey)

		if (tonumber(readScreenPlayData(pPlayer, dataName, "startedTrials")) == 1 and tonumber(readScreenPlayData(pPlayer, dataName, "completedTrials")) ~= 1) then
			return rankKey
		end
	end

	return nil
end

function RankTrials:getNameList(pPlayer, rankKey, key)
	local names = readScreenPlayData(pPlayer, self:getDataName(rankKey), key)

	if (names == nil or names == "") then
		return {}
	end

	return HelperFuncs:splitString(names, ",")
end

function RankTrials:addToNameList(pPlayer, rankKey, key, trialName)
	local names = self:getNameList(pPlayer, rankKey, key)

	if (not HelperFuncs:tableContainsValue(names, trialName)) then
		table.insert(names, trialName)
		writeScreenPlayData(pPlayer, self:getDataName(rankKey), key, table.concat(names, ","))
	end
end

function RankTrials:getStepsDone(pPlayer, rankKey)
	return self:getNameList(pPlayer, rankKey, "stepsDone")
end

function RankTrials:isStepDone(pPlayer, rankKey, trialName)
	return HelperFuncs:tableContainsValue(self:getStepsDone(pPlayer, rankKey), trialName)
end

function RankTrials:markStepDone(pPlayer, rankKey, trialName)
	self:addToNameList(pPlayer, rankKey, "stepsDone", trialName)
end

function RankTrials:findRankOfStep(trialName)
	for _, rankKey in ipairs(JediTrials.RANK_ORDER) do
		if (self:findStep(rankKey, trialName) ~= nil) then
			return rankKey
		end
	end

	return nil
end

function RankTrials:findStep(rankKey, trialName)
	for _, step in ipairs(rankTrialQuests[rankKey] or {}) do
		if (step.trialName == trialName) then
			return step
		end
	end

	return nil
end

-- A copy of the step with the council's light or dark fields laid over it.
function RankTrials:resolveStep(pPlayer, step)
	local resolved = {}

	for key, value in pairs(step) do
		if (key ~= "light" and key ~= "dark") then
			resolved[key] = value
		end
	end

	local councilType = JediTrials:getJediCouncil(pPlayer)
	local variant = nil

	if (councilType == JediTrials.COUNCIL_LIGHT) then
		variant = step.light
	elseif (councilType == JediTrials.COUNCIL_DARK) then
		variant = step.dark
	end

	for key, value in pairs(variant or {}) do
		resolved[key] = value
	end

	return resolved
end

-- The step in progress, resolved for the player's council, and the rank it belongs to.
function RankTrials:getCurrentStep(pPlayer)
	local rankKey = self:getActiveRankKey(pPlayer)

	if (rankKey == nil) then
		return nil, nil
	end

	local trialName = readScreenPlayData(pPlayer, self:getDataName(rankKey), "currentStep")

	if (trialName == nil or trialName == "" or self:isStepDone(pPlayer, rankKey, trialName)) then
		return nil, rankKey
	end

	local step = self:findStep(rankKey, trialName)

	if (step == nil) then
		return nil, rankKey
	end

	return self:resolveStep(pPlayer, step), rankKey
end

function RankTrials:hasBegun(pPlayer, rankKey)
	return readScreenPlayData(pPlayer, self:getDataName(rankKey), "currentStep") ~= ""
end

function RankTrials:isHuntStep(step)
	return step.trialType == TRIAL_HUNT or step.trialType == TRIAL_HUNT_FACTION
end

function RankTrials:isWrongFaction(pPlayer)
	local playerFaction = CreatureObject(pPlayer):getFaction()
	local playerCouncil = JediTrials:getJediCouncil(pPlayer)

	return (playerFaction == FACTIONIMPERIAL and playerCouncil == JediTrials.COUNCIL_LIGHT) or (playerFaction == FACTIONREBEL and playerCouncil == JediTrials.COUNCIL_DARK)
end

function RankTrials:getHuntTarget(pPlayer, step)
	if (step.trialType == TRIAL_HUNT) then
		return step.huntTarget
	end

	if (JediTrials:getJediCouncil(pPlayer) == JediTrials.COUNCIL_LIGHT) then
		return step.rebelTarget
	end

	return step.imperialTarget
end

function RankTrials:getStepText(pPlayer, step)
	if (step.prompt ~= nil) then
		return getText(step.prompt)
	end

	local prompt = "@jedi_trials:" .. step.trialName

	if (step.trialType == TRIAL_HUNT_FACTION) then
		if (JediTrials:getJediCouncil(pPlayer) == JediTrials.COUNCIL_LIGHT) then
			prompt = prompt .. "_light"
		else
			prompt = prompt .. "_dark"
		end
	end

	return getText(prompt)
end

function RankTrials:sendTrialSui(pPlayer, rankKey, prompt)
	local sui = SuiMessageBox.new("RankTrials", "noCallback")
	sui.setTitle(self.TEXT[rankKey].title)
	sui.setPrompt(prompt)
	sui.setOkButtonText("@jedi_trials:button_close")
	sui.hideCancelButton()
	sui.sendTo(pPlayer)
end

function RankTrials:noCallback(pPlayer, pSui, eventIndex, ...)
end

-- Offers the trial and assigns the shrine where it begins.
function RankTrials:start(pPlayer, rankKey)
	if (pPlayer == nil or not JediTrials:isEligibleForRankTrial(pPlayer, rankKey)) then
		return false
	end

	local pShrine = self:ensureTrialShrine(pPlayer, rankKey)

	if (pShrine == nil) then
		return false
	end

	local dataName = self:getDataName(rankKey)
	writeScreenPlayData(pPlayer, dataName, "startedTrials", 1)
	deleteScreenPlayData(pPlayer, dataName, "currentStep")
	self:openJournal(pPlayer, rankKey, true)

	local planetName = getStringId("@jedi_trials:" .. SceneObject(pShrine):getZoneName())
	local prompt

	if (rankKey == "knight") then
		prompt = getStringId("@jedi_trials:knight_trials_intro_msg") .. " " .. planetName .. " " .. getStringId("@jedi_trials:knight_trials_intro_msg_end")
	else
		prompt = "The Force calls you to a shrine on " .. planetName .. ". Meditate there to begin the trials of the " .. JediTrials.RANKS[rankKey].name .. "."
	end

	local sui = SuiMessageBox.new("RankTrials", "noCallback")
	sui.setTitle(self.TEXT[rankKey].title)
	sui.setPrompt(prompt)
	sui.setOkButtonText("@jedi_trials:button_close")
	sui.hideCancelButton()
	sui.sendTo(pPlayer)

	return true
end

-- Begins the first step not yet done, or awards the title when every step is done. afterCompletion adds the
-- "trial complete" line to the popup.
function RankTrials:startNextStep(pPlayer, afterCompletion)
	if (pPlayer == nil) then
		return
	end

	local rankKey = self:getActiveRankKey(pPlayer)

	if (rankKey == nil) then
		return
	end

	if (self:isWrongFaction(pPlayer)) then
		self:giveWrongFactionWarning(pPlayer, rankKey)
		return
	end

	self:clearHuntData(pPlayer)

	local nextStep = nil

	for _, step in ipairs(rankTrialQuests[rankKey]) do
		if (not self:isStepDone(pPlayer, rankKey, step.trialName)) then
			nextStep = step
			break
		end
	end

	if (nextStep == nil) then
		self:openJournal(pPlayer, rankKey, false)
		JediTrials:unlockRank(pPlayer, rankKey)

		local ghost = getGhost(pPlayer)

		if (ghost ~= nil and tonumber(readScreenPlayData(pPlayer, self:getDataName(rankKey), "completedTrials")) == 1) then
			ghost:completeJournalQuest(self.QUEST_CRC[rankKey], true)
		end

		return
	end

	self:unsetTrialShrine(pPlayer)
	writeScreenPlayData(pPlayer, self:getDataName(rankKey), "currentStep", nextStep.trialName)
	self:beginStep(pPlayer, rankKey, self:resolveStep(pPlayer, nextStep), afterCompletion == true)
end

function RankTrials:beginStep(pPlayer, rankKey, step, afterCompletion)
	self:updateJournalTask(pPlayer, rankKey, step, false, true)

	if (step.trialType == TRIAL_COUNCIL) then
		self:sendCouncilChoiceSui(pPlayer, rankKey)
		return
	end

	local prompt = self:getStepText(pPlayer, step)

	if (afterCompletion) then
		prompt = getStringId("@jedi_trials:knight_trials_current_trial_complete") .. " " .. prompt
	end

	if (self:isHuntStep(step) and step.huntGoal ~= nil and step.huntGoal > 1) then
		prompt = prompt .. " 0 of " .. step.huntGoal
	end

	self:sendTrialSui(pPlayer, rankKey, prompt)

	if (self:isHuntStep(step)) then
		writeScreenPlayData(pPlayer, "JediTrials", "huntTarget", self:getHuntTarget(pPlayer, step))
		writeScreenPlayData(pPlayer, "JediTrials", "huntTargetGoal", step.huntGoal)
		writeScreenPlayData(pPlayer, "JediTrials", "huntTargetCount", 0)
		createObserver(KILLEDCREATURE, "RankTrials", "notifyKilledHuntTarget", pPlayer)
	elseif (self.ARC_TYPES[step.trialType]) then
		local arc = _G[step.arc]

		if (arc == nil or arc.startStep == nil) then
			printLuaError("RankTrials: step " .. step.trialName .. " names an unknown arc " .. tostring(step.arc))
			return
		end

		arc:startStep(pPlayer, step)
	end
end

-- Ends the step's own state: the hunt observer and counts, or the arc's spawns and data.
function RankTrials:endStep(pPlayer, step)
	if (self:isHuntStep(step)) then
		self:clearHuntData(pPlayer)
	elseif (self.ARC_TYPES[step.trialType]) then
		local arc = _G[step.arc]

		if (arc ~= nil and arc.cleanup ~= nil) then
			arc:cleanup(pPlayer)
		end
	end
end

function RankTrials:clearHuntData(pPlayer)
	dropObserver(KILLEDCREATURE, "RankTrials", "notifyKilledHuntTarget", pPlayer)
	deleteScreenPlayData(pPlayer, "JediTrials", "huntTarget")
	deleteScreenPlayData(pPlayer, "JediTrials", "huntTargetGoal")
	deleteScreenPlayData(pPlayer, "JediTrials", "huntTargetCount")
end

-- The one callback every step reports to. A name other than the current step's is ignored.
function RankTrials:completeStep(pPlayer, trialName)
	if (pPlayer == nil) then
		return false
	end

	local step, rankKey = self:getCurrentStep(pPlayer)

	if (step == nil or step.trialName ~= trialName) then
		return false
	end

	if (not JediTrials:isEligibleForRankTrial(pPlayer, rankKey)) then
		self:failTrialsIneligible(pPlayer, rankKey)
		return false
	end

	self:endStep(pPlayer, step)
	self:markStepDone(pPlayer, rankKey, trialName)
	self:updateJournalTask(pPlayer, rankKey, step, true, true)
	self:startNextStep(pPlayer, true)

	return true
end

-- Hunt counts and targets are repaired from the step when missing or left over from another step.
function RankTrials:ensureHuntData(pPlayer, step)
	local stepTarget = self:getHuntTarget(pPlayer, step)
	local huntTarget = readScreenPlayData(pPlayer, "JediTrials", "huntTarget")
	local targetCount = tonumber(readScreenPlayData(pPlayer, "JediTrials", "huntTargetCount"))
	local targetGoal = tonumber(readScreenPlayData(pPlayer, "JediTrials", "huntTargetGoal"))

	if (huntTarget ~= stepTarget) then
		huntTarget, targetCount = stepTarget, 0
		writeScreenPlayData(pPlayer, "JediTrials", "huntTarget", huntTarget)
		writeScreenPlayData(pPlayer, "JediTrials", "huntTargetCount", 0)
	end

	if (targetCount == nil) then
		targetCount = 0
		writeScreenPlayData(pPlayer, "JediTrials", "huntTargetCount", 0)
	end

	if (targetGoal ~= step.huntGoal) then
		targetGoal = step.huntGoal
		writeScreenPlayData(pPlayer, "JediTrials", "huntTargetGoal", targetGoal)
	end

	return huntTarget, targetCount, targetGoal
end

function RankTrials:notifyKilledHuntTarget(pPlayer, pVictim)
	if (pVictim == nil or pPlayer == nil) then
		return 0
	end

	local step, rankKey = self:getCurrentStep(pPlayer)

	if (step == nil or not self:isHuntStep(step)) then
		return 1
	end

	if (self:isWrongFaction(pPlayer)) then
		self:giveWrongFactionWarning(pPlayer, rankKey)
		return 0
	end

	local huntTarget, targetCount, targetGoal = self:ensureHuntData(pPlayer, step)

	if (SceneObject(pVictim):getZoneName() ~= SceneObject(pPlayer):getZoneName() or not CreatureObject(pPlayer):isInRangeWithObject(pVictim, 80)) then
		return 0
	end

	if (not HelperFuncs:tableContainsValue(HelperFuncs:splitString(huntTarget, ";"), SceneObject(pVictim):getObjectName())) then
		return 0
	end

	CreatureObject(pPlayer):sendSystemMessage("@jedi_trials:knight_trials_progress")
	targetCount = targetCount + 1
	writeScreenPlayData(pPlayer, "JediTrials", "huntTargetCount", targetCount)

	if (targetCount >= targetGoal) then
		self:completeStep(pPlayer, step.trialName)
		return 1
	end

	return 0
end

function RankTrials:sendCouncilChoiceSui(pPlayer, rankKey)
	if (pPlayer == nil) then
		return
	end

	local sui = SuiMessageBox.new("RankTrials", "handleCouncilChoice")
	sui.setPrompt("@jedi_trials:council_choice_msg")
	sui.setTitle(self.TEXT[rankKey].title)
	sui.setCancelButtonText("@jedi_trials:button_cancel") -- Cancel
	sui.setOtherButtonText("@jedi_trials:button_lightside") -- Light Jedi Council
	sui.setOkButtonText("@jedi_trials:button_darkside") -- Dark Jedi Council
	-- Other Button setup subscribe
	sui.setProperty("btnRevert", "OnPress", "RevertWasPressed=1\r\nparent.btnOk.press=t")
	sui.subscribeToPropertyForEvent(SuiEventType.SET_onClosedOk, "btnRevert", "RevertWasPressed")

	sui.sendTo(pPlayer)
end

function RankTrials:handleCouncilChoice(pPlayer, pSui, eventIndex, ...)
	if (pPlayer == nil) then
		return
	end

	local cancelPressed = (eventIndex == 1)
	local args = { ... }
	local lightSide = args[1]

	if (cancelPressed) then
		CreatureObject(pPlayer):sendSystemMessage("@jedi_trials:council_choice_delayed")
	elseif (lightSide ~= nil) then -- Chose Light Side
		self:doCouncilDecision(pPlayer, JediTrials.COUNCIL_LIGHT)
	elseif (eventIndex == 0) then -- Chose Dark Side
		self:doCouncilDecision(pPlayer, JediTrials.COUNCIL_DARK)
	end
end

function RankTrials:doCouncilDecision(pPlayer, choice)
	local step, rankKey = self:getCurrentStep(pPlayer)

	if (step == nil or step.trialType ~= TRIAL_COUNCIL) then
		return
	end

	if (not JediTrials:isEligibleForRankTrial(pPlayer, rankKey)) then
		self:failTrialsIneligible(pPlayer, rankKey)
		return
	end

	local playerFaction = CreatureObject(pPlayer):getFaction()
	local musicFile, successMsg, wrongChoice

	if (choice == JediTrials.COUNCIL_LIGHT) then
		wrongChoice = playerFaction == FACTIONIMPERIAL and "@jedi_trials:faction_wrong_choice_light" or nil
		musicFile = "sound/music_themequest_victory_rebel.snd"
		successMsg = "@jedi_trials:council_chosen_light"
	else
		wrongChoice = playerFaction == FACTIONREBEL and "@jedi_trials:faction_wrong_choice_dark" or nil
		musicFile = "sound/music_themequest_victory_imperial.snd"
		successMsg = "@jedi_trials:council_chosen_dark"
	end

	if (wrongChoice ~= nil) then
		self:sendTrialSui(pPlayer, rankKey, wrongChoice)
		return
	end

	JediTrials:setJediCouncil(pPlayer, choice)
	CreatureObject(pPlayer):playMusicMessage(musicFile)
	CreatureObject(pPlayer):sendSystemMessage(successMsg)
	self:completeStep(pPlayer, step.trialName)
end

-- Removes the trial's progress when the player no longer meets its requirements.
function RankTrials:failTrialsIneligible(pPlayer, rankKey)
	local sui = SuiMessageBox.new("JediTrials", "emptyCallback")
	sui.setTitle(self.TEXT[rankKey].title)
	sui.setPrompt(self.TEXT[rankKey].removed)
	sui.setOkButtonText("@jedi_trials:button_close")
	sui.sendTo(pPlayer)

	self:resetTrial(pPlayer, rankKey)
end

function RankTrials:resetTrial(pPlayer, rankKey)
	local step, activeKey = self:getCurrentStep(pPlayer)

	if (step ~= nil and activeKey == rankKey) then
		self:endStep(pPlayer, step)
	end

	self:clearHuntData(pPlayer)

	local dataName = self:getDataName(rankKey)
	deleteScreenPlayData(pPlayer, dataName, "startedTrials")
	deleteScreenPlayData(pPlayer, dataName, "currentStep")
	deleteScreenPlayData(pPlayer, dataName, "stepsDone")

	-- Old Knight steps that moved to this trial stay done.
	for _, trialName in ipairs(self:getNameList(pPlayer, rankKey, "legacyDone")) do
		self:markStepDone(pPlayer, rankKey, trialName)
	end

	if (rankKey == "knight") then
		deleteScreenPlayData(pPlayer, "JediTrials", "JediCouncil")
	end

	self:unsetTrialShrine(pPlayer)

	local ghost = getGhost(pPlayer)

	if (ghost ~= nil) then
		ghost:clearJournalQuest(self.QUEST_CRC[rankKey], true)
	end
end

-- A completed trial whose title was later lost starts again from the first step.
function RankTrials:restart(pPlayer, rankKey)
	self:resetTrial(pPlayer, rankKey)
	deleteScreenPlayData(pPlayer, self:getDataName(rankKey), "completedTrials")
	writeScreenPlayData(pPlayer, self:getDataName(rankKey), "startedTrials", 1)
end

-- Re-shows the step in progress, or begins the next one when the last was finished but the next was held back.
function RankTrials:showCurrentStep(pPlayer)
	if (pPlayer == nil) then
		return
	end

	local step, rankKey = self:getCurrentStep(pPlayer)

	if (rankKey == nil) then
		return
	end

	if (step == nil) then
		self:startNextStep(pPlayer)
		return
	end

	if (step.trialType == TRIAL_COUNCIL) then
		self:sendCouncilChoiceSui(pPlayer, rankKey)
		return
	end

	if (self:isWrongFaction(pPlayer)) then
		self:giveWrongFactionWarning(pPlayer, rankKey)
		return
	end

	local prompt = self:getStepText(pPlayer, step)

	if (self:isHuntStep(step)) then
		local _, targetCount = self:ensureHuntData(pPlayer, step)

		if (step.huntGoal ~= nil and step.huntGoal > 1) then
			prompt = prompt .. " " .. targetCount .. " of " .. step.huntGoal
		end
	end

	self:sendTrialSui(pPlayer, rankKey, prompt)
end

-- Meditating at a shrine: the assigned shrine offers the first step; after that any shrine shows the current one.
-- Returns false when the player is on no rank trial.
function RankTrials:onShrineMeditate(pShrine, pPlayer)
	local rankKey = self:getActiveRankKey(pPlayer)

	if (rankKey == nil) then
		return false
	end

	if (self:hasBegun(pPlayer, rankKey)) then
		self:showCurrentStep(pPlayer)
		return true
	end

	local pTrialShrine = self:ensureTrialShrine(pPlayer, rankKey)

	if (pTrialShrine == nil) then
		return true
	end

	if (pShrine ~= pTrialShrine) then
		local correctShrineZone = SceneObject(pTrialShrine):getZoneName()

		if (correctShrineZone ~= SceneObject(pShrine):getZoneName()) then
			local messageString = LuaStringIdChatParameter("@jedi_trials:knight_shrine_reminder")
			messageString:setTO(getStringId("@jedi_trials:" .. correctShrineZone))
			CreatureObject(pPlayer):sendSystemMessage(messageString:_getObject())
		else
			CreatureObject(pPlayer):sendSystemMessage("@jedi_trials:knight_shrine_wrong")
		end

		return true
	end

	local sui = SuiMessageBox.new("RankTrials", "handleStartQuery")
	sui.setTitle(self.TEXT[rankKey].title)
	sui.setPrompt(self.TEXT[rankKey].startQuery)
	sui.setOkButtonText("@jedi_trials:button_yes")
	sui.setCancelButtonText("@jedi_trials:button_no")
	sui.sendTo(pPlayer)

	return true
end

function RankTrials:handleStartQuery(pPlayer, pSui, eventIndex, ...)
	if (pPlayer == nil or eventIndex == 1) then
		return
	end

	local rankKey = self:getActiveRankKey(pPlayer)

	if (rankKey ~= nil and not self:hasBegun(pPlayer, rankKey)) then
		self:startNextStep(pPlayer)
	end
end

function RankTrials:ensureTrialShrine(pPlayer, rankKey)
	local pShrine = self:getTrialShrine(pPlayer)

	if (pShrine ~= nil and isZoneEnabled(SceneObject(pShrine):getZoneName())) then
		return pShrine
	end

	local planet = JediTrials:getRandomDifferentShrinePlanet(pPlayer)

	if (planet ~= nil) then
		pShrine = JediTrials:getRandomShrineOnPlanet(planet)
	end

	local rankName = JediTrials.RANKS[rankKey].name

	if (pShrine == nil) then
		printLuaError("RankTrials: unable to assign a shrine for " .. SceneObject(pPlayer):getObjectID())
		CreatureObject(pPlayer):sendSystemMessage("Your " .. rankName .. " trial shrine is unavailable. Please contact a CSR.")
		return nil
	end

	self:setTrialShrine(pPlayer, pShrine)
	CreatureObject(pPlayer):sendSystemMessage("Your " .. rankName .. " trial shrine is on " .. planet .. ".")

	return pShrine
end

function RankTrials:setTrialShrine(pPlayer, pShrine)
	writeScreenPlayData(pPlayer, "JediTrials", "trialShrineID", SceneObject(pShrine):getObjectID())
end

function RankTrials:unsetTrialShrine(pPlayer)
	deleteScreenPlayData(pPlayer, "JediTrials", "trialShrineID")
end

function RankTrials:getTrialShrine(pPlayer)
	local shrineID = tonumber(readScreenPlayData(pPlayer, "JediTrials", "trialShrineID"))

	if (shrineID == nil or shrineID == 0) then
		return nil
	end

	return getSceneObject(shrineID)
end

function RankTrials:giveWrongFactionWarning(pPlayer, rankKey)
	if (pPlayer == nil) then
		return
	end

	if (JediTrials:getJediCouncil(pPlayer) == JediTrials.COUNCIL_LIGHT) then
		self:sendTrialSui(pPlayer, rankKey, "@jedi_trials:faction_wrong_light") -- To become a Light Jedi, you cannot be a member of the Empire.
	else
		self:sendTrialSui(pPlayer, rankKey, "@jedi_trials:faction_wrong_dark") -- To become a Dark Jedi, you cannot be a member of the Rebel Alliance.
	end
end

-- The old 15-step Knight trial saved a count of finished steps (KnightTrials trialsCompleted). Each finished old
-- step is credited by name to the rank that now holds it; steps that moved to the Guardian or Master trial are also
-- kept in that rank's legacyDone, so a later reset of that trial keeps them. A Knight part-way through resumes at
-- the first Knight step not done; one offered the trial but not yet begun keeps the shrine start. Runs once:
-- trialsCompleted is deleted.
function RankTrials:migrateLegacyKnight(pPlayer)
	if (pPlayer == nil) then
		return
	end

	local oldCount = tonumber(readScreenPlayData(pPlayer, "KnightTrials", "trialsCompleted"))

	if (oldCount == nil or self:hasBegun(pPlayer, "knight")) then
		return
	end

	for i = 1, math.min(oldCount, #legacyKnightTrialOrder), 1 do
		local trialName = legacyKnightTrialOrder[i]
		local rankKey = self:findRankOfStep(trialName)

		if (rankKey ~= nil) then
			self:markStepDone(pPlayer, rankKey, trialName)

			if (rankKey ~= "knight") then
				self:addToNameList(pPlayer, rankKey, "legacyDone", trialName)
			end
		end
	end

	deleteScreenPlayData(pPlayer, "KnightTrials", "trialsCompleted")

	local completed = tonumber(readScreenPlayData(pPlayer, "KnightTrials", "completedTrials")) == 1
	local begun = oldCount > 0 or (tonumber(readScreenPlayData(pPlayer, "JediTrials", "currentTrial")) or 0) > 0

	if (completed or not begun) then
		return
	end

	for _, step in ipairs(rankTrialQuests.knight) do
		if (not self:isStepDone(pPlayer, "knight", step.trialName)) then
			writeScreenPlayData(pPlayer, "KnightTrials", "currentStep", step.trialName)
			CreatureObject(pPlayer):sendSystemMessage("The Jedi Knight trials have changed. Your progress has been kept; meditate at a Force shrine to see your current trial.")
			return
		end
	end
end

function RankTrials:onPlayerLoggedIn(pPlayer)
	if (pPlayer == nil) then
		return
	end

	-- Hunt observers registered by the old Knight runner.
	dropObserver(KILLEDCREATURE, "KnightTrials", "notifyKilledHuntTarget", pPlayer)

	if (JediTrials:isEligibleForKnightTrials(pPlayer) and not JediTrials:isOnKnightTrials(pPlayer)) then
		self:start(pPlayer, "knight")
		return
	end

	local rankKey = self:getActiveRankKey(pPlayer)

	if (rankKey == nil) then
		return
	end

	-- Progress from before the journal, or a journal that was cleared, shows again.
	self:openJournal(pPlayer, rankKey, false)

	if (not self:hasBegun(pPlayer, rankKey)) then
		self:ensureTrialShrine(pPlayer, rankKey)
		return
	end

	local step = self:getCurrentStep(pPlayer)

	if (step ~= nil) then
		self:updateJournalTask(pPlayer, rankKey, step, false, false)
	end

	if (step ~= nil and self:isHuntStep(step)) then
		self:ensureHuntData(pPlayer, step)
		dropObserver(KILLEDCREATURE, "RankTrials", "notifyKilledHuntTarget", pPlayer)
		createObserver(KILLEDCREATURE, "RankTrials", "notifyKilledHuntTarget", pPlayer)
	end
end
