-- Run from MMOCoreORB/bin with: lua ../src/tests/JediRankTrialsTest.lua
-- The rank-trial runner: step order, persistence by name, council variants, faction checks, hunts and the unlock.

ScreenPlay = {}
function ScreenPlay:new(value)
	return setmetatable(value or {}, { __index = self })
end

package.preload["managers.object.object_manager"] = function() return {} end
package.preload["utils.logger"] = function() return { log = function() end } end

local objects, errors, suis, observers, awards = {}, {}, {}, {}, {}
local nextId = 20000

local Entity = {}
Entity.__index = Entity
function Entity:getObjectID() return self.id end
function Entity:getObjectName() return self.objectName end
function Entity:getCustomObjectName() return "Test" end
function Entity:getFirstName() return "Test" end
function Entity:getZoneName() return self.zone end
function Entity:getPositionX() return self.x end
function Entity:getPositionY() return self.y end
function Entity:getPositionZ() return 0 end
function Entity:getWorldPositionX() return self.x end
function Entity:getWorldPositionY() return self.y end
function Entity:getParentID() return 0 end
function Entity:getPlayerObject() return self end
function Entity:hasSkill(name) return self.skills[name] == true end
function Entity:getFaction() return self.faction or 0 end
function Entity:setFaction(value) self.faction = value end
function Entity:setFactionStatus(value) self.factionStatus = value end
function Entity:setJediState(value) self.jediState = value end
function Entity:setFrsCouncil(value) self.council = value end
function Entity:setFrsRank(value) self.frsRank = value end
function Entity:sendSystemMessage(message) table.insert(self.messages, message) end
function Entity:playMusicMessage() end
function Entity:addWaypoint() return 1 end
function Entity:getSlottedObject(slot) return slot == "inventory" and self.inventory or nil end
function Entity:isContainerFullRecursive() return false end
function Entity:jediRankPrereqsMet() return self.eligible ~= false end
function Entity:hasSchematic() return false end
function Entity:hasAbility() return false end
function Entity:addAbility() end
function Entity:removeAbility() end
function Entity:getFrsCouncil() return self.council or 0 end
function Entity:isInRangeWithObject(other, range)
	return self.zone == other.zone and ((self.x - other.x) ^ 2 + (self.y - other.y) ^ 2) <= range ^ 2
end

-- Journal quests as PlayerObjectImplementation keeps them: activating a quest that has an owner (even a completed
-- one) does nothing and otherwise opens task 0; a task completes only while active; tasks run 0-15.
function Entity:quest(crc) self.journal = self.journal or {}; return self.journal[crc] end
function Entity:activateJournalQuest(crc)
	if (self:quest(crc) ~= nil) then return end
	self.journal[crc] = { active = {}, completed = {}, done = false }
	self:activateJournalQuestTask(crc, 0)
end
function Entity:completeJournalQuest(crc) local q = self:quest(crc); if (q ~= nil) then q.done = true end end
function Entity:clearJournalQuest(crc) self:quest(crc); self.journal[crc] = nil end
function Entity:activateJournalQuestTask(crc, task)
	local q = self:quest(crc)
	assert(type(task) == "number", "journal task must be a number")
	if (q == nil or task > 15) then return end
	q.active[task], q.completed[task] = true, nil
end
function Entity:completeJournalQuestTask(crc, task)
	local q = self:quest(crc)
	if (q == nil or not q.active[task]) then return end
	q.active[task], q.completed[task] = nil, true
end
function Entity:clearJournalQuestTask(crc, task)
	local q = self:quest(crc)
	if (q ~= nil) then q.active[task], q.completed[task] = nil, nil end
end
function Entity:isJournalQuestActive(crc) local q = self:quest(crc); return q ~= nil and not q.done end
function Entity:isJournalQuestComplete(crc) local q = self:quest(crc); return q ~= nil and q.done end

local function newEntity(values)
	nextId = nextId + 1
	values.id = values.id or nextId
	values.zone, values.x, values.y = values.zone or "tatooine", values.x or 0, values.y or 0
	values.skills, values.data, values.messages = values.skills or {}, {}, {}
	objects[values.id] = setmetatable(values, Entity)
	return values
