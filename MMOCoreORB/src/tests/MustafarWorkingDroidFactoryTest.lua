-- Run from MMOCoreORB/bin: lua ../src/tests/MustafarWorkingDroidFactoryTest.lua
local objects, data, strings, events, messages, errors, effects = {}, {}, {}, {}, {}, {}, {}
local now, nextId, spawns = 100000, 1000, 0
local failedCell = nil
local failedMobile = nil
local snapshotHook = nil
local containerSnapshotHook = nil

ScreenPlay = {}
function ScreenPlay:new(value) return setmetatable(value, { __index = self }) end
function registerScreenPlay() end
function isZoneEnabled() return true end
function getTimestampMilli() return now end
function getRandomNumber(minimum) return minimum end
function readData(key) return data[key] or 0 end
function writeData(key, value) data[key] = value end
function deleteData(key) data[key] = nil end
function readStringData(key) return strings[key] or "" end
function writeStringData(key, value) strings[key] = value end
function deleteStringData(key) strings[key] = nil end
function readStringPairWithObjectLocks(_, _, first, second)
	local a, b, time = readStringData(first), readStringData(second), getTimestampMilli()
	if (snapshotHook ~= nil) then
		local hook = snapshotHook
		snapshotHook = nil
		hook()
	end
	return a, b, time
