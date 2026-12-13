-- The Crusader and Spec Ops armor dye kits (pieces and colors: armorDyeKitData.lua).
-- Use -> list of matching pieces -> list of colors -> the piece itself is recolored and the kit loses one use.
-- The windows carry the kit's and the piece's object ID, and everything is checked again before a color is applied,
-- because either item can be traded, worn or destroyed while a window is open.

ArmorDyeKitMenuComponent = {}

local USE = 20
local CARRY_SLOTS = {"inventory", "back"}
local WORN_SLOTS = {"hat", "chest2", "bicep_l", "bicep_r", "bracer_upper_l", "bracer_upper_r", "gloves", "pants1", "shoes", "utility_belt"}

function ArmorDyeKitMenuComponent:fillObjectMenuResponse(pKit, pMenuResponse, pPlayer)
	if (self:getKitData(pKit, pPlayer) ~= nil) then
		LuaObjectMenuResponse(pMenuResponse):addRadialMenuItem(USE, 3, "@ui_radial:item_use")
	end
end

function ArmorDyeKitMenuComponent:handleObjectMenuSelect(pKit, pPlayer, selectedID)
	if (selectedID == USE) then
		self:sendPieceList(pKit, pPlayer)
	end

	return 0
end

-- The kit's entry in ArmorDyeKitData, or nil if this is no kit the player carries with a use left
function ArmorDyeKitMenuComponent:getKitData(pKit, pPlayer)
	if (pKit == nil or pPlayer == nil or not self:isCarried(pKit, pPlayer) or TangibleObject(pKit):getUseCount() < 1) then
		return nil
	end

	return ArmorDyeKitData.kits[SceneObject(pKit):getTemplateObjectPath()]
end

-- In the inventory, in a bag there or in the backpack being worn; not worn itself. Not in a factory crate, whose one
-- piece stands for all in it, and not in a crafting tool, where the item is not finished yet.
function ArmorDyeKitMenuComponent:isCarried(pItem, pPlayer)
	local pParent = SceneObject(pItem):getParent()

	if (pParent == nil) then
		return false
	end

	local parentPath = SceneObject(pParent):getTemplateObjectPath()

	if (parentPath:find("^object/factory/") ~= nil or parentPath:find("^object/tangible/crafting/station/") ~= nil) then
		return false
	end

	for _, slot in ipairs(CARRY_SLOTS) do
		local pContainer = SceneObject(pPlayer):getSlottedObject(slot)

		if (pContainer ~= nil and SceneObject(pItem):isASubChildOf(pContainer)) then
			return true
		end
	end

	return false
end

function ArmorDyeKitMenuComponent:isWorn(pItem, pPlayer)
	return SceneObject(pItem):getParentID() == SceneObject(pPlayer):getObjectID()
end

function ArmorDyeKitMenuComponent:addCarriedPieces(pContainer, pPlayer, isPiece, found)
	for i = 0, SceneObject(pContainer):getContainerObjectsSize() - 1 do
		local pItem = SceneObject(pContainer):getContainerObject(i)

		if (pItem ~= nil) then
			if (not isPiece(pItem)) then
				self:addCarriedPieces(pItem, pPlayer, isPiece, found)
			elseif (self:isCarried(pItem, pPlayer)) then
				table.insert(found, pItem)
			end
		end
	end
end

-- The player's items for which isPiece(pItem) is true, the worn ones last
function ArmorDyeKitMenuComponent:findPieces(pPlayer, isPiece)
	local found = {}

	for _, slot in ipairs(CARRY_SLOTS) do
		local pContainer = SceneObject(pPlayer):getSlottedObject(slot)

		if (pContainer ~= nil) then
			self:addCarriedPieces(pContainer, pPlayer, isPiece, found)
		end
	end

	for _, slot in ipairs(WORN_SLOTS) do
		local pItem = SceneObject(pPlayer):getSlottedObject(slot)

		if (pItem ~= nil and isPiece(pItem)) then
			table.insert(found, pItem)
		end
	end

	return found
end

-- One row per piece, with its object ID as stored data
function ArmorDyeKitMenuComponent:addRows(sui, found, pPlayer)
	for _, pItem in ipairs(found) do
		local name = SceneObject(pItem):getDisplayedName()

		if (self:isWorn(pItem, pPlayer)) then
			name = name .. " (Worn)" -- Not getStringId: the server's saved texts do not know the kits' lines
		end

		sui.add(name, tostring(SceneObject(pItem):getObjectID()))
	end
end

