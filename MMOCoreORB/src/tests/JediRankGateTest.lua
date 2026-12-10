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

KnightTrials = { onPlayerLoggedIn = function() end }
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
	local player = setmetatable({ id = nextId, skills = { force_rank_light_novice = true }, boxes = {}, data = {}, messages = {}, surrendered = {} }, Player)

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

canLearnRefusesTitlesWithoutTrial()
refusesDropBelowEachRank()
loginRevokesUntrialedTitles()
eligibilityChain()

print("Jedi rank gate tests passed")
