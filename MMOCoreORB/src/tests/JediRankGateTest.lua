-- Run from MMOCoreORB/bin with: lua ../src/tests/JediRankGateTest.lua
-- Jedi rank gates: title learning, skill-drop protection, login revocation and trial eligibility.

ScreenPlay = {}
function ScreenPlay:new(value)
	return setmetatable(value or {}, { __index = self })
end

package.preload["managers.jedi.jedi_manager"] = function() return ScreenPlay end
package.preload["utils.logger"] = function() return { log = function() end } end
package.preload["managers.quest.quest_manager"] = function() return {} end

local errors = {}
function registerScreenPlay() end
function printLuaError(message) table.insert(errors, message) end
function SceneObject(value) return value end
function CreatureObject(value) return value end
function PlayerObject(value) return value end
function readData() return 0 end
function readScreenPlayData(player, namespace, key) return player.data[namespace .. ":" .. key] or "" end
function writeScreenPlayData(player, namespace, key, value) player.data[namespace .. ":" .. key] = tostring(value) end

RankTrials = { onPlayerLoggedIn = function() end, migrateLegacyKnight = function() end }
PadawanTrials = { onPlayerLoggedIn = function() end }

local THRESHOLDS = { [3] = 125, [4] = 175, [5] = 225 }

local Player = {}
Player.__index = Player
function Player:getObjectID() return self.id end
function Player:hasSkill(name) return self.skills[name] == true end
function Player:sendSystemMessage(message) table.insert(self.messages, message) end
function Player:getScreenPlayState() return 0 end
function Player:hasScreenPlayState() return false end
function Player:getForceSensitiveSkillCount() return 0 end
function Player:getPlayerObject() return self end
function Player:getFrsCouncil() return 1 end
function Player:getSlottedObject(slot) return slot == "inventory" and self.inventory or self.slots[slot] end
function Player:hasSchematic(path) return self.schematics[path] == true end

-- Mirrors SkillManager::abilityMap: addAbility grants only names the server's skills.iff grants.
ABILITY_MAP = { forceMeditate = true, forceRecovery = true }
function Player:hasAbility(name) return self.abilities[name] == true end
function Player:addAbility(name) self.abilityCalls = self.abilityCalls + 1; if ABILITY_MAP[name] then self.abilities[name] = true end end
function Player:removeAbility(name) self.abilityCalls = self.abilityCalls + 1; self.abilities[name] = nil end

-- Mirrors PlayerObjectImplementation::removeRewardedSchematic: the whole list is rebuilt from held skills.
local GEN5_BY_SKILL = {
	force_trial_saber_onehand_gen5 = "object/draft_schematic/weapon/lightsaber/lightsaber_one_hand_gen5.iff",
	force_trial_saber_twohand_gen5 = "object/draft_schematic/weapon/lightsaber/lightsaber_two_hand_gen5.iff",
	force_trial_saber_polearm_gen5 = "object/draft_schematic/weapon/lightsaber/lightsaber_polearm_gen5.iff",
}
function Player:removeRewardedSchematic(path, notifyClient)
	self.rebuilds = self.rebuilds + 1
	self.schematics = {}
	for skill, schematic in pairs(GEN5_BY_SKILL) do
		if (self.skills[skill]) then
			self.schematics[schematic] = true
		end
	end
end

local Item = {}
Item.__index = Item
function Item:getTemplateObjectPath() return self.template end
local function newItem(template) return setmetatable({ template = template }, Item) end

local Inventory = {}
Inventory.__index = Inventory
function Inventory:isContainerFullRecursive() return self.full == true end

function giveItem(pInventory, template) table.insert(pInventory.items, newItem(template)) end
function getContainerObjectByTemplate(pContainer, template)
	for _, item in ipairs(pContainer.items) do
		if (item.template == template) then
			return item
		end
	end
	return nil
end

-- Mirrors SkillManager::surrenderSkill: a skill another held skill requires can't be dropped.
function Player:surrenderSkill(name)
	if (name == "force_title_jedi_rank_04" and self.skills.force_title_jedi_master) then
		return
	end
	self.skills[name] = nil
	table.insert(self.surrendered, name)
end

