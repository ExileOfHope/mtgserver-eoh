-- The Crafted Armor Color Kit, for player-crafted armor that no dye kit covers (ArmorDyeKitMenuComponent.lua).
-- Use -> list of crafted armor -> the client's color window -> the piece is recolored and the kit loses one use.
-- The server does not wait for the window's answer. It only remembers which kit and piece the player's last window was
-- for, takes one answer to it, and checks everything again then.

ArmorColorKitMenuComponent = {
	-- False: only staff can use the kit. The 2005 client has no color window and ends with an error when told to open
	-- it, so this may only become true when every player has the newer client.
	released = false
}

local USE = 20
local ARMOR = "object/tangible/wearables/armor/"
local MAX_COLORS = 4 -- The window has four palettes

-- The dye kits' armor, colored with those only
local dyeKitPieces = {}

for _, kitData in pairs(ArmorDyeKitData.kits) do
	for template in pairs(kitData.pieces) do
		dyeKitPieces[template] = true
	end
end

function ArmorColorKitMenuComponent:fillObjectMenuResponse(pKit, pMenuResponse, pPlayer)
	if (self:canUse(pKit, pPlayer)) then
		LuaObjectMenuResponse(pMenuResponse):addRadialMenuItem(USE, 3, "@ui_radial:item_use")
	end
end

function ArmorColorKitMenuComponent:handleObjectMenuSelect(pKit, pPlayer, selectedID)
	if (selectedID == USE) then
		self:sendPieceList(pKit, pPlayer)
	end

	return 0
end

function ArmorColorKitMenuComponent:canUse(pKit, pPlayer)
	if (pKit == nil or pPlayer == nil or not ArmorDyeKitMenuComponent:isCarried(pKit, pPlayer) or TangibleObject(pKit):getUseCount() < 1) then
		return false
	end

	if (self.released) then
		return true
	end

	local pGhost = CreatureObject(pPlayer):getPlayerObject()

	return pGhost ~= nil and PlayerObject(pGhost):isPrivileged()
end