-- True if the piece is worn; the player is told to take it off first
function ArmorDyeKitMenuComponent:refuseWorn(pPiece, pPlayer)
	if (not self:isWorn(pPiece, pPlayer)) then
		return false
	end

	local message = LuaStringIdChatParameter("@tool/customizer:unequip_first") -- You must unequip %TT first.
	message:setTT(SceneObject(pPiece):getDisplayedName())
	CreatureObject(pPlayer):sendSystemMessage(message:_getObject())

	return true
end

function ArmorDyeKitMenuComponent:sendPieceList(pKit, pPlayer)
	local kitData = self:getKitData(pKit, pPlayer)

	if (kitData == nil) then
		return
	end

	local text = "@tool/customizer:" .. kitData.prefix
	local found = self:findPieces(pPlayer, function(pItem)
		return kitData.pieces[SceneObject(pItem):getTemplateObjectPath()] ~= nil
	end)

	if (#found == 0) then
		CreatureObject(pPlayer):sendSystemMessage(text .. "_no_crusader_armor") -- All three kits have a line of this name
		return
	end

	local sui = SuiListBox.new("ArmorDyeKitMenuComponent", "pieceChosen")
	sui.setTitle(text .. "_sui_title")
	sui.setPrompt(text .. "_prompt1")
	sui.setStoredData("kit", tostring(SceneObject(pKit):getObjectID()))
	self:addRows(sui, found, pPlayer)
	sui.sendTo(pPlayer)
end

function ArmorDyeKitMenuComponent:pieceChosen(pPlayer, pSui, eventIndex, args)
	local pKit, pPiece, kitData = self:readWindow(pPlayer, pSui, eventIndex, args)

	if (pPiece == nil) then
		return
	end

	if (self:refuseWorn(pPiece, pPlayer)) then
		return
	end

	local choices = self:getChoices(pPiece, pPlayer, kitData)

	if (choices == nil) then
		return
	end

	local text = "@tool/customizer:" .. kitData.prefix
	local sui = SuiListBox.new("ArmorDyeKitMenuComponent", "colorChosen")
	sui.setTitle(text .. "_sui_title")
	sui.setPrompt(text .. "_prompt2")
	sui.setStoredData("kit", tostring(SceneObject(pKit):getObjectID()))
	sui.setStoredData("piece", tostring(SceneObject(pPiece):getObjectID()))

	for _, choice in ipairs(choices) do
		sui.add(choice.name, "")
	end

	sui.sendTo(pPlayer)
end

function ArmorDyeKitMenuComponent:colorChosen(pPlayer, pSui, eventIndex, args)
	local pKit, pPiece, kitData = self:readWindow(pPlayer, pSui, eventIndex, "piece")
	local choices = self:getChoices(pPiece, pPlayer, kitData)
	local row = tonumber(args)
	local choice = choices ~= nil and row ~= nil and choices[row + 1] or nil

	if (choice == nil) then
		return
	end

	for channel, value in pairs(choice.colors) do
		TangibleObject(pPiece):setCustomizationVariable("/private/index_color_" .. channel, value)
	end

	CreatureObject(pPlayer):sendSystemMessage("@tool/customizer:" .. kitData.prefix .. "_success")

	TangibleObject(pKit):decreaseUseCount() -- Last: the kit is gone after its last use
end

-- The kit, the piece stored under key, and the kit's data; nothing if the window was cancelled or an item is gone
function ArmorDyeKitMenuComponent:readWindow(pPlayer, pSui, eventIndex, key)
	if (pPlayer == nil or pSui == nil or key == nil or eventIndex == 1) then
		return nil
	end

	local pPageData = LuaSuiBoxPage(pSui):getSuiPageData()

	if (pPageData == nil) then
		return nil
	end

	local kitID = tonumber(LuaSuiPageData(pPageData):getStoredData("kit"))
	local pieceID = tonumber(LuaSuiPageData(pPageData):getStoredData(tostring(key)))

	if (kitID == nil or pieceID == nil) then
		return nil
	end

	local pKit = getSceneObject(kitID)
	local kitData = self:getKitData(pKit, pPlayer)

	if (kitData == nil) then
		return nil
	end

	return pKit, getSceneObject(pieceID), kitData
end

-- The colors for this piece, or nil if it is not a piece of this kit that the player carries unworn
function ArmorDyeKitMenuComponent:getChoices(pPiece, pPlayer, kitData)
	if (pPiece == nil or kitData == nil or not self:isCarried(pPiece, pPlayer)) then
		return nil
	end

	return kitData.pieces[SceneObject(pPiece):getTemplateObjectPath()]
end
