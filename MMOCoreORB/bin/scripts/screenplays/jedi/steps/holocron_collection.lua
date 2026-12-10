-- Knight step 5: study the 20 trial holocrons, five Jedi and five Sith pieces in each of two sets. The pieces drop
-- from Force-using enemies (loot/groups/jedi_trials). Studied pieces are kept by slot key ("jedi_1_3") in
-- KnightTrials arc:holocrons. Finishing set 1 gives the Belt of Master Bodo Baas, finishing set 2 the Meditative
-- Discipline skill, and all 20 complete the step. Studying only needs the step to be current, so a player migrated
-- onto it from the old Knight trial can study without the step having been started.
JediHolocronCollection = ScreenPlay:new {
	STEP_NAME = "holocrons",
	DATA_NAME = "KnightTrials",
	DATA_KEY = "arc:holocrons",
	TEMPLATE_PREFIX = "object/tangible/loot/creature_loot/collections/jedi_trial_holocron_",

	SIDES = { "jedi", "sith" },
	SET_COUNT = 2,
	SLOT_COUNT = 5,

	-- index_color_1 per set and slot, from NGE item_stats.tab (the same for the Jedi and Sith pieces).
	COLORS = { { 2, 10, 8, 31, 4 }, { 30, 25, 17, 20, 14 } },

	BELT_TEMPLATE = "object/tangible/wearables/backpack/fannypack_s01.iff",
	BELT_NAME = "Belt of Master Bodo Baas",
	MEDITATIVE_SKILL = "force_trial_meditative_discipline",

	MSG_STUDIED = "You study the holocron, and its knowledge becomes part of you.",
	MSG_DUPLICATE = "You have already studied this holocron.",
	MSG_OFF_STEP = "The holocron's knowledge is closed to you. It opens only to a Jedi on the Knight trials' holocron step.",
	MSG_NO_ROOM = "Make room in your inventory before studying the last holocron of this set.",
	MSG_BELT = "With the first set of holocrons studied, you receive the Belt of Master Bodo Baas.",
	MSG_MEDITATIVE = "With the second set of holocrons studied, you have learned Meditative Discipline.",
}

JediHolocronCollection.SLOTS = {}

for _, side in ipairs(JediHolocronCollection.SIDES) do
	for set = 1, JediHolocronCollection.SET_COUNT do
		for slot = 1, JediHolocronCollection.SLOT_COUNT do
			table.insert(JediHolocronCollection.SLOTS, side .. "_" .. set .. "_" .. slot)
		end
	end
end

-- "jedi_1_3" for a trial holocron's template path, nil for anything else.
function JediHolocronCollection:getSlotKey(templatePath)
	if (templatePath == nil) then
		return nil
	end

	local key = string.match(templatePath, "^" .. self.TEMPLATE_PREFIX .. "(%a+_%d_%d)%.iff$")

	if (key == nil or not HelperFuncs:tableContainsValue(self.SLOTS, key)) then
		return nil
	end

	return key
end

function JediHolocronCollection:getStudied(pPlayer)
	local studied = readScreenPlayData(pPlayer, self.DATA_NAME, self.DATA_KEY)

	if (studied == nil or studied == "") then
		return {}
	end

	return HelperFuncs:splitString(studied, ",")
end

function JediHolocronCollection:isOnStep(pPlayer)
	local step = RankTrials:getCurrentStep(pPlayer)

	return step ~= nil and step.trialName == self.STEP_NAME
end

function JediHolocronCollection:isSetComplete(studied, set)
	for _, side in ipairs(self.SIDES) do
		for slot = 1, self.SLOT_COUNT do
			if (not HelperFuncs:tableContainsValue(studied, side .. "_" .. set .. "_" .. slot)) then
				return false
			end
		end
	end

	return true
end

-- Records a studied piece. Returns "studied", "duplicate", "off_step", or "no_room" when the piece would finish set
-- 1 and the inventory has no room for the belt. Only "studied" consumes the holocron.
function JediHolocronCollection:study(pPlayer, slotKey)
	if (pPlayer == nil or not self:isOnStep(pPlayer)) then
		CreatureObject(pPlayer):sendSystemMessage(self.MSG_OFF_STEP)
		return "off_step"
	end

	local studied = self:getStudied(pPlayer)

	if (HelperFuncs:tableContainsValue(studied, slotKey)) then
		CreatureObject(pPlayer):sendSystemMessage(self.MSG_DUPLICATE)
		return "duplicate"
	end

	local set = tonumber(string.match(slotKey, "_(%d)_%d$"))
	local wasComplete = self:isSetComplete(studied, set)
	table.insert(studied, slotKey)
	local finishesSet = not wasComplete and self:isSetComplete(studied, set)

	if (finishesSet and set == 1) then
		local pInventory = SceneObject(pPlayer):getSlottedObject("inventory")

		if (pInventory == nil or SceneObject(pInventory):isContainerFullRecursive()) then
			CreatureObject(pPlayer):sendSystemMessage(self.MSG_NO_ROOM)
			return "no_room"
		end
	end

	writeScreenPlayData(pPlayer, self.DATA_NAME, self.DATA_KEY, table.concat(studied, ","))
	CreatureObject(pPlayer):sendSystemMessage(self.MSG_STUDIED .. " (" .. #studied .. " of " .. #self.SLOTS .. ")")

	if (finishesSet) then
		self:giveSetReward(pPlayer, set)
	end

	if (#studied >= #self.SLOTS) then
		RankTrials:completeStep(pPlayer, self.STEP_NAME)
	end

	return "studied"
end

function JediHolocronCollection:giveSetReward(pPlayer, set)
	if (set == 1) then
		local pInventory = SceneObject(pPlayer):getSlottedObject("inventory")
		local pBelt = giveItem(pInventory, self.BELT_TEMPLATE, -1)

		if (pBelt == nil) then
			printLuaError("JediHolocronCollection: failed to give the holocron belt to " .. SceneObject(pPlayer):getObjectID())
			return
		end

		SceneObject(pBelt):setCustomObjectName(self.BELT_NAME)
		CreatureObject(pPlayer):sendSystemMessage(self.MSG_BELT)
	elseif (set == 2) then
		awardSkill(pPlayer, self.MEDITATIVE_SKILL)
		CreatureObject(pPlayer):sendSystemMessage(self.MSG_MEDITATIVE)
	end
end

-- Arc contract. Studying needs no setup; the step is told by its popup. Studied pieces stay learned through a
-- reset of the trial, so a player who studied all 20 before moves straight on (every use would be a duplicate).
function JediHolocronCollection:startStep(pPlayer, step)
	if (#self:getStudied(pPlayer) >= #self.SLOTS) then
		RankTrials:completeStep(pPlayer, self.STEP_NAME)
	end
end

function JediHolocronCollection:cleanup(pPlayer)
end