-- Mirrors SkillManager::jediRankPrereqsMet (tested in JediRankRequirementsTest.cpp).
function Player:jediRankPrereqsMet(rank, skillToDrop)
	local points, masterBoxes = 0, 0
	for name, value in pairs(self.boxes) do
		if (name ~= skillToDrop) then
			points = points + value
			if (string.match(name, "^force_discipline_.*_master$")) then
				masterBoxes = masterBoxes + 1
			end
		end
	end
	local needed = THRESHOLDS[rank]
	return needed ~= nil and points >= needed and (rank ~= 5 or masterBoxes > 0)
end

local TITLES = {
	padawan = { "force_title_jedi_novice", "force_title_jedi_rank_01", "force_title_jedi_rank_02" },
	knight = { "force_title_jedi_rank_03" },
	guardian = { "force_title_jedi_rank_04" },
	master = { "force_title_jedi_master" },
}
local ORDER = { "padawan", "knight", "guardian", "master" }
local MASTER_BOXES = { "force_discipline_light_saber_master", "force_discipline_healing_master" }

-- rank: highest title held; points: Jedi points, including a 2-point tier-4 box and one point per master box;
-- trials: completed rank trials, e.g. { "knight", "guardian" }.
local nextId = 100
local function newPlayer(values)
	nextId = nextId + 1
	local player = setmetatable({ id = nextId, skills = { force_rank_light_novice = true }, boxes = {}, data = {}, messages = {}, surrendered = {},
		slots = {}, schematics = {}, rebuilds = 0, abilities = {}, abilityCalls = 0, inventory = setmetatable({ items = {} }, Inventory) }, Player)
	player.data["JediTrials:JediCouncil"] = tostring(values.council or 1)

	for _, key in ipairs(ORDER) do
		for _, title in ipairs(TITLES[key]) do
			player.skills[title] = true
		end
		if (key == values.rank) then
			break
		end
	end

	local masterBoxes = values.masterBoxes or 0
	player.boxes.force_discipline_light_saber_one_hand_04 = 2
	for i = 1, masterBoxes do
		player.boxes[MASTER_BOXES[i]] = 1
	end
	player.boxes.force_discipline_enhancements_filler_01 = values.points - 2 - masterBoxes

	local namespaces = { knight = "KnightTrials", guardian = "GuardianTrials", master = "MasterTrials" }
	for _, trial in ipairs(values.trials or {}) do
		player.data[namespaces[trial] .. ":completedTrials"] = "1"
	end

	return player
end

dofile("scripts/screenplays/jedi/jedi_trials.lua")
dofile("scripts/managers/jedi/village_jedi_manager.lua")
dofile("scripts/screenplays/jedi/components/ForceShrineMenuComponent.lua")

local ROBE = "object/tangible/wearables/robe/"
local SCHEMATIC = "object/draft_schematic/weapon/lightsaber/lightsaber_"

-- Loads an object template file and returns the table it registers.
local function loadTemplate(path)
	local captured
	local env = setmetatable({ ObjectTemplates = { addTemplate = function(_, template) captured = template end } }, {
		__index = function(_, key)
			if (type(key) == "string" and string.match(key, "^object_")) then
				return { new = function(_, value) return value end }
			end
			return _G[key]
		end,
	})
	assert(loadfile(path, "t", env))()
	assert(captured ~= nil, "no template registered in " .. path)
	return captured
end

local function joined(list) return table.concat(list, ",") end