-- The piece's colors in order, each { name, size of its palette }; nil if the kit does not work on this item.
-- Clone trooper armor is left out because its variants have fixed color schemes.
function ArmorColorKitMenuComponent:getColors(pItem)
	local template = SceneObject(pItem):getTemplateObjectPath()

	if (template:sub(1, #ARMOR) ~= ARMOR or template:find("/clone_trooper/", 1, true) ~= nil or dyeKitPieces[template] or TangibleObject(pItem):getCraftersName() == "") then
		return nil
	end

	local colors = {}

	for i = 0, 9 do
		local name = "private/index_color_" .. i -- As the window knows it; the server's names start with a slash
		local size = TangibleObject(pItem):getPaletteColorCount("/" .. name)

		if (size > 0 and #colors < MAX_COLORS) then
			table.insert(colors, {name = name, size = size})
		end
	end

	return #colors > 0 and colors or nil
end

function ArmorColorKitMenuComponent:sendPieceList(pKit, pPlayer)
	if (not self:canUse(pKit, pPlayer)) then
		return
	end

	local found = ArmorDyeKitMenuComponent:findPieces(pPlayer, function(pItem)
		return self:getColors(pItem) ~= nil
	end)

	if (#found == 0) then
		CreatureObject(pPlayer):sendSystemMessage("@tool/customizer:no_armor")
		return
	end

	local sui = SuiListBox.new("ArmorColorKitMenuComponent", "pieceChosen")
	sui.setTitle("@tool/customizer:armor_customize_title")
	sui.setPrompt("@tool/customizer:armor_customize_prompt")
	sui.setStoredData("kit", tostring(SceneObject(pKit):getObjectID()))
	ArmorDyeKitMenuComponent:addRows(sui, found, pPlayer)
	sui.sendTo(pPlayer)
end

function ArmorColorKitMenuComponent:pieceChosen(pPlayer, pSui, eventIndex, args)
	if (pPlayer == nil or pSui == nil or eventIndex == 1 or args == nil) then
		return
	end

	local pPageData = LuaSuiBoxPage(pSui):getSuiPageData()

	if (pPageData == nil) then
		return
	end

	local kitID = tonumber(LuaSuiPageData(pPageData):getStoredData("kit"))
	local pieceID = tonumber(LuaSuiPageData(pPageData):getStoredData(tostring(args)))

	if (kitID == nil or pieceID == nil) then
		return
	end

	local pPiece = getSceneObject(pieceID)

	if (pPiece == nil or not self:canUse(getSceneObject(kitID), pPlayer) or ArmorDyeKitMenuComponent:refuseWorn(pPiece, pPlayer)) then
		return
	end

	local colors = self:getColors(pPiece)

	if (colors == nil or not ArmorDyeKitMenuComponent:isCarried(pPiece, pPlayer)) then
		return
	end

	local request = {}

	for _, color in ipairs(colors) do
		table.insert(request, color.name .. " -1 -1") -- No limits: the whole palette
	end

	local key = SceneObject(pPlayer):getObjectID() .. ":ArmorColorKit:"
	writeData(key .. "kit", kitID)
	writeData(key .. "piece", pieceID)

	CreatureObject(pPlayer):sendCustomizationWindow(pieceID, table.concat(request, " "))
end

-- Called by the server (CustomizationWindowCallback) with whatever the client sent: "<color> <value> " for each color,
-- changed or not, or nothing if the player cancelled
function ArmorColorKitMenuComponent:windowAnswered(pPlayer, pieceID, text)
	-- A cancel changes nothing here: the client also cancels the open window when the server opens the next one, and by
	-- then the kit and piece stored below are the next one's
	if (pPlayer == nil or text == "") then
		return
	end

	local key = SceneObject(pPlayer):getObjectID() .. ":ArmorColorKit:"
	local kitID = readData(key .. "kit")

	if (kitID == 0 or pieceID ~= readData(key .. "piece")) then
		return
	end

	deleteData(key .. "kit")
	deleteData(key .. "piece")

	local pKit = getSceneObject(kitID)
	local pPiece = getSceneObject(pieceID)

	if (pPiece == nil or not self:canUse(pKit, pPlayer) or ArmorDyeKitMenuComponent:refuseWorn(pPiece, pPlayer) or not ArmorDyeKitMenuComponent:isCarried(pPiece, pPlayer)) then
		return
	end

	local changes = self:readAnswer(pPiece, text)

	if (changes == nil or #changes == 0) then
		return
	end

	for _, change in ipairs(changes) do
		TangibleObject(pPiece):setCustomizationVariable(change.name, change.value)
	end

	local message = LuaStringIdChatParameter("@tool/customizer:prose_complete") -- You have completed customizations for %TT.
	message:setTT(SceneObject(pPiece):getDisplayedName())
	CreatureObject(pPlayer):sendSystemMessage(message:_getObject())

	TangibleObject(pKit):decreaseUseCount() -- Last: the kit is gone after its last use
end

-- The colors the answer changes, each { name, value }; nil if this is not an answer the window could give.
-- A color the player did not touch comes back as it is, so a value outside the palette only leaves that color alone.
function ArmorColorKitMenuComponent:readAnswer(pPiece, text)
	local sizes = {}

	for _, color in ipairs(self:getColors(pPiece) or {}) do
		sizes[color.name] = color.size
	end

	local words = {}

	for word in text:gmatch("%S+") do
		table.insert(words, word)
	end

	local changes = {}

	for i = 1, #words, 2 do
		local size = sizes[words[i]]
		local value = words[i + 1] ~= nil and words[i + 1]:match("^%-?%d+$") and tonumber(words[i + 1]) or nil

		if (size == nil or value == nil) then
			return nil
		end

		sizes[words[i]] = nil -- Each color once

		local name = "/" .. words[i]

		if (value >= 0 and value < size and value ~= TangibleObject(pPiece):getCustomizationVariable(name)) then
			table.insert(changes, {name = name, value = value})
		end
	end

	return changes
end
