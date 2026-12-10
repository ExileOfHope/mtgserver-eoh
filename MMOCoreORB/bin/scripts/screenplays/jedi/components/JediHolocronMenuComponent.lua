-- "Use" on a Jedi or Sith trial holocron studies it for the Knight trials' holocron step.
JediHolocronMenuComponent = {}

function JediHolocronMenuComponent:fillObjectMenuResponse(pSceneObject, pMenuResponse, pPlayer)
	local menuResponse = LuaObjectMenuResponse(pMenuResponse)
	menuResponse:addRadialMenuItem(20, 3, "@ui_radial:item_use")
end

function JediHolocronMenuComponent:handleObjectMenuSelect(pSceneObject, pPlayer, selectedID)
	if (pPlayer == nil or pSceneObject == nil or selectedID ~= 20) then
		return 0
	end

	if (not SceneObject(pSceneObject):isASubChildOf(pPlayer)) then
		CreatureObject(pPlayer):sendSystemMessage("@ui:item_must_be_in_inventory")
		return 0
	end

	local slotKey = JediHolocronCollection:getSlotKey(SceneObject(pSceneObject):getTemplateObjectPath())

	if (slotKey == nil) then
		return 0
	end

	if (JediHolocronCollection:study(pPlayer, slotKey) == "studied") then
		SceneObject(pSceneObject):destroyObjectFromWorld()
		SceneObject(pSceneObject):destroyObjectFromDatabase()
	end

	return 0
end
