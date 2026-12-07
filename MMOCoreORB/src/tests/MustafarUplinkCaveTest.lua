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
local observers = {}
function createObserver(event, _, method, object) observers[#observers + 1] = { event = event, method = method, object = object } end
local groundEffects = {}
function playClientEffectLoc(_, effect, planet, x, z, y, cell)
	groundEffects[#groundEffects + 1] = { effect = effect, planet = planet, x = x, z = z, y = y, cell = cell }
end
function printLuaError(message) errors[#errors + 1] = message end
function createEvent(delay, screenplay, method, object, parameter)
	events[#events + 1] = { delay = delay, screenplay = screenplay, method = method, object = object, parameter = parameter }
end
ENTEREDBUILDING, OBJECTDISABLED, OBJECTDESTRUCTION, DESTINATIONREACHED, ATTACKABLE, DAMAGERECEIVED = 1, 2, 3, 4, 1, 5
AI_NOAIAGGRO, AI_FOLLOW, AI_PATROLLING = 1, 2, 3
MustafarInstances = { resetHandlers = {}, badges = { victory_kubaza = 146 } }
function MustafarInstances:awardBadgeToPlayersInside() end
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
	function object:getOptionsBitmask() return self.options or 256 end
	function object:setOptionsBitmask(value) self.options = value end
	function object:getPvpStatusBitmask() return self.pvp or 0 end
	function object:setScriptDamageImmune(value) self.immune = value end
	function object:setIgnorePlayer(value) self.ignorePlayer = value end
	function object:addObjectFlag() end
	function object:setMovementState(value) self.movement = value end
	function object:setHomeLocation(a, b, c, cell) self.home = { a, b, c, cell } end
	function object:setNextPosition(a, b, c, cell) self.nextPosition = { a, b, c, cell } end
	function object:setFollowObject(target) self.follow = target end
	function object:clearPatrolPoints() self.nextPosition = nil end
	function object:addDefender(target) self.defender = target end
	function object:playEffect(effect) self.effect = effect end
	function object:sendSystemMessage(message) self.message = message end
	function object:getMaxHAM() return self.maxHAM or 1000 end
	function object:getHAM() return self.ham or self.maxHAM or 1000 end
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
assert(cave.beetlesEnabled == true)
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
	assert(lair.maxCondition == 10900 and lair.pvp == ATTACKABLE and lair.options == 0)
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
assert(droid.name == "som_link_relay_droid" and droid.ignorePlayer == true)
-- The droid regenerates 3.6% of its maximum Health a second out of combat only.
droid.maxHAM, droid.healed, droid.combat = 1100, 0, false
cave:tick(building, tostring(epoch))
assert(droid.healed == 39)
droid.combat, droid.healed = true, 0
cave:tick(building, tostring(epoch))
assert(droid.healed == 0)
droid.combat = false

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
foreman.maxHAM = 25800
player.maxHAM = 2200
player.x, player.z, player.y = foreman.x, foreman.z, foreman.y
now = now + 4000
cave:tick(building, tostring(epoch))
assert(foreman.healed == 2167) -- 8.4% of the foreman's maximum Health
assert(foreman.buff[2] == "combat_haste" and foreman.buff[3] == 50 and foreman.buff[4] == 18)
now = now + 1000
cave:tick(building, tostring(epoch))
assert(objects[drone.id] == nil)
assert(player.damage == 286) -- 13% of a 2,200-Health player, not a flat 2,500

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

-- Entry starts the encounter at once, and only while someone is inside.
cave:onEnter(building, player)
assert(readData(key("phase")) == 1)
cave:reset(building)
function MustafarInstances:hasPlayersInside() return false end
cave:onEnter(building, player)
assert(readData(key("phase")) == 0)
function MustafarInstances:hasPlayersInside() return true end

-- Damage logging: every hit is logged (the minimum is 1 so 47-145 beetle hits show), players are watched once, and a
-- summary line reports damage in and out, the first player's Health and what is still alive.
do
	local function count(method, role)
		local n = 0
		for _, o in ipairs(observers) do
			if (o.event == DAMAGERECEIVED and o.method == method and strings[o.object.id .. ":uplinkLogRole"] == role) then n = n + 1 end
		end
		return n
	end
	assert(cave.damageLog == true and cave.logMinDamage == 1)
	cave:reset(building)
	cave:begin(building)
	local logEpoch = readData(key("epoch"))
	assert(count("onDamageLogged", "lair") == 4)
	cave:onEnter(building, player)
	cave:onEnter(building, player)
	assert(count("onDamageLogged", "player") == 1) -- no duplicate observer on re-entry
	now = now + 6000
	cave:tick(building, tostring(logEpoch))
	local bug = assert(objects[readData(key("bug1:1"))])
	assert(strings[bug.id .. ":uplinkLogRole"] == "bug")
	errors = {}
	cave:onDamageLogged(player, bug, 90)
	cave:onDamageLogged(bug, player, 1200)
	cave:onDamageLogged(bug, player, 0)
	assert(errors[1] == "MustafarUplinkCave: hit bug -> player 90" and errors[2] == "MustafarUplinkCave: hit player -> bug 1200")
	assert(#errors == 2)
	player.ham, player.maxHAM = 1800, 2200
	now = now + 6000
	errors = {}
	cave:tick(building, tostring(logEpoch))
	local summary
	for _, e in ipairs(errors) do if (string.find(e, "MustafarUplinkCave fight:", 1, true)) then summary = e end end
	assert(summary and string.find(summary, "out 1200 (1 hits, 240/s) in 90 (1 hits, 18/s) player Health 1800/2200", 1, true), summary)
	assert(string.find(summary, "bugs ", 1, true) and string.find(summary, "lairs 4", 1, true))
	now = now + 6000
	errors = {}
	cave:tick(building, tostring(logEpoch))
	for _, e in ipairs(errors) do assert(not string.find(e, "fight:", 1, true)) end -- quiet windows are not logged
	player.maxHAM = 2200
	errors = {}
	player.x, player.z, player.y = bug.x, bug.z, bug.y
	cave:explode(bug, 0.13)
	assert(errors[#errors] == "MustafarUplinkCave: explosion bug -> player 286", errors[#errors])
	-- The blast is a ground effect at the beetle, so it still shows when the beetle is destroyed straight away.
	local blast = groundEffects[#groundEffects]
	assert(blast.effect == "clienteffect/exp_ap_landmine.cef" and blast.planet == "mustafar" and blast.cell == cave.cellId
		and blast.x == bug.x and blast.z == bug.z and blast.y == bug.y)
	cave:reset(building)
end

-- Core3's SceneObject() returns one shared wrapper: wrapping a second object repoints the first. The Uplink distance check
-- held both at once and always returned 0, so every explosion hit everyone and every drone "arrived" at once (2026-12-06).
do
	local plain, current = SceneObject, nil
	local shared = setmetatable({}, { __index = function(_, name)
		local member = current[name]
		if (type(member) == "function") then return function(_, ...) return member(current, ...) end end
		return member
	end })
	SceneObject = function(object) current = object; return shared end
	local near, far = newObject(0, 0, 0, cell.id), newObject(3, 0, 4, cell.id)
	local elsewhere = newObject(3, 0, 4, cell.id + 1)
	assert(cave:distanceSquared(near, far) == 25, cave:distanceSquared(near, far))
	assert(cave:distanceSquared(far, near) == 25)
	assert(cave:distanceSquared(near, elsewhere) == math.huge)
	SceneObject = plain
end

-- Live configuration: no beetle spawns, and the droid's home follows each waypoint so it is not walked back to the start.
cave.beetlesEnabled = false
cave:reset(building)
function MustafarInstances:hasPlayersInside() return true end
cave:begin(building)
local offEpoch = readData(key("epoch"))
for _ = 1, 3 do
	now = now + 30000
	cave:tick(building, tostring(offEpoch))
end
for i = 1, 4 do
	for slot = 1, 8 do assert(readData(key("bug" .. i .. ":" .. slot)) == 0) end
	for slot = 1, 3 do assert(readData(key("soldier" .. i .. ":" .. slot)) == 0) end
end
local offDroid = assert(objects[readData(key("droid"))])
assert(offDroid.nextPosition and offDroid.home)
assert(offDroid.home[1] == cave.path[1][1] and offDroid.home[3] == cave.path[1][3] and offDroid.home[4] == objects[cave.cellId])

print("Mustafar Uplink Cave tests passed")
