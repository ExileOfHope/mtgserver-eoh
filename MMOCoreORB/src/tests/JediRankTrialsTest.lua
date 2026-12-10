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
function Entity:isInRangeWithObject(other, range)
	return self.zone == other.zone and ((self.x - other.x) ^ 2 + (self.y - other.y) ^ 2) <= range ^ 2
end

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

JediTrials.shrinePlanets = { "naboo" }
JediTrials.forceShrineIds = { naboo = { 101 } }
newEntity({ id = 101, zone = "naboo" })

FakeArc = { started = {}, cleaned = 0 }
function FakeArc:startStep(pPlayer, step) table.insert(self.started, step) end
function FakeArc:cleanup(pPlayer) self.cleaned = self.cleaned + 1 end

local function useFakeKnightList()
	rankTrialQuests.knight = {
		{ trialName = "fake_hunt", trialType = TRIAL_HUNT, huntTarget = "womp_rat", huntGoal = 2 },
		{ trialName = "fake_arc", trialType = TRIAL_ARC, arc = "FakeArc", light = { arcSide = "light" }, dark = { arcSide = "dark" } },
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

startsAtFirstStepAndPersistsByName()
completeStepIgnoresWrongName()
variantResolvedFromCouncil()
wrongFactionBlocksPostCouncilSteps()
lastStepUnlocksRankOnce()
huntStepsStillWork()
assert(#errors == 0, errors[1])
print("Jedi rank trial tests passed")
