ForceShrineMenuComponent = {}

function ForceShrineMenuComponent:fillObjectMenuResponse(pSceneObject, pMenuResponse, pPlayer)
	local menuResponse = LuaObjectMenuResponse(pMenuResponse)

	if (CreatureObject(pPlayer):hasSkill("force_title_jedi_novice")) then
		menuResponse:addRadialMenuItem(120, 3, "@jedi_trials:meditate") -- Meditate
	end

	if (CreatureObject(pPlayer):hasSkill("force_title_jedi_rank_02")) then
		menuResponse:addRadialMenuItem(121, 3, "@force_rank:recover_jedi_items") -- Recover Jedi Items
	end

end

function ForceShrineMenuComponent:handleObjectMenuSelect(pObject, pPlayer, selectedID)
	if (pPlayer == nil or pObject == nil) then
		return 0
	end

	if (selectedID == 120 and CreatureObject(pPlayer):hasSkill("force_title_jedi_novice")) then
		if (CreatureObject(pPlayer):getPosture() ~= CROUCHED) then
			CreatureObject(pPlayer):sendSystemMessage("@jedi_trials:show_respect") -- Must respect
		else
			self:doMeditate(pObject, pPlayer)
		end
	elseif (selectedID == 121 and CreatureObject(pPlayer):hasSkill("force_title_jedi_rank_02")) then
		self:recoverRobe(pPlayer)
	end

	return 0
end

function ForceShrineMenuComponent:doMeditate(pObject, pPlayer)
	if (tonumber(readScreenPlayData(pPlayer, "KnightTrials", "completedTrials")) == 1 and not CreatureObject(pPlayer):hasSkill("force_title_jedi_rank_03")) then
		KnightTrials:resetCompletedTrialsToStart(pPlayer)
	end

	if (not CreatureObject(pPlayer):hasSkill("force_title_jedi_rank_02") and JediTrials:isPadawanTrialsReady(pPlayer)) then
		local currentTrial = JediTrials:getCurrentTrial(pPlayer)

		if (not JediTrials:isOnPadawanTrials(pPlayer)) then
			PadawanTrials:startPadawanTrials(pObject, pPlayer)
		elseif (currentTrial == 0) then
			PadawanTrials:startNextPadawanTrial(pObject, pPlayer)
		else
			PadawanTrials:showCurrentTrial(pObject, pPlayer)
		end
	elseif (JediTrials:isOnKnightTrials(pPlayer)) then
		local trialsCompleted = JediTrials:getTrialsCompleted(pPlayer)
		if (trialsCompleted >= #knightTrialQuests) then
			KnightTrials:startNextKnightTrial(pPlayer)
			return
		end

		local pPlayerShrine = KnightTrials:getTrialShrine(pPlayer)
		if (JediTrials:getCurrentTrial(pPlayer) == 0 and trialsCompleted == 0) then
			pPlayerShrine = KnightTrials:ensureTrialShrine(pPlayer)
			if (pPlayerShrine == nil) then
				return
			end
		end

		if (pPlayerShrine ~= nil and pObject ~= pPlayerShrine) then
			local correctShrineZone = SceneObject(pPlayerShrine):getZoneName()
			if (correctShrineZone ~= SceneObject(pObject):getZoneName()) then
				local messageString = LuaStringIdChatParameter("@jedi_trials:knight_shrine_reminder")
				messageString:setTO(getStringId("@jedi_trials:" .. correctShrineZone))
				CreatureObject(pPlayer):sendSystemMessage(messageString:_getObject())
			else
				CreatureObject(pPlayer):sendSystemMessage("@jedi_trials:knight_shrine_wrong")
			end
			return
		end

		local currentTrial = JediTrials:getCurrentTrial(pPlayer)

		if (currentTrial == 0 and trialsCompleted == 0) then
			local sui = SuiMessageBox.new("KnightTrials", "startNextKnightTrial")
			sui.setTitle("@jedi_trials:knight_trials_title")
			sui.setPrompt("@jedi_trials:knight_trials_start_query")
			sui.setOkButtonText("@jedi_trials:button_yes")
			sui.setCancelButtonText("@jedi_trials:button_no")
			sui.sendTo(pPlayer)
		else
			KnightTrials:showCurrentTrial(pPlayer)
		end
	else
		CreatureObject(pPlayer):sendSystemMessage("@jedi_trials:force_shrine_wisdom_" .. getRandomNumber(1, 15))
	end
end

local JEDI_ROBE_PATH = "object/tangible/wearables/robe/"
local JEDI_ROBE_TIERS = { knight = { "s01" }, guardian = { "s01", "s02", "s03" }, master = { "s01", "s02", "s03", "s04", "s05" } }

-- Robes for the player's highest title and council: the Padawan robe, then the council's robes up to the rank, and
-- the Master cloak once earned.
function ForceShrineMenuComponent:getRecoverableRobes(pPlayer)
	local robes = { JEDI_ROBE_PATH .. "robe_jedi_padawan.iff" }
	local rankKey = JediTrials:getHeldRankKey(pPlayer)

	if (rankKey == nil) then
		return robes
	end

	local side = "dark"

	if (JediTrials:getJediCouncil(pPlayer) == JediTrials.COUNCIL_LIGHT) then
		side = "light"
	end

	for _, tier in ipairs(JEDI_ROBE_TIERS[rankKey]) do
		table.insert(robes, JEDI_ROBE_PATH .. "robe_jedi_" .. side .. "_" .. tier .. ".iff")
	end

	if (rankKey == "master" and tonumber(readScreenPlayData(pPlayer, "MasterTrials", "cloakEarned")) == 1) then
		if (side == "light") then
			table.insert(robes, JEDI_ROBE_PATH .. "robe_s33.iff")
		else
			table.insert(robes, JEDI_ROBE_PATH .. "robe_s32.iff")
		end
	end

	return robes
end

-- True if the player carries the robe (or its hood-up variant) in their inventory or wears it.
function ForceShrineMenuComponent:ownsRobe(pPlayer, pInventory, robeTemplate)
	local variants = { robeTemplate, (string.gsub(robeTemplate, "%.iff$", "_h1.iff")) }

	for _, template in ipairs(variants) do
		if (getContainerObjectByTemplate(pInventory, template, true) ~= nil) then
			return true
		end

		for _, slot in ipairs({ "chest1", "cloak" }) do
			local pWorn = SceneObject(pPlayer):getSlottedObject(slot)

			if (pWorn ~= nil and SceneObject(pWorn):getTemplateObjectPath() == template) then
				return true
			end
		end
	end

	return false
end

function ForceShrineMenuComponent:recoverRobe(pPlayer)
	local pInventory = SceneObject(pPlayer):getSlottedObject("inventory")

	if (pInventory == nil) then
		return
	end

	local given = 0

	for _, robeTemplate in ipairs(self:getRecoverableRobes(pPlayer)) do
		if (not self:ownsRobe(pPlayer, pInventory, robeTemplate)) then
			if (SceneObject(pInventory):isContainerFullRecursive()) then
				CreatureObject(pPlayer):sendSystemMessage("@jedi_spam:inventory_full_jedi_robe")
				return
			end

			giveItem(pInventory, robeTemplate, -1)
			given = given + 1
		end
	end

	if (given > 0) then
		CreatureObject(pPlayer):sendSystemMessage("@force_rank:items_recovered")
	else
		CreatureObject(pPlayer):sendSystemMessage("You already have every Jedi robe your rank allows.")
	end
end