end

local function newPlayer(council, faction)
	local player = newEntity({})
	player.inventory = newEntity({})
	player.faction = faction
	if (council ~= nil) then
		player.data["JediTrials:JediCouncil"] = tostring(council)
	end
	return player
end

local function newMobile(name, x)
	return newEntity({ objectName = name, x = x or 10 })
end

function SceneObject(value) return value end
function CreatureObject(value) return value end
function PlayerObject(value) return value end
function LuaSkill(value) return value end
function getSceneObject(id) return objects[id] end
function readScreenPlayData(player, namespace, key) return player.data[namespace .. ":" .. key] or "" end
function writeScreenPlayData(player, namespace, key, value) player.data[namespace .. ":" .. key] = tostring(value) end
function deleteScreenPlayData(player, namespace, key) player.data[namespace .. ":" .. key] = nil end
function readData() return 0 end
function writeData() end
function deleteData() end
function isZoneEnabled() return true end
function getRandomNumber(minimum) return minimum end
function getStringId(id) return id end
function printLuaError(message) table.insert(errors, message) end
function playClientEffectLoc() end
function sendMail() end
function giveItem(_, template) return newEntity({ template = template }) end
function createObserver(event, play, method, player) observers[player.id] = { play = play, method = method } end
function dropObserver(event, play, method, player)
	if (observers[player.id] ~= nil and observers[player.id].play == play) then
		observers[player.id] = nil
	end
end
function awardSkill(player, skill)
	local rankData
	for _, data in pairs(JediTrials.RANKS) do
		if (data.title == skill) then rankData = data end
	end
	table.insert(awards, { skill = skill, completedFirst = rankData ~= nil and readScreenPlayData(player, rankData.data, "completedTrials") == "1" })
	player.skills[skill] = true
end

SuiMessageBox = {
	new = function(play, callback)
		local sui = { play = play, callback = callback }
		return setmetatable(sui, { __index = function(_, key)
			if (key == "setPrompt") then return function(prompt) sui.prompt = prompt end end
			if (key == "setTitle") then return function(title) sui.title = title end end
			if (key == "sendTo") then return function(player) sui.player = player; table.insert(suis, sui) end end
			return function() end
		end })
	end,
}

KILLEDCREATURE, WAYPOINT_YELLOW, FACTIONREBEL, FACTIONIMPERIAL = 1, 1, 2, 3

dofile("scripts/screenplays/helperfuncs.lua")
dofile("scripts/screenplays/jedi/trialData.lua")
dofile("scripts/screenplays/jedi/jedi_trials.lua")
dofile("scripts/screenplays/jedi/rank_trials.lua")
PadawanTrials = { onPlayerLoggedIn = function() end }

local realLists = { knight = rankTrialQuests.knight, guardian = rankTrialQuests.guardian, master = rankTrialQuests.master }

JediTrials.shrinePlanets = { "naboo" }
JediTrials.forceShrineIds = { naboo = { 101 } }
newEntity({ id = 101, zone = "naboo" })

FakeArc = { started = {}, cleaned = 0 }
function FakeArc:startStep(pPlayer, step) table.insert(self.started, step) end
function FakeArc:cleanup(pPlayer) self.cleaned = self.cleaned + 1 end

local function useFakeKnightList()
	rankTrialQuests.knight = {
		{ trialName = "fake_hunt", trialType = TRIAL_HUNT, huntTarget = "womp_rat", huntGoal = 2, journalTask = 0 },
		{ trialName = "fake_arc", trialType = TRIAL_ARC, arc = "FakeArc", journalTask = 1, light = { arcSide = "light" }, dark = { arcSide = "dark", journalTask = 2 } },
	}
	FakeArc.started, FakeArc.cleaned = {}, 0
	suis, awards = {}, {}
end

