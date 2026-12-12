-- Run from MMOCoreORB/bin: lua ../src/tests/MustafarInteriorPatrolTest.lua
-- The agent stand-in copies how Core3 ends a fight: it sends a creature straight to its home location and reports that arrival.
local data, strings, events, errors, cells, agents = {}, {}, {}, {}, {}, {}

ScreenPlay = {}
function ScreenPlay:new(value) return setmetatable(value, { __index = self }) end
function registerScreenPlay() end
function isZoneEnabled() return true end
function printLuaError(message) errors[#errors + 1] = message end
AI_STATIONARY, DESTINATIONREACHED, OBJECTDESTRUCTION, STARTCOMBAT = 4096, 1, 2, 3
function writeData(key, value) data[key] = value end
function readData(key) return data[key] or 0 end
function deleteData(key) data[key] = nil end
function writeStringData(key, value) strings[key] = value end
function readStringData(key) return strings[key] or "" end
function deleteStringData(key) strings[key] = nil end
function createEvent(_, play, name, object) events[#events + 1] = { play = play, name = name, object = object } end
function createObserver() end
function SceneObject(object) return object end
function CreatureObject(object) return object end
function AiAgent(object) return object end
function BuildingObject(object) return object end

local nextID = 0
local function newObject(o)
	nextID = nextID + 1
	o.id = nextID
	function o:getObjectID() return self.id end
	return o
end

-- Each building makes its cells when they are first asked for
local function building(id)
	local b = { id = id }
	function b:isBuildingObject() return true end
	function b:getNamedCell(name)
		local key = id .. name
		if (cells[key] == nil) then
			cells[key] = newObject {}
			cells[cells[key].id] = cells[key]
		end
		return cells[key]
	end
	return b
end
function getSceneObject(id)
	if (id == nil or id == 0) then return nil end
	return agents[id] or cells[id] or (id > 1000 and building(id)) or nil
end

local lastSpawned
function spawnMobile(_, mobile, _, x, z, y, _, cellID)
	local o = newObject { mobile = mobile, x = x, y = y, cellID = cellID, home = { x, z, y, cells[cellID] }, points = {}, orders = {}, combat = false }
	function o:isAiAgent() return true end
	function o:isDead() return false end
	function o:isInCombat() return self.combat end
	function o:addObjectFlag() end
	function o:getPositionX() return self.x end
	function o:getPositionY() return self.y end
	function o:getParentID() return self.cellID end
	function o:clearPatrolPoints() self.points = {} end
	function o:setNextPosition(px, pz, py, cell)
		self.points[#self.points + 1] = { px, pz, py, cells[cell] }
		self.orders[#self.orders + 1] = { home = self.home, to = self.points[#self.points] }
	end
	-- The real binding reads its four arguments from the end of the list, and the last one as a pointer to a cell
	function o:setHomeLocation(...)
		self.homeArgs = select("#", ...)
		self.home = { ... }
	end
	agents[o.id] = o
	lastSpawned = o
	return o
end

MustafarWorkingDroidFactory = { buildingId = 700003781, watch = function() end }
MustafarDecrepitDroidFactory = { buildingId = 700003549, watch = function() end }
MustafarSherKar = { buildingId = 1 }
dofile("scripts/screenplays/dungeon/mustafar_trials/mustafarInteriorSpawnData.lua")
dofile("scripts/screenplays/dungeon/mustafar_trials/mustafarInteriorSpawns.lua")

local failures = 0
local function check(condition, message)
	if (not condition) then
		failures = failures + 1
		print("FAIL: " .. message)
	end
end
local function same(a, b) return a ~= nil and b ~= nil and a[1] == b[1] and a[2] == b[2] and a[3] == b[3] and a[4] == b[4] end
local function text(p) return p == nil and "nowhere" or string.format("(%g, %g, %g)", p[1], p[2], p[3]) end

local play = MustafarInteriorSpawns
local function index(o) return readData(o.id .. ":mustafarInteriorPatrolIndex") end

-- Core3 reports the arrival, and the script's answer sets the next leg
local function arrive(o, point)
	o.x, o.y, o.cellID, o.points = point[1], point[3], point[4].id, {}
	events = {}
	play:patrolDestinationReached(o)
	local queue = events
	events = {}
	for _, event in ipairs(queue) do play[event.name](play, event.object) end
end

local patrols = 0
for key, instance in pairs(MustafarInteriorSpawnData) do
	for number, spawn in ipairs(instance.spawns) do
		if (spawn.patrol ~= nil) then
			patrols = patrols + 1
			local slot = key .. ":" .. number
			local count = #spawn.patrol

			-- Twice round: every order to walk makes its own target the home, in that target's cell
			play:spawnSlot(nil, slot)
			local droid = lastSpawned
			for leg = 1, 2 * count do
				local order = droid.orders[#droid.orders]
				local name = slot .. " leg " .. leg
				check(#droid.orders == leg, name .. ": expected one order to walk, got " .. #droid.orders - leg + 1)
				check(same(order.home, order.to), name .. ": home is " .. text(order.home) .. ", walking to " .. text(order.to))
				check(droid.homeArgs == 4, name .. ": home needs x, z, y and a cell, got " .. tostring(droid.homeArgs) .. " arguments")
				arrive(droid, order.to)
			end
			check(index(droid) == 1, slot .. ": expected to be back at point 1, got " .. index(droid))

			-- A fight halfway to the second point: it is sent home, which is that point, and carries on to the one after it
			arrive(droid, droid.points[1])
			local target = droid.points[1]
			droid.combat = true
			play:moveToCurrentPoint(droid)
			check(droid.points[1] == target, slot .. ": an order during a fight must not change the target")
			droid.combat = false
			arrive(droid, droid.home)
			check(droid.x == target[1] and droid.y == target[3], slot .. ": after a fight it went to " .. droid.x .. ", " .. droid.y .. ", not " .. text(target))
			check(index(droid) == 2 % count + 1, slot .. ": after a fight it should walk to point " .. 2 % count + 1 .. ", got " .. index(droid))
		end
	end
end

-- Droids that stand still keep the home they spawned at
play:spawnSlot(nil, "decrepit_droid_factory:1")
check(lastSpawned.homeArgs == nil and #lastSpawned.orders == 0, "a droid without a patrol was given a home or an order")

check(patrols == 4, "expected 4 patrols in the droid factories, found " .. patrols)
check(#errors == 0, "unexpected errors: " .. table.concat(errors, "; "))

print(failures == 0 and "MustafarInteriorPatrolTest: all checks passed" or "MustafarInteriorPatrolTest: " .. failures .. " failed")
os.exit(failures == 0 and 0 or 1)
