-- Run from MMOCoreORB/bin with: lua ../src/tests/JediTrialStepsTest.lua
-- Multi-part rank trial steps. Knight step 5: the Jedi and Sith trial holocrons (use, rewards, drops).

ScreenPlay = {}
function ScreenPlay:new(value)
	return setmetatable(value or {}, { __index = self })
end

package.preload["managers.object.object_manager"] = function() return {} end
package.preload["utils.logger"] = function() return { log = function() end } end

local objects, errors, suis, awards, given = {}, {}, {}, {}, {}
local nextId = 30000

local Entity = {}
Entity.__index = Entity
function Entity:getObjectID() return self.id end
function Entity:getObjectName() return self.objectName end
function Entity:getCustomObjectName() return self.customName or "Test" end
function Entity:setCustomObjectName(name) self.customName = name end
function Entity:getFirstName() return "Test" end
function Entity:getZoneName() return self.zone end
function Entity:getPositionX() return 0 end
function Entity:getPositionY() return 0 end
function Entity:getPositionZ() return 0 end
function Entity:getParentID() return 0 end
function Entity:getPlayerObject() return self end
function Entity:hasSkill(name) return self.skills[name] == true end
function Entity:getFaction() return self.faction or 0 end
function Entity:sendSystemMessage(message) table.insert(self.messages, message) end
function Entity:playMusicMessage() end
function Entity:getSlottedObject(slot) return slot == "inventory" and self.inventory or nil end
function Entity:isContainerFullRecursive() return self.full == true end
function Entity:jediRankPrereqsMet() return true end
function Entity:getTemplateObjectPath() return self.template end
function Entity:isASubChildOf(other) return self.owner == other end
function Entity:destroyObjectFromWorld() self.destroyedFromWorld = true end
function Entity:destroyObjectFromDatabase() self.destroyed = true end
-- The rank-trial journal (tested in JediRankTrialsTest) is not checked here.
for _, method in ipairs({ "activateJournalQuest", "completeJournalQuest", "clearJournalQuest", "activateJournalQuestTask",
	"completeJournalQuestTask", "clearJournalQuestTask" }) do
	Entity[method] = function() end
end
function Entity:isJournalQuestActive() return false end

local function newEntity(values)
	nextId = nextId + 1
	values.id = values.id or nextId
	values.zone = values.zone or "tatooine"
	values.skills, values.data, values.messages = values.skills or {}, {}, {}
	objects[values.id] = setmetatable(values, Entity)
	return values
end

-- A Knight candidate on the holocron step, the four hunts before it done.
local function newHolocronStudent()
	local player = newEntity({ faction = FACTIONREBEL })
	player.inventory = newEntity({})
	player.data["KnightTrials:startedTrials"] = "1"
	player.data["KnightTrials:stepsDone"] = "tusken_raider,ancient_bull_rancor,stintaril_prowler,blurrg_raptor"
	player.data["KnightTrials:currentStep"] = "holocrons"
	return player
end

local function newHolocron(player, side, set, slot)
	return newEntity({ owner = player, template = "object/tangible/loot/creature_loot/collections/jedi_trial_holocron_" .. side .. "_" .. set .. "_" .. slot .. ".iff" })
end

function SceneObject(value) return value end
function CreatureObject(value) return value end
function PlayerObject(value) return value end
function TangibleObject(value) return value end
function LuaObjectMenuResponse(value) return value end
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
function createObserver() end
function dropObserver() end
function giveItem(pInventory, template)
	local item = newEntity({ template = template, parent = pInventory })
	table.insert(given, item)
	return item
end
function awardSkill(player, skill)
	table.insert(awards, skill)
	player.skills[skill] = true
end

SuiEventType = { SET_onClosedOk = 1 }
SuiMessageBox = {
	new = function(play, callback)
		local sui = { play = play, callback = callback }
		return setmetatable(sui, { __index = function(_, key)
			if (key == "setPrompt") then return function(prompt) sui.prompt = prompt end end
			if (key == "sendTo") then return function() table.insert(suis, sui) end end
			return function() end
		end })
	end,
}

KILLEDCREATURE, WAYPOINT_YELLOW, FACTIONREBEL, FACTIONIMPERIAL = 1, 1, 2, 3

dofile("scripts/screenplays/helperfuncs.lua")
dofile("scripts/screenplays/jedi/trialData.lua")
dofile("scripts/screenplays/jedi/jedi_trials.lua")
dofile("scripts/screenplays/jedi/rank_trials.lua")
dofile("scripts/screenplays/jedi/steps/holocron_collection.lua")
dofile("scripts/screenplays/jedi/components/JediHolocronMenuComponent.lua")