local function lastPrompt()
	return suis[#suis] ~= nil and suis[#suis].prompt or nil
end

local function startOnFirstStep(player)
	RankTrials:start(player, "knight")
	RankTrials:startNextStep(player)
end

local function startsAtFirstStepAndPersistsByName()
	useFakeKnightList()
	local player = newPlayer()

	RankTrials:start(player, "knight")
	assert(readScreenPlayData(player, "KnightTrials", "startedTrials") == "1")
	assert(readScreenPlayData(player, "JediTrials", "trialShrineID") == "101")
	assert(RankTrials:getCurrentStep(player) == nil)
	assert(RankTrials:getActiveRankKey(player) == "knight")

	RankTrials:startNextStep(player)
	local step, rankKey = RankTrials:getCurrentStep(player)
	assert(step.trialName == "fake_hunt" and rankKey == "knight")
	assert(readScreenPlayData(player, "KnightTrials", "currentStep") == "fake_hunt")
	assert(readScreenPlayData(player, "JediTrials", "trialShrineID") == "")
	assert(lastPrompt() == "@jedi_trials:fake_hunt 0 of 2")

	-- Progress is the step name: a step inserted ahead of it doesn't move the player.
	table.insert(rankTrialQuests.knight, 1, { trialName = "inserted", trialType = TRIAL_HUNT, huntTarget = "bantha", huntGoal = 1 })
	assert(RankTrials:getCurrentStep(player).trialName == "fake_hunt")
end

local function completeStepIgnoresWrongName()
	useFakeKnightList()
	local player = newPlayer()
	startOnFirstStep(player)

	assert(RankTrials:completeStep(player, "fake_arc") == false)
	assert(RankTrials:completeStep(player, "not_a_step") == false)
	assert(RankTrials:getCurrentStep(player).trialName == "fake_hunt")
	assert(readScreenPlayData(player, "KnightTrials", "stepsDone") == "")
	assert(#FakeArc.started == 0)

	assert(RankTrials:completeStep(player, "fake_hunt") == true)
	assert(readScreenPlayData(player, "KnightTrials", "stepsDone") == "fake_hunt")
	assert(RankTrials:getCurrentStep(player).trialName == "fake_arc")
	assert(#FakeArc.started == 1 and FakeArc.started[1].trialName == "fake_arc")

	-- A finished step can't be completed twice.
	assert(RankTrials:completeStep(player, "fake_hunt") == false)
	assert(readScreenPlayData(player, "KnightTrials", "stepsDone") == "fake_hunt")
end

local function variantResolvedFromCouncil()
	useFakeKnightList()
	local light = newPlayer(JediTrials.COUNCIL_LIGHT, FACTIONREBEL)
	startOnFirstStep(light)
	RankTrials:completeStep(light, "fake_hunt")
	assert(FakeArc.started[1].arcSide == "light")
	assert(RankTrials:getCurrentStep(light).arcSide == "light")

	local dark = newPlayer(JediTrials.COUNCIL_DARK, FACTIONIMPERIAL)
	startOnFirstStep(dark)
	RankTrials:completeStep(dark, "fake_hunt")
	assert(FakeArc.started[2].arcSide == "dark")
	assert(RankTrials:getCurrentStep(dark).arcSide == "dark")

	-- Before the council choice there is no variant, and the list itself is never changed.
	local undecided = newPlayer()
	startOnFirstStep(undecided)
	RankTrials:completeStep(undecided, "fake_hunt")
	assert(FakeArc.started[3].arcSide == nil)
	assert(rankTrialQuests.knight[2].arcSide == nil)
end

local function wrongFactionBlocksPostCouncilSteps()
	useFakeKnightList()
	local player = newPlayer(JediTrials.COUNCIL_LIGHT, FACTIONREBEL)
	startOnFirstStep(player)
	player.faction = FACTIONIMPERIAL

	assert(RankTrials:notifyKilledHuntTarget(player, newMobile("womp_rat")) == 0)
	assert(readScreenPlayData(player, "JediTrials", "huntTargetCount") == "0")
	assert(lastPrompt() == "@jedi_trials:faction_wrong_light")

	assert(RankTrials:completeStep(player, "fake_hunt") == true)
	assert(#FakeArc.started == 0)
	assert(RankTrials:getCurrentStep(player) == nil)
	assert(lastPrompt() == "@jedi_trials:faction_wrong_light")

	-- Back on the right side, the shrine resumes the next step.
	player.faction = FACTIONREBEL
	RankTrials:showCurrentStep(player)
	assert(RankTrials:getCurrentStep(player).trialName == "fake_arc")
	assert(#FakeArc.started == 1)

	local dark = newPlayer(JediTrials.COUNCIL_DARK, FACTIONREBEL)
	startOnFirstStep(dark)
	assert(RankTrials:getCurrentStep(dark) == nil)
	assert(lastPrompt() == "@jedi_trials:faction_wrong_dark")

	-- Before the council choice any faction may continue.
	local undecided = newPlayer(nil, FACTIONIMPERIAL)
	startOnFirstStep(undecided)
	assert(RankTrials:getCurrentStep(undecided).trialName == "fake_hunt")
end

local function lastStepUnlocksRankOnce()
	useFakeKnightList()
	local player = newPlayer(JediTrials.COUNCIL_LIGHT, FACTIONREBEL)
	startOnFirstStep(player)
	RankTrials:completeStep(player, "fake_hunt")
	assert(RankTrials:completeStep(player, "fake_arc") == true)

	assert(#awards == 1 and awards[1].skill == "force_title_jedi_rank_03")
	assert(awards[1].completedFirst)
	assert(readScreenPlayData(player, "KnightTrials", "completedTrials") == "1")
	assert(readScreenPlayData(player, "KnightTrials", "stepsDone") == "fake_hunt,fake_arc")
	assert(FakeArc.cleaned == 1)
	assert(player.jediState == 4 and player.council == JediTrials.COUNCIL_LIGHT)
	assert(RankTrials:getActiveRankKey(player) == nil)

	assert(RankTrials:completeStep(player, "fake_arc") == false)
	RankTrials:startNextStep(player)
	RankTrials:showCurrentStep(player)
	assert(#awards == 1)

	-- A failed award leaves the trial open so the shrine can retry it.
	useFakeKnightList()
	local unlucky = newPlayer(JediTrials.COUNCIL_LIGHT, FACTIONREBEL)
	startOnFirstStep(unlucky)
	RankTrials:completeStep(unlucky, "fake_hunt")
	local realAward = awardSkill
	awardSkill = function() error("simulated award failure") end
	RankTrials:completeStep(unlucky, "fake_arc")
	awardSkill = realAward
	assert(#errors == 1 and errors[1]:find("simulated award failure", 1, true))
	table.remove(errors)
	assert(not unlucky:hasSkill("force_title_jedi_rank_03"))
	assert(readScreenPlayData(unlucky, "KnightTrials", "completedTrials") == "")
	assert(RankTrials:getActiveRankKey(unlucky) == "knight")
	RankTrials:showCurrentStep(unlucky)
	assert(unlucky:hasSkill("force_title_jedi_rank_03") and #awards == 1)
end

local function huntStepsStillWork()
	useFakeKnightList()
	local player = newPlayer()
	startOnFirstStep(player)
	assert(observers[player.id].play == "RankTrials" and observers[player.id].method == "notifyKilledHuntTarget")
	assert(readScreenPlayData(player, "JediTrials", "huntTarget") == "womp_rat")
	assert(readScreenPlayData(player, "JediTrials", "huntTargetGoal") == "2")

	assert(RankTrials:notifyKilledHuntTarget(player, newMobile("bantha")) == 0)
	assert(RankTrials:notifyKilledHuntTarget(player, newMobile("womp_rat", 500)) == 0)
	assert(readScreenPlayData(player, "JediTrials", "huntTargetCount") == "0")
	assert(RankTrials:notifyKilledHuntTarget(player, newMobile("womp_rat")) == 0)
	assert(readScreenPlayData(player, "JediTrials", "huntTargetCount") == "1")
	assert(RankTrials:notifyKilledHuntTarget(player, newMobile("womp_rat")) == 1)
	assert(RankTrials:getCurrentStep(player).trialName == "fake_arc")
	assert(observers[player.id] == nil)

	-- Faction hunts take the target for the council, from a ";" list.
	rankTrialQuests.knight = {
		{ trialName = "enemy", trialType = TRIAL_HUNT_FACTION, rebelTarget = "storm_commando", imperialTarget = "rebel_commando;rebel_general", huntGoal = 1 },
		{ trialName = "fake_arc", trialType = TRIAL_ARC, arc = "FakeArc" },
	}
	local dark = newPlayer(JediTrials.COUNCIL_DARK, FACTIONIMPERIAL)
	startOnFirstStep(dark)
	assert(readScreenPlayData(dark, "JediTrials", "huntTarget") == "rebel_commando;rebel_general")
	assert(lastPrompt() == "@jedi_trials:enemy_dark")
	assert(RankTrials:notifyKilledHuntTarget(dark, newMobile("storm_commando")) == 0)
	assert(RankTrials:notifyKilledHuntTarget(dark, newMobile("rebel_general")) == 1)
	assert(readScreenPlayData(dark, "KnightTrials", "stepsDone") == "enemy")

	-- An ineligible player is removed from the trial when the goal is reached.
	useFakeKnightList()
	local dropped = newPlayer()
	startOnFirstStep(dropped)
	RankTrials:notifyKilledHuntTarget(dropped, newMobile("womp_rat"))
	dropped.eligible = false
	assert(RankTrials:notifyKilledHuntTarget(dropped, newMobile("womp_rat")) == 1)
	assert(readScreenPlayData(dropped, "KnightTrials", "startedTrials") == "")
	assert(readScreenPlayData(dropped, "KnightTrials", "stepsDone") == "")
	assert(lastPrompt() == "@jedi_trials:knight_trials_being_removed")
end


local function useRealLists()
	for rankKey, list in pairs(realLists) do
		rankTrialQuests[rankKey] = list
	end
	suis, awards = {}, {}
end

local function names(list)
	local result = {}
	for _, step in ipairs(list) do
		table.insert(result, step.trialName)
	end
	return table.concat(result, ",")
end

local function findStep(rankKey, trialName)
	for _, step in ipairs(rankTrialQuests[rankKey]) do
		if (step.trialName == trialName) then return step end
	end
end

local function knightListMatchesSpec()
	useRealLists()
	assert(names(rankTrialQuests.knight) == "tusken_raider,ancient_bull_rancor,stintaril_prowler,blurrg_raptor,holocrons,light_or_dark,enemy_soldier")
	local holocrons = findStep("knight", "holocrons")
	assert(holocrons.trialType == TRIAL_COLLECT and holocrons.arc == "JediHolocronCollection")
	assert(findStep("knight", "light_or_dark").trialType == TRIAL_COUNCIL)
	assert(findStep("knight", "tusken_raider").huntGoal == 19 and findStep("knight", "enemy_soldier").huntGoal == 47)

	-- The moved hunts keep their names, targets and counts.
	assert(names(rankTrialQuests.guardian) == "high_general,corvette_officer")
	assert(findStep("guardian", "high_general").huntGoal == 22 and findStep("guardian", "high_general").trialType == TRIAL_HUNT_FACTION)
	assert(findStep("guardian", "corvette_officer").imperialTarget == "corvette_rebel_rear_admiral")
	assert(names(rankTrialQuests.master) == "enraged_kimogila,peko_peko_albatross,graul_marauder,geonosian_bunker_acklay,nightsister_elder,kiin_dray,giant_canyon_krayt")
	assert(findStep("master", "enraged_kimogila").huntGoal == 3 and findStep("master", "giant_canyon_krayt").huntTarget == "giant_canyon_krayt_dragon")

	-- Every old Knight step has a home, names are unique, journal tasks fit the 16-row journal.
	local seen = {}
	for _, rankKey in ipairs(JediTrials.RANK_ORDER) do
		local tasks = {}
		for _, step in ipairs(rankTrialQuests[rankKey]) do
			assert(seen[step.trialName] == nil, step.trialName)
			seen[step.trialName] = true
			assert(step.journalTask ~= nil and step.journalTask >= 0 and step.journalTask <= 15 and tasks[step.journalTask] == nil, step.trialName)
			tasks[step.journalTask] = true
		end
	end
	assert(#legacyKnightTrialOrder == 15)
	for _, trialName in ipairs(legacyKnightTrialOrder) do
		assert(seen[trialName], trialName)
	end
end

local function legacyKnight(trialsCompleted, currentTrial, council, faction)
	local player = newPlayer(council, faction)
	writeScreenPlayData(player, "KnightTrials", "startedTrials", 1)
	writeScreenPlayData(player, "KnightTrials", "trialsCompleted", trialsCompleted)
	writeScreenPlayData(player, "JediTrials", "currentTrial", currentTrial)
	return player
end

local function snapshot(player)
	local copy = {}
	for key, value in pairs(player.data) do copy[key] = value end
	return copy
end

local function sameData(player, copy)
	for key, value in pairs(player.data) do
		if (copy[key] ~= value) then return false end
	end
	for key, value in pairs(copy) do
		if (player.data[key] ~= value) then return false end
	end
	return true
end

local function migratesOldKnightProgressByName()
	useRealLists()

	-- Old progress 9: the four Knight hunts, the three moved hunts, the council and the enemy soldiers.
	local nine = legacyKnight(9, 10, JediTrials.COUNCIL_LIGHT, FACTIONREBEL)
	writeScreenPlayData(nine, "JediTrials", "huntTarget", "imperial_surface_marshal;imperial_high_general;imperial_general")
	writeScreenPlayData(nine, "JediTrials", "huntTargetCount", 5)
	JediTrials:onPlayerLoggedIn(nine)
	assert(readScreenPlayData(nine, "KnightTrials", "currentStep") == "holocrons")
	assert(readScreenPlayData(nine, "KnightTrials", "stepsDone") == "tusken_raider,ancient_bull_rancor,stintaril_prowler,blurrg_raptor,light_or_dark,enemy_soldier")
	assert(readScreenPlayData(nine, "MasterTrials", "stepsDone") == "enraged_kimogila,peko_peko_albatross,graul_marauder")
	assert(readScreenPlayData(nine, "GuardianTrials", "stepsDone") == "")
	assert(readScreenPlayData(nine, "KnightTrials", "trialsCompleted") == "")
	assert(RankTrials:getCurrentStep(nine).trialName == "holocrons")
	local afterFirst = snapshot(nine)
	JediTrials:onPlayerLoggedIn(nine)
	assert(sameData(nine, afterFirst))

	-- Old progress 12: the generals and corvette officers go to the Guardian, the acklay to the Master.
	local twelve = legacyKnight(12, 13, JediTrials.COUNCIL_DARK, FACTIONIMPERIAL)
	JediTrials:onPlayerLoggedIn(twelve)
	assert(readScreenPlayData(twelve, "GuardianTrials", "stepsDone") == "high_general,corvette_officer")
	assert(readScreenPlayData(twelve, "MasterTrials", "stepsDone") == "enraged_kimogila,peko_peko_albatross,graul_marauder,geonosian_bunker_acklay")
	assert(readScreenPlayData(twelve, "KnightTrials", "currentStep") == "holocrons")
	local afterTwelve = snapshot(twelve)
	JediTrials:onPlayerLoggedIn(twelve)
	assert(sameData(twelve, afterTwelve))

	-- Moved credit survives a later reset of that trial.
	writeScreenPlayData(twelve, "GuardianTrials", "startedTrials", 1)
	RankTrials:markStepDone(twelve, "guardian", "later_step")
	RankTrials:resetTrial(twelve, "guardian")
	assert(readScreenPlayData(twelve, "GuardianTrials", "stepsDone") == "high_general,corvette_officer")

	-- Mid-hunt on a step that stays in the Knight list: same step, same count.
	local two = legacyKnight(2, 3)
	writeScreenPlayData(two, "JediTrials", "huntTarget", "stintaril_prowler")
	writeScreenPlayData(two, "JediTrials", "huntTargetGoal", 8)
	writeScreenPlayData(two, "JediTrials", "huntTargetCount", 5)
	JediTrials:onPlayerLoggedIn(two)
	assert(readScreenPlayData(two, "KnightTrials", "currentStep") == "stintaril_prowler")
	assert(readScreenPlayData(two, "JediTrials", "huntTargetCount") == "5")
	assert(observers[two.id].play == "RankTrials")

	-- Offered but not begun: the shrine start stays.
	local fresh = legacyKnight(0, 0)
	writeScreenPlayData(fresh, "JediTrials", "trialShrineID", 101)
	JediTrials:onPlayerLoggedIn(fresh)
	assert(readScreenPlayData(fresh, "KnightTrials", "currentStep") == "")
	assert(readScreenPlayData(fresh, "KnightTrials", "trialsCompleted") == "")
	assert(RankTrials:getActiveRankKey(fresh) == "knight" and not RankTrials:hasBegun(fresh, "knight"))

	-- A Knight who finished the old trial keeps the title and gets credit for the moved hunts.
	local knight = legacyKnight(15, 15, JediTrials.COUNCIL_LIGHT, FACTIONREBEL)
	knight.skills.force_title_jedi_rank_03 = true
	knight.skills.force_rank_light_novice = true
	knight.council = JediTrials.COUNCIL_LIGHT
	writeScreenPlayData(knight, "KnightTrials", "completedTrials", 1)
	JediTrials:onPlayerLoggedIn(knight)
	assert(readScreenPlayData(knight, "GuardianTrials", "stepsDone") == "high_general,corvette_officer")
	assert(readScreenPlayData(knight, "MasterTrials", "stepsDone") == "enraged_kimogila,peko_peko_albatross,graul_marauder,geonosian_bunker_acklay,nightsister_elder,kiin_dray,giant_canyon_krayt")
	assert(readScreenPlayData(knight, "KnightTrials", "currentStep") == "")
	assert(readScreenPlayData(knight, "KnightTrials", "trialsCompleted") == "")
end

-- "open|done active=<tasks> completed=<tasks>", or "none" when the player has no such journal quest.
local function journal(player, crc)
	local q = player:quest(crc)
	if (q == nil) then return "none" end
	local function list(set)
		local result = {}
		for task in pairs(set) do table.insert(result, task) end
		table.sort(result)
		return table.concat(result, ",")
	end
	return (q.done and "done" or "open") .. " active=" .. list(q.active) .. " completed=" .. list(q.completed)
end

local function journalFollowsSteps()
	-- crc32_mpeg2 of quest/jedi_trial_<rank>, the names in misc/quest_crc_string_table.iff (balance TRE).
	assert(RankTrials.QUEST_CRC.knight == 1315315226)
	assert(RankTrials.QUEST_CRC.guardian == 59186578)
	assert(RankTrials.QUEST_CRC.master == 73945860)
	local crc = RankTrials.QUEST_CRC.knight

	-- Offered: the quest shows with no task; each step opens its row and ticks it off when done; the title ends it.
	useFakeKnightList()
	local player = newPlayer(JediTrials.COUNCIL_LIGHT, FACTIONREBEL)
	RankTrials:start(player, "knight")
	assert(journal(player, crc) == "open active= completed=", journal(player, crc))
	RankTrials:startNextStep(player)
	assert(journal(player, crc) == "open active=0 completed=", journal(player, crc))
	RankTrials:showCurrentStep(player)
	assert(journal(player, crc) == "open active=0 completed=", journal(player, crc))
	RankTrials:completeStep(player, "fake_hunt")
	assert(journal(player, crc) == "open active=1 completed=0", journal(player, crc))
	RankTrials:completeStep(player, "fake_arc")
	assert(journal(player, crc) == "done active= completed=0,1", journal(player, crc))
	assert(journal(player, RankTrials.QUEST_CRC.guardian) == "none")

	-- A step that varies by council opens the council's row.
	useFakeKnightList()
	local dark = newPlayer(JediTrials.COUNCIL_DARK, FACTIONIMPERIAL)
	startOnFirstStep(dark)
	RankTrials:completeStep(dark, "fake_hunt")
	assert(journal(dark, crc) == "open active=2 completed=0", journal(dark, crc))

	-- Losing the requirements removes the quest with the progress; starting again shows it fresh.
	dark.eligible = false
	RankTrials:completeStep(dark, "fake_arc")
	assert(journal(dark, crc) == "none", journal(dark, crc))
	dark.eligible = nil
	startOnFirstStep(dark)
	assert(journal(dark, crc) == "open active=0 completed=", journal(dark, crc))

	-- A failed award leaves the quest open; the retry that awards the title completes it.
	useFakeKnightList()
	local unlucky = newPlayer(JediTrials.COUNCIL_LIGHT, FACTIONREBEL)
	startOnFirstStep(unlucky)
	RankTrials:completeStep(unlucky, "fake_hunt")
	local realAward = awardSkill
	awardSkill = function() error("simulated award failure") end
	RankTrials:completeStep(unlucky, "fake_arc")
	awardSkill = realAward
	table.remove(errors)
	assert(journal(unlucky, crc) == "open active= completed=0,1", journal(unlucky, crc))
	RankTrials:showCurrentStep(unlucky)
	assert(journal(unlucky, crc) == "done active= completed=0,1", journal(unlucky, crc))

	-- Progress from before the journal (or a cleared journal) is shown at login, finished steps ticked off on the
	-- council's rows.
	useFakeKnightList()
	table.insert(rankTrialQuests.knight, { trialName = "fake_last", trialType = TRIAL_HUNT, huntTarget = "bantha", huntGoal = 1, journalTask = 3 })
	local migrated = newPlayer(JediTrials.COUNCIL_DARK, FACTIONIMPERIAL)
	startOnFirstStep(migrated)
	RankTrials:completeStep(migrated, "fake_hunt")
	migrated.journal = nil
	RankTrials:onPlayerLoggedIn(migrated)
	assert(journal(migrated, crc) == "open active=2 completed=0", journal(migrated, crc))
	RankTrials:completeStep(migrated, "fake_arc")
	migrated.journal = nil
	RankTrials:onPlayerLoggedIn(migrated)
	assert(journal(migrated, crc) == "open active=3 completed=0,2", journal(migrated, crc))

	-- Offered but not begun: the quest shows at login too.
	useFakeKnightList()
	local offered = newPlayer()
	RankTrials:start(offered, "knight")
	offered.journal = nil
	RankTrials:onPlayerLoggedIn(offered)
	assert(journal(offered, crc) == "open active= completed=", journal(offered, crc))

	-- A step with no journal row changes nothing in the journal.
	useFakeKnightList()
	table.insert(rankTrialQuests.knight, 1, { trialName = "unlisted", trialType = TRIAL_HUNT, huntTarget = "bantha", huntGoal = 1 })
	local plain = newPlayer()
	startOnFirstStep(plain)
	assert(journal(plain, crc) == "open active= completed=", journal(plain, crc))

	-- Real lists: every step (and dark variant) has its own row, 0-15, within its rank.
	useRealLists()
	for rankKey, list in pairs(rankTrialQuests) do
		local seen = {}
		for _, step in ipairs(list) do
			for _, task in ipairs({ step.journalTask, step.dark and step.dark.journalTask, step.light and step.light.journalTask }) do
				if (task ~= nil and task ~= false) then
					assert(task >= 0 and task <= 15 and not seen[task], rankKey .. " " .. step.trialName)
					seen[task] = true
				end
			end
			assert(step.journalTask ~= nil, rankKey .. " " .. step.trialName .. " has no journal row")
		end
	end
	for _, trialName in ipairs({ "enemy_soldier" }) do
		assert(findStep("knight", trialName).dark.journalTask == 7)
	end
	assert(findStep("guardian", "high_general").dark.journalTask == 8)
	assert(findStep("guardian", "corvette_officer").dark.journalTask == 9)
end

startsAtFirstStepAndPersistsByName()
completeStepIgnoresWrongName()
variantResolvedFromCouncil()
wrongFactionBlocksPostCouncilSteps()
lastStepUnlocksRankOnce()
huntStepsStillWork()
knightListMatchesSpec()
migratesOldKnightProgressByName()
journalFollowsSteps()
assert(#errors == 0, errors[1])
print("Jedi rank trial tests passed")