end
function getSceneObject(id) return objects[id] end
function SceneObject(object) return object end
function BuildingObject(object) return object end
function CreatureObject(object) return object end
function AiAgent(object) return object end
function TangibleObject(object) return object end
local observers = {}
function createObserver(event, _, method, object) observers[#observers + 1] = { event = event, method = method, object = object } end
DAMAGERECEIVED = 99
function playClientEffectLoc(_, effect) effects[#effects + 1] = effect end
function printLuaError(message) errors[#errors + 1] = message end
function createEvent(delay, screenplay, method, object, parameter)
	events[#events + 1] = { delay = delay, screenplay = screenplay, method = method, object = object, parameter = parameter }
end
function LuaObjectMenuResponse(response) return response end

WALKIN, AI_STATIONARY, OBJECTDESTRUCTION, STARTCOMBAT, OBJECTDISABLED, ATTACKABLE, AI_FOLLOWING = 1, 1, 1, 2, 3, 1, 4
MustafarInstances = { resetHandlers = {}, badges = { victory_odf = 147 } }
function MustafarInstances:awardBadgeToPlayersInside(_, badge) self.awarded = badge end
MustafarInteriorSpawnData = {
	working_droid_factory = {
		buildingId = 700003781,
		spawns = {
			{ "working_hk_58_aurek", "aurek", 0, 0, 0, 0 },
			{ "working_hk_58_besh", "besh", 0, 0, 0, 0 },
			{ "working_devistator", "devistator", 0, 0, 0, 0 },
			{ "working_doom_bringer", "doom", 0, 0, 0, 0 },
			{ "working_master_droid_engineer", "engineer", 10, 0, 20, 0 },
			{ "working_super_repair_droid", "engineer", 0, 0, 0, 0 },
			{ "working_hand_of_doom", "mediumroom18", 0, 0, 0, 0 },
			{ "working_hand_of_doom", "mediumroom18", 0, 0, 0, 0 },
			{ "working_hand_of_doom", "mediumroom18", 0, 0, 0, 0 },
			{ "working_hand_of_doom", "mediumroom18", 0, 0, 0, 0 },
			{ "working_hand_of_doom", "mediumroom18", 0, 0, 0, 0 },
			{ "working_hand_of_doom", "mediumroom18", 0, 0, 0, 0 },
		},
	},
}

local function newObject()
	nextId = nextId + 1
	local object = { id = nextId }
	function object:getObjectID() return self.id end
	function object:isAiAgent() return self.ai == true end
	function object:isDead() return self.dead == true end
	function object:addObjectFlag() end
	function object:setScriptDamageImmune(value) self.immune = value end
	function object:isInCombat() return self.combat == true end
	function object:playEffect() end
	function object:getMaxHAM() return self.maxHAM or 100 end
	function object:getHAM() return self.ham or 100 end
	function object:getPlayersInRange() return self.players or {} end
	function object:getRootParent() return self.root end
	function object:getPositionX() return self.x or 0 end
	function object:getPositionY() return self.z or 0 end
	function object:getPositionZ() return self.y or 0 end
	function object:setNextPosition(x, y, z, cell) self.nextPosition = { x, y, z, cell } end
	function object:setFollowObject(target) self.follow = target end
	function object:addDefender(target) self.defender = target end
	function object:removeDefenders() self.defender = nil end
	function object:leash() self.defender, self.combat = nil, false end
	function object:setCustomObjectName(name) self.customName = name end
	function object:setMovementState(value) self.movement = value end
	function object:doAnimation(value) self.animation = value end
	function object:showFlyText(_, text) self.flyText = text end
	function object:inflictDamage(_, _, amount) self.damage = (self.damage or 0) + amount end
	function object:setMaxCondition(value) self.condition = value end
	function object:setConditionDamage(value) self.conditionDamage = value end
	function object:setPvpStatusBitmask(value) self.pvp = value end
	function object:getPvpStatusBitmask() return self.pvp or 1 end
	function object:healDamage(amount, pool) self.healed = (self.healed or 0) + 1 end
	function object:healPrimaryHAMIfOutOfCombat() self.healed = (self.healed or 0) + 3 end
	function object:getParentID() return self.parent end
	function object:setObjectMenuComponent(name) self.menu = name end
	function object:destroyObjectFromWorld() objects[self.id] = nil end
	function object:isPlayerCreature() return self.player == true end
	function object:isInRangeWithObject() return self.inRange ~= false end
	function object:sendSystemMessage(message) messages[#messages + 1] = message end
	function object:teleport(x, z, y, cell) self.x, self.y, self.z, self.parent = x, z, y, cell end
	objects[object.id] = object
	return object
end

local building = newObject()
objects[building.id] = nil
building.id = 700003781
objects[building.id] = building
building.cells = {}
building.cellList = {}
function building:isBuildingObject() return true end
function building:getNamedCell(name) return self.cells[name] end
function building:getTotalCellNumber() return #self.cellList end
function building:getCell(index) return self.cellList[index] end
function building:broadcastSpecificCellPermissions() end

for _, name in ipairs({ "hall1", "hall2", "hall7", "hall13", "centralroom28", "mainroom27", "smallroom4", "smallroom6", "smallroom11", "smallroom12", "smallroom20", "mediumroom10", "mediumroom18", "aurek", "besh", "devistator", "doom", "engineer" }) do
	local cell = newObject()
	cell.contents = {}
	function cell:getContainerObjectsSize() return #self.contents end
	function cell:getContainerObject(index) return self.contents[index + 1] end
	function cell:getContainerObjectIds()
		local ids = {}
		for _, object in ipairs(self.contents) do ids[#ids + 1] = object.id end
		if containerSnapshotHook then
			local hook = containerSnapshotHook
			containerSnapshotHook = nil
			hook()
		end
		return ids
	end
	function cell:setContainerInheritPermissionsFromParent(value) self.inherit = value end
	function cell:setContainerDefaultDenyPermission() self.deny = true end
	function cell:clearContainerDefaultDenyPermission() self.deny = false end
	function cell:setContainerDefaultAllowPermission() self.allow = true end
	function cell:clearContainerDefaultAllowPermission() self.allow = false end
	building.cells[name] = cell
	building.cellList[#building.cellList + 1] = cell
end

function spawnSceneObject(_, _, _, _, _, cell)
	if (cell == failedCell) then return nil end
	local object = newObject()
	object.parent = cell
	return object
end
function spawnMobile(_, name, _, x, y, z, _, cell)
	if (name == failedMobile) then return nil end
	spawns = spawns + 1
	local object = newObject()
	object.ai, object.name = true, name
	object.x, object.y, object.z, object.parent = x, y, z, cell
	return object
end

dofile("scripts/screenplays/dungeon/mustafar_trials/mustafarInteriorSpawns.lua")
dofile("scripts/screenplays/dungeon/mustafar_trials/mustafarWorkingDroidFactory.lua")
MustafarSherKar = MustafarSherKar or { buildingId = -1, onSpawn = function() end } -- interior spawns only compare building ids
local factory, interior = MustafarWorkingDroidFactory, MustafarInteriorSpawns
assert(type(factory.getDevistator) == "function" and type(factory.watchDevistator) == "function"
	and type(factory.restoreRepair) == "function")
local function key(name) return factory:getStateKey(name) end
local function slot(index) return "working_droid_factory:" .. index end
local function mobile(index) return objects[readData("mustafarInterior:" .. slot(index))] end
local function kill(index)
	local object = assert(mobile(index))
	object.dead = true
	interior:onMobileKilled(object)
	if (index <= 2) then
		factory:reconcileTwins(building)
	else
		local event = events[#events]
		assert(event.method == "onBossKilled" and event.object == building)
		factory:onBossKilled(building, event.parameter)
	end
end
local function useDevice(component, terminal, player)
	component:handleObjectMenuSelect(terminal, player, 20)
	local event = events[#events]
	assert(event.method == "useDevice" and event.object == building)
	factory:useDevice(building, event.parameter)
end
local function watchDevistator()
	factory:watchDevistator(building, slot(3) .. "|" .. mobile(3).id)
end

interior:start()
assert(spawns == 11 and not mobile(3).immune and mobile(6) == nil)
factory:start()
assert(building.cells.mainroom27.deny and building.cells.hall2.deny and building.cells.hall7.deny and building.cells.hall13.deny and building.cells.centralroom28.deny)
local terminal = assert(objects[readData(key("guardianTerminal"))])
local mainTerminal = assert(objects[readData(key("mainHallTerminal"))])
assert(terminal.menu == "MustafarGuardianTerminalMenuComponent")
assert(mainTerminal.menu == "MustafarMainHallTerminalMenuComponent")
assert(mobile(3).immune)

-- Assembly stations produce the current wave and stop when disabled.
local engineer = assert(mobile(5))
engineer.players = { newObject() }
engineer.combat = true
factory:watchEngineer(building, slot(5) .. "|" .. engineer.id)
local generation = readData(key("assemblyGeneration"))
local station1 = assert(objects[readData(key("assemblyStation1"))])
assert(station1.pvp == ATTACKABLE and readData(key("assemblyStage")) == 1)
local countBeforeWave = spawns
factory:spawnAssemblyWave(building, "1|" .. generation)
assert(spawns == countBeforeWave + 2 and events[#events].delay == 36000)
local corpseId = tonumber(string.match(readStringData(key("assemblyMobiles")), "^(%d+)"))
factory:onAssemblyDisabled(station1)
local disabled = events[#events]
factory:spawnAssemblyWave(building, "1|" .. generation)
assert(spawns == countBeforeWave + 2)

-- The 75% stage replaces even a station whose disable callback is still queued.
engineer.ham = 75
factory:watchEngineer(building, slot(5) .. "|" .. engineer.id)
local repairGeneration = readData(key("assemblyGeneration"))
assert(repairGeneration ~= generation and readData(key("assemblyStage")) == 3)
local replacementStation = assert(objects[readData(key("assemblyStation1"))])
assert(replacementStation ~= station1 and replacementStation.pvp == ATTACKABLE)
factory:disableAssemblyStation(building, disabled.parameter)
assert(readData(key("assemblyDisabled1")) == 0 and replacementStation.pvp == ATTACKABLE)
factory:spawnAssemblyWave(building, "1|" .. generation)
assert(spawns == countBeforeWave + 2)
factory:spawnAssemblyWave(building, "1|" .. repairGeneration)
factory:spawnAssemblyWave(building, "2|" .. repairGeneration)
assert(spawns == countBeforeWave + 6)
local repairIds = {}
for id in string.gmatch(readStringData(key("assemblyRepairDroids")), "%d+") do
	repairIds[#repairIds + 1] = tonumber(id)
	assert(objects[tonumber(id)].pvp == 0)
end
assert(#repairIds == 4)
local corpse, repairDroid = objects[corpseId], objects[repairIds[1]]
corpse.dead = true
factory:assignAssemblyRepairs(building)
assert(readData(repairDroid.id .. ":mustafarRepairJob") == corpseId)
assert(readData(corpseId .. ":mustafarRepairClaim") == repairDroid.id)
factory:onAssemblyRepairArrived(repairDroid)
local revive = events[#events]
assert(revive.method == "reviveAssemblyDroid" and revive.delay == 1000)
factory:reviveAssemblyDroid(building, revive.parameter)
assert(objects[corpseId] == nil and spawns == countBeforeWave + 7)
assert(readData(repairDroid.id .. ":mustafarRepairJob") == 0)
local revivedId = tonumber(string.match(readStringData(key("assemblyMobiles")), "(%d+),$"))
assert(objects[revivedId].name == "working_blastromech")
assert(readStringData(revivedId .. ":mustafarAssemblyType") == "")

-- Bomb droids become vulnerable after their patrol and detonate after three countdown ticks.
engineer.ham = 45
factory:watchEngineer(building, slot(5) .. "|" .. engineer.id)
local bombGeneration = readData(key("assemblyGeneration"))
factory:spawnAssemblyWave(building, "1|" .. bombGeneration)
local bombIds = {}
for id in string.gmatch(readStringData(key("assemblyMobiles")), "%d+") do
	if (objects[tonumber(id)] ~= nil and objects[tonumber(id)].name == "working_detonation_droid") then
		bombIds[#bombIds + 1] = tonumber(id)
	end
end
assert(#bombIds == 3)
local bomb, victim = objects[bombIds[1]], newObject()
victim.maxHAM = 2200
victim.player, victim.root = true, building
bomb.players = { victim }
local instanceEpoch = readData(key("instanceEpoch"))
local bombArgs = bomb.id .. "|" .. instanceEpoch
assert(bomb.pvp == 0)
factory:startAssemblyBombPath(building, bombArgs)
assert(bomb.nextPosition ~= nil)
factory:onAssemblyBombArrived(bomb)
factory:beginAssemblyBomb(building, bombArgs)
assert(bomb.pvp == 1 and bomb.follow == victim and bomb.flyText == "countdown_3")
factory:countdownAssemblyBomb(building, bombArgs .. "|2")
factory:countdownAssemblyBomb(building, bombArgs .. "|1")
factory:countdownAssemblyBomb(building, bombArgs .. "|0")
assert(victim.damage == 57 and objects[bomb.id] == nil)
assert(effects[#effects] == "clienteffect/combat_grenade_fragmentation.cef") -- a ground effect, so it outlives the bomb
local stoppedBomb = objects[bombIds[2]]
stoppedBomb.players = { victim }
local stoppedArgs = stoppedBomb.id .. "|" .. instanceEpoch
factory:startAssemblyBombPath(building, stoppedArgs)
factory:beginAssemblyBomb(building, stoppedArgs)
stoppedBomb.dead = true
factory:countdownAssemblyBomb(building, stoppedArgs .. "|2")
assert(victim.damage == 57 and stoppedBomb.flyText == "detonation_disabled")
factory:removeAssemblyBomb(building, stoppedArgs)
assert(objects[stoppedBomb.id] == nil)

engineer.combat = false
factory:watchEngineer(building, slot(5) .. "|" .. engineer.id)
assert(readData(key("engineerEngaged")) == 0 and engineer.healed == 3)
for _, id in ipairs(repairIds) do assert(objects[id] == nil) end
assert(replacementStation.pvp == 0)
engineer.players = {}

local inhibitor = assert(objects[readData(key("inhibitor"))])
local repair = assert(objects[readData(key("repair"))])
local operator = newObject()
operator.player, operator.parent = true, inhibitor.parent
useDevice(MustafarDevistatorInhibitorMenuComponent, inhibitor, operator)
assert(readData(operator.id .. ":mustafarInhibitor") == 0)
mobile(3).combat = true
factory:onDevistatorCombatStart(mobile(3), nil)
local firstStart = events[#events].parameter
useDevice(MustafarDevistatorInhibitorMenuComponent, inhibitor, operator)
local epoch = readData(key("devistatorEpoch"))
assert(readData(operator.id .. ":mustafarInhibitor") == epoch)
factory:handleDevistatorCombatStart(building, firstStart)
assert(readData(key("devistatorEpoch")) == epoch)
operator.parent = repair.parent
useDevice(MustafarDevistatorRepairMenuComponent, repair, operator)
assert(not mobile(3).immune and readData(key("repairDisabled")) == 1)
assert(events[#events].delay == 15000)
factory:restoreRepair(building, tostring(epoch))
assert(mobile(3).immune and readData(key("repairDisabled")) == 0)
operator.parent = inhibitor.parent
useDevice(MustafarDevistatorInhibitorMenuComponent, inhibitor, operator)
local oldEpoch = readData(key("devistatorEpoch"))
mobile(3).combat = false
watchDevistator()
assert(mobile(3).healed == 3)
mobile(3).combat = true
operator.parent = repair.parent
useDevice(MustafarDevistatorRepairMenuComponent, repair, operator)
assert(mobile(3).immune and oldEpoch ~= readData(key("devistatorEpoch")))

-- A new combat transition invalidates a repair window even if the poll missed the exit.
operator.parent = inhibitor.parent
useDevice(MustafarDevistatorInhibitorMenuComponent, inhibitor, operator)
operator.parent = repair.parent
useDevice(MustafarDevistatorRepairMenuComponent, repair, operator)
local previousEpoch = readData(key("devistatorEpoch"))
local eventCount = #events
factory:onDevistatorCombatStart(mobile(3), mobile(3))
assert(#events == eventCount)
factory:onDevistatorCombatStart(mobile(3), nil)
local combatEvent = events[#events]
assert(combatEvent.method == "handleDevistatorCombatStart" and combatEvent.object == building)
factory:handleDevistatorCombatStart(building, combatEvent.parameter)
assert(mobile(3).immune and readData(key("repairDisabled")) == 0 and readData(key("devistatorEpoch")) ~= previousEpoch)
factory:restoreRepair(building, tostring(previousEpoch))
assert(mobile(3).immune)

local player = newObject()
player.player, player.parent = true, mainTerminal.parent
player.inRange = false
MustafarMainHallTerminalMenuComponent:handleObjectMenuSelect(mainTerminal, player, 20)
assert(building.cells.mainroom27.deny)
player.inRange = true
MustafarMainHallTerminalMenuComponent:handleObjectMenuSelect(mainTerminal, player, 20)
assert(not building.cells.mainroom27.deny and readData(key("mainHallUnlocked")) == 1)
player.parent = terminal.parent
MustafarGuardianTerminalMenuComponent:handleObjectMenuSelect(terminal, player, 20)
assert(building.cells.hall2.deny and readData(key("guardianUnlocked")) == 0)

kill(1)
assert(events[#events].delay == factory.twinRespawnDelay * 1000 and events[#events].object == building)
now = now + factory.twinRespawnDelay * 1000 - 1
factory:reconcileTwins(building)
assert(events[#events].delay == 1 and mobile(1).dead)
kill(2)
assert(readData(key("twinsDefeated")) == 1)
factory:reconcileTwins(building)
assert(mobile(1) == nil)
MustafarGuardianTerminalMenuComponent:handleObjectMenuSelect(terminal, player, 20)
assert(not building.cells.hall2.deny and readData(key("guardianUnlocked")) == 1)

local replacedBoss = mobile(3)
interior:spawnSlot(nil, slot(3))
assert(mobile(3) == replacedBoss)
writeData("mustafarInterior:" .. slot(3), 999999)
interior:onMobileKilled(replacedBoss)
assert(building.cells.hall7.deny)
writeData("mustafarInterior:" .. slot(3), replacedBoss.id)
writeStringData(replacedBoss.id .. ":mustafarInteriorSlot", slot(3))
kill(3)
kill(4)
assert(not building.cells.hall7.deny and not building.cells.centralroom28.deny)
assert(readData(key("working_devistator:defeated")) == 1)
interior:spawnSlot(nil, slot(3))
assert(mobile(3) == nil)
factory:resetInstance(building, true)
assert(building.cells.mainroom27.deny and building.cells.hall2.deny and building.cells.hall7.deny and building.cells.centralroom28.deny)
assert(mobile(1) and mobile(2) and mobile(3) and mobile(4))
local count = spawns
factory:resetInstance(building, true)
assert(spawns == count)

-- A late event must not turn a post-deadline second kill into a successful pair.
kill(1)
now = now + factory.twinRespawnDelay * 1000
kill(2)
assert(readData(key("twinsDefeated")) == 0 and not mobile(1).dead and mobile(2).dead)
assert(readStringData(key("observed:besh")) ~= "")
factory:reconcileTwins(building)
assert(mobile(2).dead)
now = now + factory.twinRespawnDelay * 1000
factory:reconcileTwins(building)
assert(mobile(2) ~= nil)

-- A callback from before reset cannot respawn a newly killed twin early.
kill(1)
factory:resetInstance(building, true)
kill(1)
factory:reconcileTwins(building)
assert(mobile(1).dead)
now = now + factory.twinRespawnDelay * 1000
factory:reconcileTwins(building)
assert(mobile(1) ~= nil)

-- Both deaths remain valid even if the serialized callback runs after the deadline.
factory:resetInstance(building, true)
local aurek, besh = mobile(1), mobile(2)
aurek.dead = true
interior:onMobileKilled(aurek)
now = now + 14999
besh.dead = true
interior:onMobileKilled(besh)
now = now + 1000
factory:reconcileTwins(building)
assert(readData(key("twinsDefeated")) == 1 and mobile(1) == nil and mobile(2) == nil)

-- A death after the snapshot but before the deadline must not be expired by a later clock read.
factory:resetInstance(building, true)
kill(1)
now = now + 14999
snapshotHook = function()
	local other = mobile(2)
	other.dead = true
	interior:onMobileKilled(other)
	now = now + 2
end
factory:reconcileTwins(building)
assert(mobile(1).dead and readData(key("twinsDefeated")) == 0)
factory:reconcileTwins(building)
assert(readData(key("twinsDefeated")) == 1 and mobile(1) == nil and mobile(2) == nil)

-- A newer death observation must survive processing a stale snapshot.
factory:resetInstance(building, true)
writeStringData(key("observed:aurek"), slot(1) .. "|999999|" .. now .. "|0")
snapshotHook = function()
	local current = mobile(1)
	current.dead = true
	interior:onMobileKilled(current)
end
factory:reconcileTwins(building)
assert(readStringData(key("observed:aurek")):find("|" .. mobile(1).id .. "|", 1, true))
factory:reconcileTwins(building)
assert(mobile(1).dead and events[#events].delay == factory.twinRespawnDelay * 1000)

-- The engineer's replacement is the loot-bearing boss and alone opens hall13.
factory:resetInstance(building, true)
engineer = assert(mobile(5))
engineer.players, engineer.combat, engineer.ham = { newObject() }, true, 75
factory:watchEngineer(building, slot(5) .. "|" .. engineer.id)
repairGeneration = readData(key("assemblyGeneration"))
factory:spawnAssemblyWave(building, "1|" .. repairGeneration)
factory:spawnAssemblyWave(building, "2|" .. repairGeneration)
repairIds = {}
for id in string.gmatch(readStringData(key("assemblyRepairDroids")), "%d+") do
	repairIds[#repairIds + 1] = tonumber(id)
end
assert(#repairIds == 4)
kill(5)
local transform = events[#events]
assert(transform.method == "spawnEngineerFixer" and transform.delay == 33000)
assert(mobile(5) == nil and mobile(6) == nil and building.cells.hall13.deny)
factory:startEngineerTransform(building, transform.parameter)
for _, id in ipairs(repairIds) do assert(objects[id].nextPosition ~= nil) end
factory:animateEngineerTransform(building, transform.parameter .. "|0")
assert(objects[repairIds[1]].animation == "search" and objects[repairIds[4]].animation == "nervous")
failedMobile = "working_super_repair_droid"
factory:spawnEngineerFixer(building, transform.parameter)
assert(mobile(6) == nil and events[#events].method == "spawnEngineerFixer" and events[#events].delay == 10000)
failedMobile = nil
factory:spawnEngineerFixer(building, transform.parameter)
local fixer = assert(mobile(6))
assert(fixer.x == 9 and fixer.y == 0 and fixer.z == 19 and fixer.parent == building.cells.engineer.id)
for _, id in ipairs(repairIds) do assert(objects[id] == nil) end
factory:spawnEngineerFixer(building, transform.parameter)
assert(mobile(6) == fixer)
kill(6)
assert(not building.cells.hall13.deny and readData(key("engineerPhase")) == 2)
factory:spawnEngineerFixer(building, transform.parameter)
assert(mobile(6) == nil)
factory:resetInstance(building, true)
assert(building.cells.hall13.deny and mobile(5) ~= nil)
factory:spawnEngineerFixer(building, transform.parameter)
assert(mobile(6) == nil)

-- Reset removes a live fixer and rejects its subsequently queued death.
kill(5)
transform = events[#events]
factory:spawnEngineerFixer(building, transform.parameter)
fixer = assert(mobile(6))
fixer.dead = true
interior:onMobileKilled(fixer)
local oldFixerDeath = events[#events].parameter
factory:resetInstance(building, true)
factory:onBossKilled(building, oldFixerDeath)
assert(building.cells.hall13.deny and mobile(5) ~= nil and mobile(6) == nil and objects[fixer.id] == nil)

-- HK's approach triggers the blast and the timed Doom Bringer sequence.
factory:resetInstance(building, true)
local movedPlayer = newObject()
movedPlayer.player, movedPlayer.x, movedPlayer.y, movedPlayer.z = true, 27.5344, -24, 14.9757
movedPlayer.parent = building.cells.mainroom27.id
building.cells.mainroom27.contents = { movedPlayer }
containerSnapshotHook = function()
	movedPlayer.parent = 0
	building.cells.mainroom27.contents = {}
end
factory:watchHKTrigger(building)
assert(containerSnapshotHook == nil and readData(key("hkSpawned")) == 0)
local hkPlayer = newObject()
hkPlayer.player, hkPlayer.x, hkPlayer.y, hkPlayer.z = true, 27.5344, -24, 14.9757
hkPlayer.parent = building.cells.mainroom27.id
building.cells.mainroom27.contents = { hkPlayer }
local departing = newObject()
departing.player, departing.parent = true, building.cells.mainroom27.id
building.cells.mainroom27.contents = { departing, hkPlayer }
containerSnapshotHook = function()
	objects[departing.id] = nil
	building.cells.mainroom27.contents = { hkPlayer }
end
factory:watchHKTrigger(building)
local hk = assert(objects[readData(key("hkObject"))])
assert(hk.name == "hk47" and hk.pvp == 0 and hk.nextPosition ~= nil)
assert(containerSnapshotHook == nil)
hkPlayer.x, hkPlayer.z = 41, -0.938632
factory:watchHKTrigger(building)
assert(readData(key("hkDetonated")) == 1 and hkPlayer.x == 48 and hkPlayer.z == -1)
assert(effects[#effects] == "clienteffect/avatar_explosion_01.cef")
local doomEpoch = tostring(readData(key("instanceEpoch")))
factory:hkExplosion(building, doomEpoch .. "|2")
factory:hkExplosion(building, doomEpoch .. "|3")
factory:hkTaunt(building, doomEpoch)
assert(events[#events].method == "beginDoomEncounter" and events[#events].delay == 12000)
factory:beginDoomEncounter(building, doomEpoch)
local doomTarget = assert(objects[readData(key("doomTarget"))])
assert(doomTarget.condition == 200000 and doomTarget.pvp == ATTACKABLE)

-- Only one of the three active hands can be damaged; the boss activates after all six die.
local function countHands()
	local active, vulnerable = 0, 0
	for index = 7, 12 do
		local hand = mobile(index)
		if (hand ~= nil and not hand.dead and readData(hand.id .. ":mustafarDoomActive") == 1) then
			active = active + 1
			if (not hand.immune) then vulnerable = vulnerable + 1 end
		end
	end
	return active, vulnerable
end
local activeHands, vulnerableHands = countHands()
assert(activeHands == 3 and vulnerableHands == 1 and mobile(4).pvp == 0)
factory:cycleDoomHands(building, doomEpoch)
factory:cycleDoomHands(building, doomEpoch)
factory:cycleDoomHands(building, doomEpoch)
activeHands, vulnerableHands = countHands()
assert(activeHands == 3 and vulnerableHands == 1)
for _ = 1, 6 do
	local primary
	for index = 7, 12 do
		local hand = mobile(index)
		if (hand ~= nil and readData(hand.id .. ":mustafarDoomActive") == 1 and not hand.immune) then
			primary = hand
			break
		end
	end
	assert(primary ~= nil)
	primary.dead = true
	interior:onMobileKilled(primary)
	local handDeath = events[#events]
	assert(handDeath.method == "onDoomHandKilled")
	factory:onDoomHandKilled(building, handDeath.parameter)
	factory:cycleDoomHands(building, doomEpoch)
end
assert(readData(key("doomPhase")) == 2 and events[#events].method == "activateDoomBringer")
factory:activateDoomBringer(building, doomEpoch)
assert(mobile(4).pvp == 1)
kill(4)
assert(readData(key("doomPhase")) == 3 and not building.cells.centralroom28.deny and objects[doomTarget.id] == nil)

-- Destroying the pile fails the attempt, ejects players and resets all hands.
factory:resetInstance(building, true)
writeData(key("hkDetonated"), 1)
doomEpoch = tostring(readData(key("instanceEpoch")))
factory:beginDoomEncounter(building, doomEpoch)
doomTarget = assert(objects[readData(key("doomTarget"))])
writeData(key("doomPhase"), 2)
mobile(4).pvp = 1
factory:onDoomTargetDisabled(doomTarget)
kill(4)
assert(readData(key("doomPhase")) == 4 and events[#events].method == "closeDoomFailure")
assert(building.cells.centralroom28.deny)
function MustafarInstances:exitInstance(playerObject, name)
	playerObject.exited = name
end
factory:closeDoomFailure(building, doomEpoch)
assert(hkPlayer.exited == "working_droid_factory" and readData(key("doomPhase")) == 0)
for index = 7, 12 do assert(mobile(index) ~= nil) end
building.cells.mainroom27.contents = {}

-- Device uses and boss deaths queued before a reset cannot affect the new encounter.
operator.parent = inhibitor.parent
MustafarDevistatorInhibitorMenuComponent:handleObjectMenuSelect(inhibitor, operator, 20)
local staleUse = events[#events].parameter
local oldBoss = mobile(3)
oldBoss.dead = true
interior:onMobileKilled(oldBoss)
local staleBoss = events[#events].parameter
factory:resetInstance(building, true)
local newBoss = mobile(3)
assert(readStringData(oldBoss.id .. ":mustafarInteriorSlot") == "")
newBoss.combat = true
factory:useDevice(building, staleUse)
factory:onBossKilled(building, staleBoss)
factory:watchDevistator(building, slot(3) .. "|" .. oldBoss.id)
assert(readData(operator.id .. ":mustafarInhibitor") == 0)
assert(building.cells.hall7.deny and newBoss.immune and mobile(3) == newBoss)

objects[repair.id] = nil
watchDevistator()
assert(not mobile(3).immune and readData(key("devistatorDevicesReady")) == 0)

objects[inhibitor.id] = nil
failedCell = building.cells.smallroom4.id
factory:start()
assert(not mobile(3).immune and readData(key("devistatorDevicesReady")) == 0)

-- A missing terminal must be reported and must not trap players behind its door.
objects[terminal.id] = nil
failedCell = building.cells.mainroom27.id
factory:start()
assert(not building.cells.hall2.deny and building.cells.mainroom27.deny)
assert(#errors >= 1)

-- Damage logging: players and mobiles are watched once, every hit is logged and a 5 s summary follows.
do
	local before = #observers
	local watched, other = newObject(), newObject()
	watched.player, other.ai = true, true
	factory:watch(watched, "player")
	factory:watch(watched, "player")
	factory:watch(other, "working_blastromech")
	assert(#observers == before + 2 and observers[#observers].event == DAMAGERECEIVED)
	local key2 = function(name) return factory:getStateKey(name) end
	errors = {}
	factory:onDamageLogged(watched, other, 200)
	factory:onDamageLogged(other, watched, 90)
	factory:onDamageLogged(other, watched, 0)
	assert(errors[1] == "MustafarWorkingDroidFactory: hit working_blastromech -> player 200", errors[1])
	assert(errors[2] == "MustafarWorkingDroidFactory: hit player -> working_blastromech 90" and #errors == 2)
	assert(readData(key2("logIn")) == 200 and readData(key2("logOut")) == 90)
	-- The summary needs a player inside; it reports and then clears the totals.
	local cell = building.cellList[1]
	cell.contents[#cell.contents + 1] = watched
	cell.contents[#cell.contents + 1] = other
	watched.parent = cell.id
	now = now + 10000
	errors = {}
	factory:logTick(building)
	local summary = errors[#errors]
	assert(summary and string.find(summary, "fight: out 90 (1 hits, 18/s) in 200 (1 hits, 40/s) player Health 100/100 alive: mobiles 1", 1, true), summary)
	assert(readData(key2("logIn")) == 0 and readData(key2("logOutHits")) == 0)
	errors = {}
	factory:logTick(building)
	assert(#errors == 0)
	cell.contents[#cell.contents], cell.contents[#cell.contents - 1] = nil, nil
end

print("Mustafar Working Droid Factory tests passed")
