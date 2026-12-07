-- Mustafar interior access for Pre-CU.
-- One shared copy of each NGE interior, open access (no SoM quest gating), no lockout.
-- An interior is reset once it has been empty for resetDelay.
-- Lua switchZone/spawnSceneObject coordinate order is (x, height, y).

MustafarInstances = ScreenPlay:new {
	planet = "mustafar",
	resetDelay = 10 * 60 * 1000,
	landingOffset = 3,

	-- entry and exit positions are cell-relative (x, height, y); building/cell IDs are the first copy of each interior.
	-- exit: object in the entry cell that carries the Exit radial; heading in degrees.
	instances = {
		uplink_cave = {
			-- NGE uplink_trial exit door placement (link_event_data.tab).
			name = "Uplink Cave", buildingId = 700003509, cellId = 700003510,
			entry = { -85, -0.16, 128 }, launcher = "uplink_cave",
			exit = { template = "object/tangible/dungeon/mustafar/uplink_trial/exit_door.iff", position = { -90, 0.2, 115.35 }, heading = 0 },
		},
		obiwan_crystal_cave = {
			-- NGE exit stone placement (obiwan_event_data.tab).
			name = "Obi-Wan Crystal Cave", buildingId = 700003525, cellId = 700003526,
			entry = { 9.4, 0, -3.5 }, launcher = "obiwan_crystal_cave",
			exit = { template = "object/tangible/dungeon/mustafar/obiwan_finale/obiwan_finale_exit_stone.iff", position = { 4.38, 0, 2.34 }, heading = 0 },
		},
		decrepit_droid_factory = {
			-- The hall1 exterior portal (plane y = 0, x +-1.9, height 0-4) opens onto void, so the door covers it from inside.
			name = "Decrepit Droid Factory", buildingId = 700003549, cellId = 700003550,
			entry = { 0, 0, 3 }, launcher = "droid_factory",
			exit = { template = "object/tangible/dungeon/mustafar/droid_factory_hall_door.iff", position = { 0, 0, 0.04 }, heading = 0 },
		},
		working_droid_factory = {
			name = "Working Droid Factory", buildingId = 700003781, cellId = 700003782,
			entry = { 0, 0, 3 }, launcher = "droid_factory",
			exit = { template = "object/tangible/dungeon/mustafar/droid_factory_hall_door.iff", position = { 0, 0, 0.04 }, heading = 0 },
		},
		old_republic_facility = {
			-- Entrance exterior portal is the plane x = 0.09 (y +-1.67); the single-sided door faces +x into the room.
			name = "Old Republic Facility", buildingId = 700004129, cellId = 700004164,
			entry = { 6, 0, 0 }, launcher = "old_republic_facility",
			exit = { template = "object/tangible/dungeon/wall_terminal_s4.iff", position = { 2.0015, 0, 4.22 }, heading = 90 },
		},
		sher_kar_cave = {
			-- NGE has no exit object here; the uplink cave door stands at the floor edge of the cave mouth.
			name = "Sher Kar Cave", buildingId = 700004561, cellId = 700004562,
			entry = { -4, -0.4, 2.3 }, launcher = "sher_kar_cave",
			exit = { template = "object/tangible/dungeon/mustafar/sherkar_exit_rock.iff", position = { 2.8, 0.2, 3.0 }, heading = 90 },
		},
	},

	-- door: existing buildout launcher object. exit: NGE instance_datatable exit point (x, y); height comes from the terrain.
	launchers = {
		uplink_cave = { doorId = 700001283, door = { -711.53, 513.44 }, exit = { -721, 510 }, options = { "uplink_cave" } },
		obiwan_crystal_cave = { doorId = 700002110, door = { 186.48, 3099.59 }, exit = { 184, 3101 }, options = { "obiwan_crystal_cave" } },
		droid_factory = { doorId = 700002913, door = { 3412.71, -998.97 }, exit = { 3395, -985 }, options = { "decrepit_droid_factory", "working_droid_factory" } },
		old_republic_facility = { doorId = 700000159, door = { 2104.07, 3112.28 }, exit = { 2112, 3102 }, options = { "old_republic_facility" } },
		sher_kar_cave = { doorId = 700000141, door = { 802.93, 1300.08 }, exit = { 863, 1221 }, options = { "sher_kar_cave" } },
	},

	-- NGE Mustafar badge indices (added to badge_map by build_sherkar_badge.py); use PlayerObject(pGhost):awardBadge(index).
	badges = {
		kill_sher_kar = 140, mustafar_exploration = 141, obiwan_story_bad = 142, obiwan_story_good = 143,
		victory_army = 144, victory_ddf = 145, victory_kubaza = 146, victory_odf = 147,
		victory_orf = 148, victory_volcano = 149, mustafar_found = 150,
	},

	-- Phase 3+ content registers per-instance reset functions here: resetHandlers[key] = function(self, pBuilding) ... end
	resetHandlers = {},
}

registerScreenPlay("MustafarInstances", true)