local function use(player, item)
	return JediHolocronMenuComponent:handleObjectMenuSelect(item, player, 20)
end

local function studied(player)
	return readScreenPlayData(player, "KnightTrials", "arc:holocrons")
end

local function lastMessage(player)
	return player.messages[#player.messages]
end

local function slotsAndTemplates()
	assert(#JediHolocronCollection.SLOTS == 20)
	local seen = {}
	for _, key in ipairs(JediHolocronCollection.SLOTS) do
		local side = key:match("^(%a+)_[12]_[1-5]$")
		assert(side == "jedi" or side == "sith", key)
		assert(not seen[key])
		seen[key] = true
	end
	assert(JediHolocronCollection:getSlotKey("object/tangible/loot/creature_loot/collections/jedi_trial_holocron_sith_2_4.iff") == "sith_2_4")
	assert(JediHolocronCollection:getSlotKey("object/tangible/loot/creature_loot/collections/jedi_holocron_01.iff") == nil)

	-- The 20 server templates use the stock models and the holocron menu.
	local registered = {}
	local env = setmetatable({
		ObjectTemplates = { addTemplate = function(_, template, path) registered[path] = template end },
	}, { __index = function(_, name)
		if (name:match("^object_tangible_loot_creature_loot_collections_shared_")) then
			return { new = function(_, value) value.base = name; return value end }
		end
		return _G[name]
	end })
	assert(loadfile("scripts/object/custom_content/tangible/loot/creature_loot/collections/jedi_trial_holocrons.lua", "t", env))()
	local count = 0
	for _, key in ipairs(JediHolocronCollection.SLOTS) do
		local side = key:match("^(%a+)_")
		local template = registered[JediHolocronCollection.TEMPLATE_PREFIX .. key .. ".iff"]
		assert(template ~= nil, key)
		assert(template.base == "object_tangible_loot_creature_loot_collections_shared_" .. side .. "_holocron_01")
		assert(template.objectMenuComponent == "JediHolocronMenuComponent")
		count = count + 1
	end
	assert(count == 20)

	local screenplays = io.open("scripts/screenplays/screenplays.lua"):read("a")
	assert(screenplays:find('includeFile("jedi/steps/holocron_collection.lua")', 1, true))
	assert(screenplays:find('includeFile("jedi/components/JediHolocronMenuComponent.lua")', 1, true))

	local includes = io.open("scripts/object/custom_content/tangible/loot/creature_loot/collections/serverobjects.lua"):read("a")
	assert(includes:find('includeFile("custom_content/tangible/loot/creature_loot/collections/jedi_trial_holocrons.lua")', 1, true))
end

local function studyMarksSlotAndDestroysItem()
	local player = newHolocronStudent()
	local menu = { items = {} }
	function menu:addRadialMenuItem(id, _, label) table.insert(self.items, { id = id, label = label }) end
	local item = newHolocron(player, "jedi", 1, 3)
	JediHolocronMenuComponent:fillObjectMenuResponse(item, menu, player)
	assert(menu.items[1].id == 20)

	use(player, item)
	assert(item.destroyed and item.destroyedFromWorld)
	assert(studied(player) == "jedi_1_3")

	-- Someone else's holocron (not in your inventory) can't be studied.
	local stranger = newHolocronStudent()
	local notMine = newHolocron(player, "jedi", 1, 4)
	use(stranger, notMine)
	assert(not notMine.destroyed and studied(stranger) == "")
end

local function duplicateAndOffStepUseKeepItem()
	local player = newHolocronStudent()
	use(player, newHolocron(player, "sith", 2, 5))
	local again = newHolocron(player, "sith", 2, 5)
	assert(JediHolocronCollection:study(player, "sith_2_5") == "duplicate")
	use(player, again)
	assert(not again.destroyed)
	assert(lastMessage(player) == JediHolocronCollection.MSG_DUPLICATE)
	assert(studied(player) == "sith_2_5")

	-- Not on the holocron step: the item stays and nothing is recorded.
	local hunter = newHolocronStudent()
	hunter.data["KnightTrials:stepsDone"] = "tusken_raider"
	hunter.data["KnightTrials:currentStep"] = "ancient_bull_rancor"
	local item = newHolocron(hunter, "jedi", 1, 1)
	assert(JediHolocronCollection:study(hunter, "jedi_1_1") == "off_step")
	use(hunter, item)
	assert(not item.destroyed)
	assert(lastMessage(hunter) == JediHolocronCollection.MSG_OFF_STEP)
	assert(studied(hunter) == "")

	-- A Knight (trial complete) can't use them either.
	local knight = newHolocronStudent()
	knight.data["KnightTrials:completedTrials"] = "1"
	assert(JediHolocronCollection:study(knight, "jedi_1_1") == "off_step")
end

local function studySet(player, set)
	for _, side in ipairs({ "jedi", "sith" }) do
		for slot = 1, 5 do
			use(player, newHolocron(player, side, set, slot))
		end
	end
end

local function setRewardsOnCompletion()
	local player = newHolocronStudent()
	given, awards = {}, {}
	for slot = 1, 5 do
		use(player, newHolocron(player, "jedi", 1, slot))
	end
	for slot = 1, 4 do
		use(player, newHolocron(player, "sith", 1, slot))
	end
	assert(#given == 0)

	-- The tenth piece of set 1 gives the belt, once.
	use(player, newHolocron(player, "sith", 1, 5))
	assert(#given == 1 and given[1].template == "object/tangible/wearables/backpack/fannypack_s01.iff")
	assert(given[1].customName == "Belt of Master Bodo Baas")
	assert(#awards == 0)

	-- Set 2 gives Meditative Discipline on its tenth piece.
	for slot = 1, 5 do
		use(player, newHolocron(player, "sith", 2, slot))
	end
	for slot = 1, 4 do
		use(player, newHolocron(player, "jedi", 2, slot))
	end
	assert(#awards == 0)
	use(player, newHolocron(player, "jedi", 2, 5))
	assert(#awards == 1 and awards[1] == "force_trial_meditative_discipline")
	assert(#given == 1)

	-- A full inventory holds back the piece that would complete set 1, so the belt isn't lost.
	local crowded = newHolocronStudent()
	given = {}
	for slot = 1, 5 do
		use(crowded, newHolocron(crowded, "jedi", 1, slot))
	end
	for slot = 1, 4 do
		use(crowded, newHolocron(crowded, "sith", 1, slot))
	end
	crowded.inventory.full = true
	local last = newHolocron(crowded, "sith", 1, 5)
	use(crowded, last)
	assert(not last.destroyed and #given == 0)
	assert(not studied(crowded):find("sith_1_5", 1, true))
	crowded.inventory.full = false
	use(crowded, last)
	assert(last.destroyed and #given == 1)
end

local function stepCompletesAfterAll20()
	local player = newHolocronStudent()
	studySet(player, 1)
	assert(RankTrials:getCurrentStep(player).trialName == "holocrons")
	studySet(player, 2)
	assert(RankTrials:isStepDone(player, "knight", "holocrons"))
	assert(RankTrials:getCurrentStep(player).trialName == "light_or_dark")
	assert(#HelperFuncs:splitString(studied(player), ",") == 20)
end

-- Studied holocrons stay learned through a reset of the Knight trial (lost eligibility, or a lost title restarting
-- it). With all 20 studied, reaching the step again moves straight past it: every use would be a duplicate, so the
-- step could never finish. Part-way, the step begins as usual with the pieces already studied.
local function backOnTheTrial(player)
	player.data["KnightTrials:startedTrials"] = "1"
	player.data["KnightTrials:stepsDone"] = "tusken_raider,ancient_bull_rancor,stintaril_prowler,blurrg_raptor"
	RankTrials:startNextStep(player)
end

local function studiedHolocronsSurviveAReset()
	local player = newHolocronStudent()
	studySet(player, 1)
	studySet(player, 2)
	RankTrials:resetTrial(player, "knight")
	assert(#HelperFuncs:splitString(studied(player), ",") == 20)
	backOnTheTrial(player)
	assert(RankTrials:isStepDone(player, "knight", "holocrons"))
	assert(RankTrials:getCurrentStep(player).trialName == "light_or_dark")

	local partial = newHolocronStudent()
	studySet(partial, 1)
	RankTrials:resetTrial(partial, "knight")
	backOnTheTrial(partial)
	assert(RankTrials:getCurrentStep(partial).trialName == "holocrons")
	assert(#HelperFuncs:splitString(studied(partial), ",") == 10)
end

-- Every source mobile carries its side's tier group at the tier's chance.
local SOURCES = {
	{ "dathomir/nightsister_initiate", "sith", 1 }, { "dathomir/nightsister_rancor_tamer", "sith", 1 },
	{ "dathomir/nightsister_outcast", "sith", 1 }, { "dathomir/nightsister_protector", "sith", 2 },
	{ "thug/dark_adept", "sith", 2 }, { "thug/dark_jedi_knight", "sith", 3 },
	{ "dantooine/novice_force_mystic", "jedi", 1 }, { "dantooine/forsaken_force_drifter", "jedi", 1 },
	{ "dantooine/force_sensitive_renegade", "jedi", 1 }, { "dantooine/force_trained_archaist", "jedi", 1 },
	{ "dantooine/feral_force_wielder", "jedi", 2 }, { "dantooine/force_crystal_hunter", "jedi", 2 },
}
local TIER_CHANCE = { 200000, 400000, 1000000 }
local TIER_WEIGHTS = { { 30, 25, 20, 15, 10 }, { 20, 20, 20, 20, 20 }, { 10, 15, 20, 25, 30 } }

local function dropTierAssignment()
	local mobileEnv = setmetatable({
		merge = function() return {} end,
		Creature = { new = function(_, value) return value end },
		CreatureTemplates = { addCreatureTemplate = function(_, template, name) mobileEnv_captured = { template = template, name = name } end },
	}, { __index = function() return 0 end })

	for _, source in ipairs(SOURCES) do
		local path, side, tier = source[1], source[2], source[3]
		mobileEnv_captured = nil
		assert(loadfile("scripts/mobile/" .. path .. ".lua", "t", mobileEnv))()
		local template = mobileEnv_captured.template
		local found = nil
		for _, collection in ipairs(template.lootGroups) do
			for _, group in ipairs(collection.groups) do
				if (group.group:match("^holocrons_")) then
					assert(found == nil, path .. " carries two holocron groups")
					found = { group = group.group, chance = group.chance, lootChance = collection.lootChance, alone = #collection.groups == 1 }
				end
			end
		end
		assert(found ~= nil, path)
		assert(found.group == "holocrons_" .. side .. "_t" .. tier, path .. " has " .. found.group)
		assert(found.chance == 10000000 and found.alone and found.lootChance == TIER_CHANCE[tier], path)
	end

	-- Each tier group holds its side's ten holocrons, both sets alike, weighted by slot.
	local groups, items = {}, {}
	function addLootGroupTemplate(name, group) groups[name] = group end
	function addLootItemTemplate(name, item) items[name] = item end
	for _, side in ipairs({ "jedi", "sith" }) do
		for set = 1, 2 do
			for slot = 1, 5 do
				local name = string.format("%s_holocron_%02d_%02d", side, set, slot)
				dofile("scripts/loot/items/jedi_trials/" .. name .. ".lua")
				local item = items[name]
				assert(item ~= nil, name)
				assert(item.directObjectTemplate == JediHolocronCollection.TEMPLATE_PREFIX .. side .. "_" .. set .. "_" .. slot .. ".iff")
				local title = side == "jedi" and "Jedi" or "Sith"
				assert(item.customObjectName == "Strange " .. title .. " Holocron " .. slot .. "/5")
				assert(item.customizationStringNames[1] == "/private/index_color_1")
				assert(item.customizationValues[1][1] == JediHolocronCollection.COLORS[set][slot])
			end
		end
		for tier = 1, 3 do
			local name = "holocrons_" .. side .. "_t" .. tier
			dofile("scripts/loot/groups/jedi_trials/" .. name .. ".lua")
			local group = groups[name]
			assert(group ~= nil and #group.lootItems == 10, name)
			local total = 0
			for _, entry in ipairs(group.lootItems) do
				local set, slot = entry.itemTemplate:match("^" .. side .. "_holocron_0(%d)_0(%d)$")
				assert(set ~= nil, entry.itemTemplate)
				assert(entry.weight == TIER_WEIGHTS[tier][tonumber(slot)] * 50000, entry.itemTemplate)
				total = total + entry.weight
			end
			assert(total == 10000000, name)
		end
	end

	local itemList = io.open("scripts/loot/items.lua"):read("a")
	local groupList = io.open("scripts/loot/groups.lua"):read("a")
	assert(itemList:find('includeFile("items/jedi_trials/jedi_holocron_01_01.lua")', 1, true))
	assert(itemList:find('includeFile("items/jedi_trials/sith_holocron_02_05.lua")', 1, true))
	assert(groupList:find('includeFile("groups/jedi_trials/holocrons_sith_t3.lua")', 1, true))
end

slotsAndTemplates()
studyMarksSlotAndDestroysItem()
duplicateAndOffStepUseKeepItem()
setRewardsOnCompletion()
stepCompletesAfterAll20()
studiedHolocronsSurviveAReset()
dropTierAssignment()
assert(#errors == 0, errors[1])
print("Jedi trial step tests passed")
