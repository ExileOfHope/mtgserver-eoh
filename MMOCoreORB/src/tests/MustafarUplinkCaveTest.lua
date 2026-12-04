-- Run from MMOCoreORB/bin: lua ../src/tests/MustafarUplinkCaveTest.lua
local objects, data, strings, events, errors = {}, {}, {}, {}, {}
local now, nextId, failedName = 100000, 1000, nil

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
function readStringPairWithObjectLocks(_, _, a, b) return readStringData(a), readStringData(b), now end
function getSceneObject(id) return objects[id] end
function SceneObject(object) return object end
function TangibleObject(object) return object end
function CreatureObject(object) return object end
function AiAgent(object) return object end
function createObserver() end
function printLuaError(message) errors[#errors + 1] = message end
function createEvent(delay, screenplay, method, object, parameter)
	events[#events + 1] = { delay = delay, screenplay = screenplay, method = method, object = object, parameter = parameter }
end
ENTEREDBUILDING, OBJECTDISABLED, OBJECTDESTRUCTION, DESTINATIONREACHED, ATTACKABLE = 1, 2, 3, 4, 1
AI_NOAIAGGRO, AI_FOLLOW, AI_PATROLLING = 1, 2, 3
MustafarInstances = { resetHandlers = {} }
function MustafarInstances:hasPlayersInside() return true end

local function newObject(x, z, y, parent)
	nextId = nextId + 1
	local object = { id = nextId, x = x or 0, z = z or 0, y = y or 0, parent = parent }
	function object:getObjectID() return self.id end
	function object:getPositionX() return self.x end
	function object:getPositionY() return self.y end
	function object:getPositionZ() return self.z end
	function object:getParentID() return self.parent end
	function object:isPlayerCreature() return self.player == true end
	function object:isAiAgent() return self.ai == true end
	function object:isPet() return self.pet == true end
	function object:isDead() return self.dead == true end
	function object:isInCombat() return self.combat == true end
	function object:setMaxCondition(value) self.maxCondition = value end
	function object:setConditionDamage(value) self.condition = value end
	function object:getConditionDamage() return self.condition or 0 end
	function object:setPvpStatusBitmask(value) self.pvp = value end
	function object:setScriptDamageImmune(value) self.immune = value end
	function object:addObjectFlag() end
	function object:setMovementState(value) self.movement = value end
	function object:setNextPosition(a, b, c, cell) self.nextPosition = { a, b, c, cell } end
	function object:setFollowObject(target) self.follow = target end
	function object:clearPatrolPoints() self.nextPosition = nil end
	function object:addDefender(target) self.defender = target end
	function object:playEffect(effect) self.effect = effect end
	function object:sendSystemMessage(message) self.message = message end
	function object:healDamage(amount) self.healed = (self.healed or 0) + amount end
	function object:addTimedSkillModBuff(name, mod, value, duration) self.buff = { name, mod, value, duration } end
	function object:inflictDamage(_, _, amount) self.damage = (self.damage or 0) + amount end
	function object:getPlayersInRange() return {} end
	function object:destroyObjectFromWorld() objects[self.id] = nil end
	objects[object.id] = object
	return object
end

local building = newObject()
objects[building.id] = nil
building.id = 700003509
objects[building.id] = building
local cell = newObject()
objects[cell.id] = nil
cell.id = 700003510
objects[cell.id] = cell
cell.contents = {}
function cell:getContainerObjectsSize() return #self.contents end
function cell:getContainerObject(index) return self.contents[index + 1] end
local player = newObject(0, 0, 0, cell.id)
player.player = true
cell.contents[1] = player

function spawnSceneObject(_, _, x, z, y, parent)
	return newObject(x, z, y, parent)
end
function spawnMobile(_, name, _, x, z, y, _, parent)
	if (name == failedName) then return nil end
	local mobile = newObject(x, z, y, parent)
	mobile.ai, mobile.name = true, name
	return mobile
end

dofile("scripts/screenplays/dungeon/mustafar_trials/mustafarUplinkCave.lua")
local cave = MustafarUplinkCave
local function key(name) return cave:key(name) end
local function advance(point)
	local droid = assert(objects[readData(key("droid"))])
	droid.x, droid.z, droid.y = point[1], point[2], point[3]
	cave:advanceDroid(building, droid.id .. "|" .. readData(key("epoch")))
end

cave:begin(building)
assert(readData(key("phase")) == 1)
local epoch = readData(key("epoch"))
for i = 1, 4 do
	local lair = assert(objects[readData(key("lair" .. i))])
	assert(lair.maxCondition == 50000 and lair.pvp == ATTACKABLE)
end
now = now + 5000
cave:tick(building, tostring(epoch))
assert(objects[readData(key("bug1:1"))].immune)
local lair = assert(objects[readData(key("lair1"))])
cave:onLairDisabled(lair)
local lairEvent = events[#events].parameter
now = now + 20000
cave:tick(building, tostring(epoch))
assert(readData(key("bug1:2")) == 0)
cave:destroyLair(building, lairEvent)
assert(readData(key("lair1")) == 0 and readData(key("soldierEnabled1")) == 1)
local droid = assert(objects[readData(key("droid"))])
assert(droid.name == "som_link_relay_droid")

-- A destroyed relay forces the droid to reverse and replace it before the finale.
for i = 1, 11 do
	advance(cave.path[i])
	if (i == 6) then
		local relay = assert(objects[readData(key("relay2"))])
		relay:destroyObjectFromWorld()
		deleteData(key("relay2"))
	end
end
assert(readData(key("phase")) == 1 and readData(key("pathIndex")) == 10)
for i = 10, 2, -1 do advance(cave.path[i]) end
assert(readData(key("phase")) == 2)
local foreman = assert(objects[readData(key("foreman"))])
assert(foreman.immune)
for i = 1, 4 do assert(objects[readData(key("guard" .. i))]) end
now = now + 5000
cave:tick(building, tostring(epoch))
assert(not foreman.immune)
local drone = assert(objects[readData(key("foremanDrone1:1"))])
drone.x, drone.z, drone.y = foreman.x, foreman.z, foreman.y
now = now + 4000
cave:tick(building, tostring(epoch))
assert(foreman.healed == 10000)
assert(foreman.buff[2] == "combat_haste" and foreman.buff[3] == 50 and foreman.buff[4] == 18)
now = now + 1000
cave:tick(building, tostring(epoch))
assert(objects[drone.id] == nil)

foreman.dead = true
cave:onMobileKilled(foreman)
local death = events[#events].parameter
cave:handleDeath(building, death)
assert(readData(key("phase")) == 3 and player.message == "The uplink has been established.")
cave:reset(building)
assert(readData(key("phase")) == 0 and objects[droid.id] == nil)
cave:handleDeath(building, death)
cave:tick(building, tostring(epoch))
assert(readData(key("phase")) == 0)

failedName = "som_link_lava_beetle_foreman"
cave:begin(building)
epoch = readData(key("epoch"))
cave:beginForeman(building)
assert(readData(key("phase")) == 1 and events[#events].method == "retryForeman")
failedName = nil
cave:retryForeman(building, tostring(epoch))
assert(readData(key("phase")) == 2)

-- Reset removes encounter-owned objects/data and rejects delayed old-epoch work.
local tracked = readStringData(key("objects"))
cave:reset(building)
for id in string.gmatch(tracked, "%d+") do
	assert(objects[tonumber(id)] == nil)
	assert(readStringData(id .. ":uplinkRole") == "")
	assert(readData(id .. ":uplinkEpoch") == 0)
end
local eventCount = #events
cave:spawnGuard(building, epoch .. "|1")
cave:retryForeman(building, tostring(epoch))
cave:advanceDroid(building, droid.id .. "|" .. epoch)
cave:cleanupDroid(building, droid.id .. "|" .. epoch)
cave:tick(building, tostring(epoch))
assert(#events == eventCount and readData(key("phase")) == 0)

-- Occupancy gates entry; two queued entry events must not duplicate the encounter.
function MustafarInstances:hasPlayersInside() return false end
cave:begin(building)
assert(readData(key("phase")) == 0 and #events == eventCount)
function MustafarInstances:hasPlayersInside() return true end
cave:begin(building)
local firstObjects, firstEpoch = readStringData(key("objects")), readData(key("epoch"))
cave:begin(building)
assert(readStringData(key("objects")) == firstObjects and readData(key("epoch")) == firstEpoch)
cave:reset(building)

print("Mustafar Uplink Cave tests passed")