function MustafarInstances:start()
	if (not isZoneEnabled(self.planet)) then
		return
	end

	for key, launcher in pairs(self.launchers) do
		self:setupLauncher(key, launcher)
	end

	for key, instance in pairs(self.instances) do
		self:setupInstance(key, instance)
	end
end

function MustafarInstances:getLandingPoint(launcher)
	local dx = launcher.exit[1] - launcher.door[1]
	local dy = launcher.exit[2] - launcher.door[2]
	local len = math.sqrt(dx * dx + dy * dy)

	if (len < 0.1) then
		return launcher.exit[1] + self.landingOffset, launcher.exit[2]
	end

	return launcher.exit[1] + dx / len * self.landingOffset, launcher.exit[2] + dy / len * self.landingOffset
end

function MustafarInstances:setupLauncher(key, launcher)
	local pDoor = getSceneObject(launcher.doorId)

	if (pDoor ~= nil) then
		SceneObject(pDoor):setObjectMenuComponent("MustafarInstanceEntryMenuComponent")
		writeStringData("mustafarLauncher:" .. launcher.doorId, key)
	else
		printLuaError("MustafarInstances:setupLauncher missing launcher object " .. launcher.doorId .. " for " .. key)
	end
end

function MustafarInstances:setupInstance(key, instance)
	local pBuilding = getSceneObject(instance.buildingId)

	if (pBuilding == nil or not SceneObject(pBuilding):isBuildingObject()) then
		printLuaError("MustafarInstances:setupInstance invalid building " .. instance.buildingId .. " for " .. key)
		return
	end

	if (getSceneObject(instance.cellId) == nil) then
		printLuaError("MustafarInstances:setupInstance missing entry cell " .. instance.cellId .. " for " .. key)
		return
	end

	writeStringData("mustafarInstance:" .. instance.buildingId, key)
	deleteData("mustafarResetPending:" .. instance.buildingId)

	createObserver(EXITEDBUILDING, "MustafarInstances", "onExitInstance", pBuilding)

	local exit = instance.exit
	local pExit = spawnSceneObject(self.planet, exit.template, exit.position[1], exit.position[2], exit.position[3], instance.cellId, math.rad(exit.heading))

	if (pExit == nil) then
		printLuaError("MustafarInstances:setupInstance failed to spawn exit object for " .. key)
		return
	end

	SceneObject(pExit):setCustomObjectName("Exit " .. instance.name)
	SceneObject(pExit):setObjectMenuComponent("MustafarInstanceExitMenuComponent")
	writeStringData("mustafarExit:" .. SceneObject(pExit):getObjectID(), key)
end