local function canLearnRefusesTitlesWithoutTrial()
	local knight = newPlayer({ rank = "knight", points = 175, trials = { "knight" } })
	assert(VillageJediManager:canLearnSkill(knight, "force_title_jedi_rank_04") == false, "Guardian title needs the Guardian trial")
	knight.data["GuardianTrials:completedTrials"] = "1"
	assert(VillageJediManager:canLearnSkill(knight, "force_title_jedi_rank_04") == true, "Guardian title after the trial at 175 points")

	local lowKnight = newPlayer({ rank = "knight", points = 174, trials = { "knight", "guardian" } })
	assert(VillageJediManager:canLearnSkill(lowKnight, "force_title_jedi_rank_04") == false, "Guardian title needs 175 points")

	local guardian = newPlayer({ rank = "guardian", points = 225, masterBoxes = 1, trials = { "knight", "guardian" } })
	assert(VillageJediManager:canLearnSkill(guardian, "force_title_jedi_master") == false, "Master title needs the Master trial")
	guardian.data["MasterTrials:completedTrials"] = "1"
	assert(VillageJediManager:canLearnSkill(guardian, "force_title_jedi_master") == true, "Master title after the trial")

	local noMasterBox = newPlayer({ rank = "guardian", points = 300, trials = { "knight", "guardian", "master" } })
	assert(VillageJediManager:canLearnSkill(noMasterBox, "force_title_jedi_master") == false, "Master title needs a master box")

	-- Knight is unchanged: points only (the Knight unlock writes its completion flag after the award).
	local padawan = newPlayer({ rank = "padawan", points = 125 })
	assert(VillageJediManager:canLearnSkill(padawan, "force_title_jedi_rank_03") == true, "Knight title at 125 points")
	local lowPadawan = newPlayer({ rank = "padawan", points = 124 })
	assert(VillageJediManager:canLearnSkill(lowPadawan, "force_title_jedi_rank_03") == false, "Knight title needs 125 points")
end

local function refusesDropBelowEachRank()
	local tierFour = "force_discipline_light_saber_one_hand_04"

	assert(VillageJediManager:canSurrenderSkill(newPlayer({ rank = "knight", points = 125 }), tierFour) == false, "Knight can't drop below 125")
	assert(VillageJediManager:canSurrenderSkill(newPlayer({ rank = "knight", points = 127 }), tierFour) == true, "Knight can drop to 125")

	assert(VillageJediManager:canSurrenderSkill(newPlayer({ rank = "guardian", points = 175 }), tierFour) == false, "Guardian can't drop below 175")
	assert(VillageJediManager:canSurrenderSkill(newPlayer({ rank = "guardian", points = 177 }), tierFour) == true, "Guardian can drop to 175")

	assert(VillageJediManager:canSurrenderSkill(newPlayer({ rank = "master", points = 225, masterBoxes = 1 }), tierFour) == false, "Master can't drop below 225")
	assert(VillageJediManager:canSurrenderSkill(newPlayer({ rank = "master", points = 300, masterBoxes = 1 }), "force_discipline_light_saber_master") == false, "Master can't drop the only master box")
	assert(VillageJediManager:canSurrenderSkill(newPlayer({ rank = "master", points = 300, masterBoxes = 2 }), "force_discipline_light_saber_master") == true, "Master can drop one of two master boxes")

	assert(VillageJediManager:canSurrenderSkill(newPlayer({ rank = "padawan", points = 50 }), tierFour) == true, "Padawan drops freely")
end

