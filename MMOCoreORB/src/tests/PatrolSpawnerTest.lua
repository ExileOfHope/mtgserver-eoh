-- Run from MMOCoreORB/bin: lua ../src/tests/PatrolSpawnerTest.lua
-- The agent stand-in copies how Core3 sends a creature home: notice a player, then walk straight to the home location.
local data, strings, events, observers, errors = {}, {}, {}, {}, {}

ScreenPlay = {}
function ScreenPlay:new(value) return setmetatable(value, { __index = self }) end
function registerScreenPlay() end
function isZoneEnabled() return true end
function printLuaError(message) errors[#errors + 1] = message end
LT_ERROR, AI_STATIONARY, DESTINATIONREACHED, OBJECTDESTRUCTION = 1, 4096, 1, 2
Logger = {}
function Logger:log(message) errors[#errors + 1] = message end
function getRandomNumber(low) return low and 1 end
function getWorldFloor(x, y) return x + y end
function writeData(key, value) data[key] = value end
function readData(key) return data[key] or 0 end
function deleteData(key) data[key] = nil end
function writeStringData(key, value) strings[key] = value end
function readStringData(key) return strings[key] or "" end
function deleteStringData(key) strings[key] = nil end
function createEvent(_, play, name, object) events[#events + 1] = { play = play, name = name, object = object } end
function createObserver(kind, play, name, object) observers[#observers + 1] = { kind = kind, play = play, name = name, object = object } end
function SceneObject(object) return object end
function CreatureObject(object) return object end
function AiAgent(object) return object end

local nextID = 100
local lastSpawned
function spawnMobile(zone, mobile, respawn, x, z, y)
	nextID = nextID + 1
	local o = { id = nextID, x = x, y = y, home = { x, z, y }, points = {}, orders = {}, combat = false }
	function o:getObjectID() return self.id end
	function o:isAiAgent() return true end
	function o:isDead() return false end
	function o:isInCombat() return self.combat end
	function o:addObjectFlag() end
	function o:getWorldPositionX() return self.x end
	function o:getWorldPositionY() return self.y end
	function o:clearPatrolPoints() self.points = {} end
	function o:setNextPosition(px, pz, py, cell)
		self.points[#self.points + 1] = { px, pz, py }
		self.orders[#self.orders + 1] = { home = self.home, to = { px, pz, py }, homeArgs = self.homeArgs, homeCell = self.homeCell }
	end
	-- The real binding reads its four arguments from the end of the list, and the last one as a pointer to a cell
	function o:setHomeLocation(...)
		local px, pz, py, cell = ...
		self.homeArgs, self.homeCell = select("#", ...), cell
		self.home = { px, pz, py }
	end
	lastSpawned = o
	return o
end

dofile("scripts/screenplays/spawner/patrol_spawner.lua")

local failures = 0
local function check(condition, message)
	if (not condition) then
		failures = failures + 1
		print("FAIL: " .. message)
	end
end
local function same(a, b) return a ~= nil and b ~= nil and a[1] == b[1] and a[2] == b[2] and a[3] == b[3] end
local function text(p) return p == nil and "nowhere" or string.format("(%g, %g)", p[1], p[3]) end

local play
local function spawn(patrol, member)
	data, strings, events, observers = {}, {}, {}, {}
	play = PatrolSpawner:new { screenplayName = "TestPatrols", zoneName = "mustafar", patrolData = { patrol } }
	play:spawnPatrol(nil, "1:" .. (member or 1))
	events = {}
	return lastSpawned
end
local function index(o) return data[o.id .. ":TestPatrols:patrolIndex"] end

-- Core3 reports the arrival, and the script's answer a second later sets the next leg
local function arrive(o, point)
	o.x, o.y, o.points = point[1], point[3], {}
	play:patrolDestinationReached(o)
	local queue = events
	events = {}
	for _, event in ipairs(queue) do play[event.name](play, event.object) end
end

local route = { spawn = { 0, 0, 0 }, pathType = "oscillate", count = 1, respawnMin = 1, respawnMax = 1, mobiles = { "miner" },
	points = { { 10, 0, 0 }, { 40, 0, 10 }, { 60, 0, 50 }, { 100, 0, 50 } } }

-- Every order to walk makes its own target the home, outdoors, so being sent home means walking on
local miner = spawn(route)
for leg = 1, 8 do
	local order = miner.orders[#miner.orders]
	check(#miner.orders == leg, "leg " .. leg .. ": expected one order to walk, got " .. #miner.orders - leg + 1)
	check(same(order.home, order.to), "leg " .. leg .. ": home is " .. text(order.home) .. ", walking to " .. text(order.to))
	check(order.homeArgs == 4 and order.homeCell == nil, "leg " .. leg .. ": home needs x, z, y and no cell, got " .. tostring(order.homeArgs) .. " arguments")
	arrive(miner, order.to)
end

-- Noticing a player halfway: it is sent home, arrives at its next point, and carries on from there without skipping any
miner = spawn(route)
arrive(miner, miner.points[1])
check(index(miner) == 2, "expected to walk to point 2, got " .. tostring(index(miner)))
miner.x, miner.y, miner.points = 25, 5, {}
arrive(miner, miner.home)
check(miner.x == 40 and miner.y == 10, "sent home from the second leg, it went to " .. miner.x .. ", " .. miner.y)
check(index(miner) == 3, "after being sent home it should walk to point 3, got " .. tostring(index(miner)))
check(miner.points[1] ~= nil and miner.points[1][1] == 60, "after being sent home its next target is " .. text(miner.points[1]))

-- A fight leaves the home alone: the creature goes back to the point it was walking to, not somewhere new
miner = spawn(route)
local home = miner.home
miner.combat = true
play:moveToCurrentPoint(miner)
check(#miner.orders == 1 and miner.home == home, "an order during a fight must change neither the target nor the home")
miner.combat = false
play:patrolWatchdog(miner)
check(#miner.orders == 2 and same(miner.home, miner.points[1]) and index(miner) == 1, "after a fight it should walk to the same point again")

-- Each member of a group has its own home, next to the others
local second = spawn(route, 2)
check(same(second.home, { 12.5, 10.5, -2 }), "second member's home is " .. text(second.home))

-- The chase limit is 256 m from home. On every real route the creature must stay well inside it.
local LIMIT = 256
local real = 0
dofile("scripts/screenplays/spawner/interest_area_spawner.lua")
for _, quarter in ipairs({ "Ne", "Nw", "Se", "Sw" }) do
	dofile("scripts/screenplays/spawner/mustafar_main_" .. quarter:lower() .. "_spawners.lua")
	for number, patrol in ipairs(_G["MustafarMain" .. quarter .. "Patrols"].patrolData) do
		real = real + 1
		local o, worst = spawn(patrol), 0
		for _ = 1, 2 * #patrol.points do
			worst = math.max(worst, math.sqrt((o.x - o.home[1]) ^ 2 + (o.y - o.home[3]) ^ 2))
			arrive(o, o.points[1])
		end
		check(worst < LIMIT / 2, string.format("%s patrol %d gets %.0f m from its home", quarter, number, worst))
	end
end
check(real == 13, "expected the 13 patrols on Mustafar, found " .. real)
check(#errors == 0, "unexpected errors: " .. table.concat(errors, "; "))

print(failures == 0 and "PatrolSpawnerTest: all checks passed" or "PatrolSpawnerTest: " .. failures .. " failed")
os.exit(failures == 0 and 0 or 1)