function MustafarInstances:showEntryOptions(pObject, pPlayer)
	if (pObject == nil or pPlayer == nil) then
		return
	end

	local launcherKey = readStringData("mustafarLauncher:" .. SceneObject(pObject):getObjectID())
	local launcher = self.launchers[launcherKey]

	if (launcher == nil) then
		return
	end

	if (#launcher.options == 1) then
		self:enterInstance(pPlayer, launcher.options[1])
		return
	end

	local sui = SuiListBox.new("MustafarInstances", "entrySuiCallback")
	sui.setTargetNetworkId(SceneObject(pObject):getObjectID())
	sui.setForceCloseDistance(32)
	sui.setTitle("Mustafar")
	sui.setPrompt("Select a destination.")

	for i = 1, #launcher.options, 1 do
		sui.add(self.instances[launcher.options[i]].name, "")
	end

	writeStringData(SceneObject(pPlayer):getObjectID() .. ":mustafarLauncher", launcherKey)
	sui.sendTo(pPlayer)
end

function MustafarInstances:entrySuiCallback(pPlayer, pSui, eventIndex, args)
	if (pPlayer == nil) then
		return
	end

	local playerID = SceneObject(pPlayer):getObjectID()
	local launcher = self.launchers[readStringData(playerID .. ":mustafarLauncher")]
	deleteStringData(playerID .. ":mustafarLauncher")

	if (eventIndex == 1 or launcher == nil) then
		return
	end

	local index = tonumber(args)

	if (index == nil or index < 0) then
		return
	end

	local key = launcher.options[index + 1]

	if (key ~= nil) then
		self:enterInstance(pPlayer, key)
	end
end

function MustafarInstances:enterInstance(pPlayer, key)
	local instance = self.instances[key]

	if (pPlayer == nil or instance == nil) then
		return
	end

	local player = CreatureObject(pPlayer)

	if (player:isDead() or player:isIncapacitated()) then
		return
	end

	if (getSceneObject(instance.cellId) == nil) then
		player:sendSystemMessage(instance.name .. " is currently unavailable.")
		return
	end

	if (player:isRidingMount()) then
		player:dismount()
	end

	player:sendSystemMessage("Entering " .. instance.name .. ".")
	SceneObject(pPlayer):switchZone(self.planet, instance.entry[1], instance.entry[2], instance.entry[3], instance.cellId)
end

function MustafarInstances:exitInstance(pPlayer, key)
	local instance = self.instances[key]

	if (pPlayer == nil or instance == nil) then
		return
	end

	local launcher = self.launchers[instance.launcher]
	local x, y = self:getLandingPoint(launcher)
	local z = getWorldFloor(x, y, self.planet)

	-- getWorldFloor can return the roof of the exterior structure over the landing point (the Obi-Wan cave exit put players on
	-- it), so never land higher than the entrance door, which stands at ground level.
	local pDoor = getSceneObject(launcher.doorId)

	if (pDoor ~= nil) then
		z = math.min(z, SceneObject(pDoor):getPositionZ())
	end

	CreatureObject(pPlayer):sendSystemMessage("Leaving " .. instance.name .. ".")
	SceneObject(pPlayer):switchZone(self.planet, x, z, y, 0)
end

function MustafarInstances:onExitInstance(pBuilding, pPlayer)
	if (pBuilding == nil or pPlayer == nil or not SceneObject(pPlayer):isPlayerCreature()) then
		return 0
	end

	local buildingID = SceneObject(pBuilding):getObjectID()

	local key = "mustafarResetPending:" .. buildingID
	local generation = readData(key) + 1

	writeData(key, generation)
	createEvent(self.resetDelay, "MustafarInstances", "checkReset", pBuilding, tostring(generation))

	return 0
end

function MustafarInstances:hasPlayersInside(pBuilding)
	local building = BuildingObject(pBuilding)

	for i = 1, building:getTotalCellNumber(), 1 do
		local pCell = building:getCell(i)

		if (pCell ~= nil) then
			for j = 1, SceneObject(pCell):getContainerObjectsSize(), 1 do
				local pObject = SceneObject(pCell):getContainerObject(j - 1)

				if (pObject ~= nil and SceneObject(pObject):isPlayerCreature()) then
					return true
				end
			end
		end
	end

	return false
end

-- Awards a badge once; awardBadge on its own repeats the "already has" message.
function MustafarInstances:awardBadge(pPlayer, badgeId)
	if (pPlayer == nil) then
		return
	end

	local pGhost = CreatureObject(pPlayer):getPlayerObject()

	if (pGhost ~= nil and not PlayerObject(pGhost):hasBadge(badgeId)) then
		PlayerObject(pGhost):awardBadge(badgeId)
	end
end

function MustafarInstances:awardBadgeToPlayersInside(pBuilding, badgeId)
	if (pBuilding == nil) then
		return
	end

	local building = BuildingObject(pBuilding)

	for i = 1, building:getTotalCellNumber(), 1 do
		local pCell = building:getCell(i)

		if (pCell ~= nil) then
			local cell = SceneObject(pCell)

			for _, id in ipairs(cell:getContainerObjectIds()) do
				local pObject = getSceneObject(id)

				if (pObject ~= nil and SceneObject(pObject):isPlayerCreature()) then
					self:awardBadge(pObject, badgeId)
				end
			end
		end
	end
end

function MustafarInstances:checkReset(pBuilding, generation)
	if (pBuilding == nil) then
		return
	end

	local buildingID = SceneObject(pBuilding):getObjectID()
	local key = "mustafarResetPending:" .. buildingID

	if (tonumber(generation) ~= readData(key)) then
		return
	end

	-- Occupied instances are rechecked when the next player leaves.
	if (self:hasPlayersInside(pBuilding)) then
		return
	end

	self:resetInstance(pBuilding)
end

function MustafarInstances:resetInstance(pBuilding)
	local key = readStringData("mustafarInstance:" .. SceneObject(pBuilding):getObjectID())
	local handler = self.resetHandlers[key]

	if (handler ~= nil) then
		handler(self, pBuilding)
	end
end

MustafarInstanceEntryMenuComponent = {}

function MustafarInstanceEntryMenuComponent:fillObjectMenuResponse(pSceneObject, pMenuResponse, pPlayer)
	local response = LuaObjectMenuResponse(pMenuResponse)
	response:addRadialMenuItem(20, 3, "Enter")
end

function MustafarInstanceEntryMenuComponent:handleObjectMenuSelect(pSceneObject, pPlayer, selectedID)
	if (selectedID == 20) then
		MustafarInstances:showEntryOptions(pSceneObject, pPlayer)
	end

	return 0
end

MustafarInstanceExitMenuComponent = {}

function MustafarInstanceExitMenuComponent:fillObjectMenuResponse(pSceneObject, pMenuResponse, pPlayer)
	local response = LuaObjectMenuResponse(pMenuResponse)
	response:addRadialMenuItem(20, 3, "Exit")
end

function MustafarInstanceExitMenuComponent:handleObjectMenuSelect(pSceneObject, pPlayer, selectedID)
	if (selectedID == 20 and pSceneObject ~= nil) then
		MustafarInstances:exitInstance(pPlayer, readStringData("mustafarExit:" .. SceneObject(pSceneObject):getObjectID()))
	end

	return 0
end
