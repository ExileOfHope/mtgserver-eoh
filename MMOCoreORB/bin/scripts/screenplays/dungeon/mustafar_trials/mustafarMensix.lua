-- Mensix Mining Facility population (mustafarMensixData.lua).
-- NPCs are ambient: non-attackable and standing at their NGE position and heading.

MustafarMensix = ScreenPlay:new {
	screenplayName = "MustafarMensix",
	planet = "mustafar",
}

registerScreenPlay("MustafarMensix", true)

function MustafarMensix:start()
	if (not isZoneEnabled(self.planet)) then
		return
	end

	local pBuilding = getSceneObject(MustafarMensixData.buildingId)

	if (pBuilding == nil or not SceneObject(pBuilding):isBuildingObject()) then
		printLuaError("MustafarMensix: facility building " .. MustafarMensixData.buildingId .. " not found")
		return
	end

	for i = 1, #MustafarMensixData.npcs, 1 do
		self:spawnNpc(pBuilding, i)
	end

	for i = 1, #MustafarMensixData.props, 1 do
		self:spawnProp(pBuilding, i)
	end

	MustafarMensixSequence:startAll()
end

function MustafarMensix:getCellId(pBuilding, cellName)
	local pCell = BuildingObject(pBuilding):getNamedCell(cellName)

	if (pCell == nil) then
		printLuaError("MustafarMensix: no cell " .. cellName)
		return 0
	end

	return SceneObject(pCell):getObjectID()
end

function MustafarMensix:spawnNpc(pBuilding, index)
	local npc = MustafarMensixData.npcs[index]
	local cellID = self:getCellId(pBuilding, npc.cell)

	if (cellID == 0) then
		return
	end

	local pMobile = spawnMobile(self.planet, npc.mobile, 0, npc.x, npc.z, npc.y, npc.yaw, cellID)

	if (pMobile == nil) then
		printLuaError("MustafarMensix: unable to spawn " .. npc.mobile .. " for npc " .. index)
		return
	end

	if (npc.name ~= nil) then
		SceneObject(pMobile):setCustomObjectName(npc.name)
	end

	if (npc.actor ~= nil) then
		writeData("mensix:actor:" .. npc.actor, SceneObject(pMobile):getObjectID())
	end

	CreatureObject(pMobile):setPvpStatusBitmask(0)
	AiAgent(pMobile):addObjectFlag(AI_STATIONARY)

	if (npc.source == "som_mustafarian_junk") then
		self:setupJunkDealer(pMobile)
	end
end

-- NGE gives this NPC the generic junk dealer. Set per spawn; the shared must_junk template is unchanged.
function MustafarMensix:setupJunkDealer(pMobile)
	AiAgent(pMobile):setConvoTemplate("junkDealerGenericConvoTemplate")
	CreatureObject(pMobile):setOptionBit(CONVERSABLE)
end

function MustafarMensix:spawnProp(pBuilding, index)
	local prop = MustafarMensixData.props[index]
	local cellID = self:getCellId(pBuilding, prop.cell)

	if (cellID == 0) then
		return
	end

	if (spawnSceneObject(self.planet, prop.template, prop.x, prop.z, prop.y, cellID, math.rad(prop.yaw)) == nil) then
		printLuaError("MustafarMensix: unable to spawn " .. prop.template)
	end
end