local function loginRevokesUntrialedTitles()
	local master = newPlayer({ rank = "master", points = 300, masterBoxes = 1, trials = { "knight" } })
	JediTrials:onPlayerLoggedIn(master)
	assert(not master:hasSkill("force_title_jedi_master"), "untrialed Master title removed")
	assert(not master:hasSkill("force_title_jedi_rank_04"), "untrialed Guardian title removed")
	assert(master:hasSkill("force_title_jedi_rank_03"), "Knight title kept")
	assert(master.surrendered[1] == "force_title_jedi_master" and master.surrendered[2] == "force_title_jedi_rank_04", "Master dropped before Guardian")
	assert(#master.messages == 2, "player told about each removed title")

	local guardianOnly = newPlayer({ rank = "master", points = 300, masterBoxes = 1, trials = { "knight", "guardian" } })
	JediTrials:onPlayerLoggedIn(guardianOnly)
	assert(not guardianOnly:hasSkill("force_title_jedi_master"), "untrialed Master title removed")
	assert(guardianOnly:hasSkill("force_title_jedi_rank_04"), "trialed Guardian title kept")

	local knight = newPlayer({ rank = "knight", points = 125, trials = { "knight" } })
	JediTrials:onPlayerLoggedIn(knight)
	assert(knight:hasSkill("force_title_jedi_rank_03") and #knight.surrendered == 0, "trialed Knight keeps everything")

	local full = newPlayer({ rank = "master", points = 300, masterBoxes = 1, trials = { "knight", "guardian", "master" } })
	JediTrials:onPlayerLoggedIn(full)
	assert(full:hasSkill("force_title_jedi_master") and #full.surrendered == 0, "fully trialed Master keeps everything")
end

local function eligibilityChain()
	assert(JediTrials:isEligibleForRankTrial(newPlayer({ rank = "knight", points = 175, trials = { "knight" } }), "guardian") == true, "Guardian: Knight + trial + 175")
	assert(JediTrials:isEligibleForRankTrial(newPlayer({ rank = "knight", points = 174, trials = { "knight" } }), "guardian") == false, "Guardian: 174 points")
	assert(JediTrials:isEligibleForRankTrial(newPlayer({ rank = "knight", points = 175 }), "guardian") == false, "Guardian: Knight trial not completed")
	assert(JediTrials:isEligibleForRankTrial(newPlayer({ rank = "padawan", points = 300 }), "guardian") == false, "Guardian: not a Knight")
	assert(JediTrials:isEligibleForRankTrial(newPlayer({ rank = "guardian", points = 300, trials = { "knight", "guardian" } }), "guardian") == false, "Guardian: already done")

	assert(JediTrials:isEligibleForRankTrial(newPlayer({ rank = "guardian", points = 225, masterBoxes = 1, trials = { "knight", "guardian" } }), "master") == true, "Master: Guardian + trial + 225 + master box")
	assert(JediTrials:isEligibleForRankTrial(newPlayer({ rank = "guardian", points = 300, trials = { "knight", "guardian" } }), "master") == false, "Master: no master box")
	assert(JediTrials:isEligibleForRankTrial(newPlayer({ rank = "guardian", points = 224, masterBoxes = 1, trials = { "knight", "guardian" } }), "master") == false, "Master: 224 points")
	assert(JediTrials:isEligibleForRankTrial(newPlayer({ rank = "guardian", points = 300, masterBoxes = 1, trials = { "knight" } }), "master") == false, "Master: Guardian trial not completed")
	assert(JediTrials:isEligibleForRankTrial(newPlayer({ rank = "knight", points = 300, masterBoxes = 1, trials = { "knight", "guardian" } }), "master") == false, "Master: not a Guardian")
	assert(JediTrials:isEligibleForRankTrial(newPlayer({ rank = "master", points = 300, masterBoxes = 1, trials = { "knight", "guardian", "master" } }), "master") == false, "Master: already done")

	assert(JediTrials:getHeldRankKey(newPlayer({ rank = "padawan", points = 50 })) == nil, "Padawan holds no rank")
	assert(JediTrials:getHeldRankKey(newPlayer({ rank = "guardian", points = 175 })) == "guardian", "highest title wins")
end

local function recoverableRobesFollowHeldRank()
	local function robes(player) return joined(ForceShrineMenuComponent:getRecoverableRobes(player)) end
	local padawan = ROBE .. "robe_jedi_padawan.iff"

	assert(robes(newPlayer({ rank = "padawan", points = 50 })) == padawan, "Padawan: Padawan robe only")
	assert(robes(newPlayer({ rank = "knight", points = 125, council = 1 })) == joined({ padawan, ROBE .. "robe_jedi_light_s01.iff" }), "light Knight")
	assert(robes(newPlayer({ rank = "guardian", points = 175, council = 2 })) == joined({ padawan, ROBE .. "robe_jedi_dark_s01.iff", ROBE .. "robe_jedi_dark_s02.iff", ROBE .. "robe_jedi_dark_s03.iff" }), "dark Guardian")

	local lightMaster = { padawan }
	for tier = 1, 5 do
		table.insert(lightMaster, ROBE .. "robe_jedi_light_s0" .. tier .. ".iff")
	end
	local master = newPlayer({ rank = "master", points = 300, masterBoxes = 1, council = 1 })
	assert(robes(master) == joined(lightMaster), "light Master without the cloak")
	master.data["MasterTrials:cloakEarned"] = "1"
	table.insert(lightMaster, ROBE .. "robe_s33.iff")
	assert(robes(master) == joined(lightMaster), "light Master with the Shatterpoint Cloak")

	local darkMaster = newPlayer({ rank = "master", points = 300, masterBoxes = 1, council = 2 })
	darkMaster.data["MasterTrials:cloakEarned"] = "1"
	local darkList = ForceShrineMenuComponent:getRecoverableRobes(darkMaster)
	assert(darkList[#darkList] == ROBE .. "robe_s32.iff", "dark Master gets the Cloak of Hate")
end

local function recoverGivesOnlyMissingRobes()
	local guardian = newPlayer({ rank = "guardian", points = 175, council = 2 })
	table.insert(guardian.inventory.items, newItem(ROBE .. "robe_jedi_dark_s02.iff"))
	guardian.slots.chest1 = newItem(ROBE .. "robe_jedi_dark_s01.iff")

	ForceShrineMenuComponent:recoverRobe(guardian)
	local given = {}
	for i = 2, #guardian.inventory.items do
		table.insert(given, guardian.inventory.items[i].template)
	end
	assert(joined(given) == joined({ ROBE .. "robe_jedi_padawan.iff", ROBE .. "robe_jedi_dark_s03.iff" }), "only the missing robes are given")

	local count = #guardian.inventory.items
	ForceShrineMenuComponent:recoverRobe(guardian)
	assert(#guardian.inventory.items == count, "nothing given twice")

	local hooded = newPlayer({ rank = "master", points = 300, masterBoxes = 1, council = 1 })
	hooded.data["MasterTrials:cloakEarned"] = "1"
	hooded.slots.cloak = newItem(ROBE .. "robe_s33_h1.iff")
	ForceShrineMenuComponent:recoverRobe(hooded)
	for _, item in ipairs(hooded.inventory.items) do
		assert(item.template ~= ROBE .. "robe_s33.iff", "a hood-up cloak counts as owned")
	end

	local full = newPlayer({ rank = "knight", points = 125 })
	full.inventory.full = true
	ForceShrineMenuComponent:recoverRobe(full)
	assert(#full.inventory.items == 0 and full.messages[#full.messages] == "@jedi_spam:inventory_full_jedi_robe", "full inventory")
end

local function robeTemplatesRequireTitles()
	local expected = { robe_jedi_padawan = { "force_title_jedi_rank_02" } }
	for side, novice in pairs({ light = "force_rank_light_novice", dark = "force_rank_dark_novice" }) do
		expected["robe_jedi_" .. side .. "_s01"] = { "force_title_jedi_rank_03", novice }
		expected["robe_jedi_" .. side .. "_s02"] = { "force_title_jedi_rank_04", novice }
		expected["robe_jedi_" .. side .. "_s03"] = { "force_title_jedi_rank_04", novice }
		expected["robe_jedi_" .. side .. "_s04"] = { "force_title_jedi_master", novice }
		expected["robe_jedi_" .. side .. "_s05"] = { "force_title_jedi_master", novice }
	end
	for name, certs in pairs(expected) do
		local template = loadTemplate("scripts/object/tangible/wearables/robe/" .. name .. ".lua")
		assert(joined(template.certificationsRequired) == joined(certs), name .. ": " .. joined(template.certificationsRequired))
	end
	for _, name in ipairs({ "robe_s32", "robe_s32_h1", "robe_s33", "robe_s33_h1" }) do
		local template = loadTemplate("scripts/object/custom_content/tangible/wearables/robe/" .. name .. ".lua")
		assert(joined(template.certificationsRequired) == "force_title_jedi_master", name)
	end
end

local function gen5SabersRequireGen5Certs()
	local found = 0
	for path in io.popen('find scripts/object -name "sword_lightsaber_*gen5*.lua" | sort'):lines() do
		local kind = (string.find(path, "one_handed") and "onehand") or (string.find(path, "two_handed") and "twohand") or (string.find(path, "polearm") and "polearm")
		assert(kind ~= nil, path)
		local template = loadTemplate(path)
		assert(joined(template.certificationsRequired) == "cert_" .. kind .. "lightsaber_gen5", path .. ": " .. joined(template.certificationsRequired))
		found = found + 1
	end
	assert(found == 14, "expected 14 gen-5 saber templates, found " .. found)
end

local function staleGen5SchematicsRemovedAtLogin()
	local knight = newPlayer({ rank = "knight", points = 125, trials = { "knight" } })
	knight.skills.force_trial_saber_twohand_gen5 = true
	for _, kind in ipairs({ "one_hand", "two_hand", "polearm" }) do
		knight.schematics[SCHEMATIC .. kind .. "_gen5.iff"] = true
	end
	JediTrials:onPlayerLoggedIn(knight)
	assert(not knight:hasSchematic(SCHEMATIC .. "one_hand_gen5.iff") and not knight:hasSchematic(SCHEMATIC .. "polearm_gen5.iff"), "untrialed gen-5 schematics removed")
	assert(knight:hasSchematic(SCHEMATIC .. "two_hand_gen5.iff"), "trialed gen-5 schematic kept")
	assert(knight.rebuilds == 1, "one rebuild clears every stale entry")

	local earned = newPlayer({ rank = "knight", points = 125, trials = { "knight" } })
	for skill, schematic in pairs(GEN5_BY_SKILL) do
		earned.skills[skill] = true
		earned.schematics[schematic] = true
	end
	JediTrials:onPlayerLoggedIn(earned)
	assert(earned.rebuilds == 0, "no rebuild when every gen-5 schematic is earned")
end

local ENHANCER_SKILL = "force_discipline_enhancements_synergy_04"
local VISION_SKILL = "force_trial_meditative_discipline"

local function newKnight()
	return newPlayer({ rank = "knight", points = 125, trials = { "knight" } })
end

-- Force Synergy IV now grants Force Recovery and the trial reward grants Force Meditate; Core3 keeps each character's
-- ability list, so login moves the abilities of characters made before the split.
local function meditationAbilitiesResyncAtLogin()
	local enhancer = newKnight()
	enhancer.skills[ENHANCER_SKILL] = true
	enhancer.abilities.forceMeditate = true
	JediTrials:onPlayerLoggedIn(enhancer)
	assert(enhancer:hasAbility("forceRecovery") and not enhancer:hasAbility("forceMeditate"), "Enhancer moves to Force Recovery")

	local holder = newKnight()
	holder.skills[VISION_SKILL] = true
	JediTrials:onPlayerLoggedIn(holder)
	assert(holder:hasAbility("forceMeditate") and not holder:hasAbility("forceRecovery"), "trial holder gets Force Meditate")

	local both = newKnight()
	both.skills[ENHANCER_SKILL] = true
	both.skills[VISION_SKILL] = true
	both.abilities.forceMeditate = true
	JediTrials:onPlayerLoggedIn(both)
	assert(both:hasAbility("forceMeditate") and both:hasAbility("forceRecovery"), "holder with Synergy IV keeps both")

	local stray = newKnight()
	stray.abilities.forceMeditate = true
	JediTrials:onPlayerLoggedIn(stray)
	assert(not stray:hasAbility("forceMeditate"), "Force Meditate without the trial reward removed")

	for _, player in ipairs({ enhancer, holder, both, stray }) do
		local calls = player.abilityCalls
		JediTrials:onPlayerLoggedIn(player)
		assert(player.abilityCalls == calls, "second login changes nothing")
	end

	local plain = newKnight()
	JediTrials:onPlayerLoggedIn(plain)
	assert(plain.abilityCalls == 0, "no ability changes for a player with neither skill")
end

-- Until the server's skills.iff grants forceRecovery, addAbility can't give it, so the Enhancer keeps Force Meditate.
local function meditationResyncWaitsForForceRecoveryData()
	ABILITY_MAP.forceRecovery = nil
	local enhancer = newKnight()
	enhancer.skills[ENHANCER_SKILL] = true
	enhancer.abilities.forceMeditate = true
	JediTrials:onPlayerLoggedIn(enhancer)
	ABILITY_MAP.forceRecovery = true
	assert(enhancer:hasAbility("forceMeditate"), "Enhancer keeps Force Meditate until Force Recovery exists")
end

canLearnRefusesTitlesWithoutTrial()
refusesDropBelowEachRank()
loginRevokesUntrialedTitles()
eligibilityChain()
recoverableRobesFollowHeldRank()
recoverGivesOnlyMissingRobes()
robeTemplatesRequireTitles()
gen5SabersRequireGen5Certs()
staleGen5SchematicsRemovedAtLogin()
meditationAbilitiesResyncAtLogin()
meditationResyncWaitsForForceRecoveryData()

print("Jedi rank gate tests passed")
