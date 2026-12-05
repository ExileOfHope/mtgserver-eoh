-- Run from MMOCoreORB/bin: lua ../src/tests/MustafarMensixSequenceTest.lua
local data, events, log, objects, errors = {}, {}, {}, {}, {}
ScreenPlay = {}
function ScreenPlay:new(value) return setmetatable(value, { __index = self }) end
function registerScreenPlay() end
function readData(key) return data[key] or 0 end
function writeData(key, value) data[key] = value end
function deleteData(key) data[key] = nil end
function getSceneObject(id) return objects[id] end
function createEvent(delay, screenplay, method, object, parameter)
	events[#events + 1] = { delay = delay, method = method, object = object, parameter = parameter }
end
function printLuaError(message) errors[#errors + 1] = message end
local function note(...) log[#log + 1] = table.concat({ ... }, " ") end
function spatialChat(pMobile, message) note(pMobile.name, "say", message) end
function playClientEffectLoc(pMobile, effect, _, x) note(pMobile.name, "effect", effect, x) end

local function actor(id, name, x, y, cell)
	local o = { name = name, x = x, y = y, cell = cell }
	function o:getPositionX() return self.x end
	function o:getPositionY() return self.y end
	function o:getPositionZ() return 0 end
	function o:getParentID() return self.cell end
	function o:clearPatrolPoints() end
	function o:setNextPosition(nx, _, ny, ncell) note(self.name, "move", nx, ny, ncell) end
	function o:faceObject(target) note(self.name, "face", target.name) end
	function o:updateDirection(angle) note(self.name, "turn", string.format("%.2f", angle)) end
	function o:doAnimation(animation) note(self.name, "animation", animation) end
	function o:setMoodString(mood) note(self.name, "mood", mood) end
	function o:setRunning(running) self.running = running end
	function o:getNumberOfPlayersInRange() return self.players or 1 end
	objects[id] = o
	data["mensix:actor:" .. name] = id
	return o
end
function SceneObject(object) return object end
function CreatureObject(object) return object end
function AiAgent(object) return object end

MustafarMensixData = { buildingId = 1, nodes = { { actor = "spot", cell = "far", x = 10, z = 0, y = 0 },
	{ actor = "east", cell = "near", x = 5, z = 0, y = 0 } } }
MustafarMensix = { getCellId = function(_, _, name) return name == "far" and 200 or 100 end }
objects[1] = {}
MustafarMensixSequences = {
	test = {
		{ t = 2, actor = "one", action = "moveTo", target = "spot", data = "walk" },
		{ t = 3, actor = "two", action = "say", data = "hi" },
		{ t = 4, actor = "one", action = "faceTo", target = "two" },
		{ t = 6, actor = "two", action = "faceTo", target = "east" },
		{ t = 7, actor = "two", action = "animation", data = "wave1" },
		{ t = 8, actor = "two", action = "setAnimationMood", data = "angry" },
		{ t = 9, actor = "two", action = "effect", target = "east", data = "x.cef" },
		{ t = 10, actor = "one", action = "moveTo", target = "spot" },
		{ t = 20, action = "goto", data = "0" },
	},
}
dofile("scripts/screenplays/dungeon/mustafar_trials/mustafarMensixSequence.lua")
local s = MustafarMensixSequence
local one, two = actor(11, "one", 0, 0, 100), actor(12, "two", 0, 0, 100)

local function pop(method)
	for i, event in ipairs(events) do
		if (event.method == method) then
			return table.remove(events, i)
		end
	end
	error("no pending " .. method)
end
local function run(method)
	local event = pop(method)
	s[method](s, event.object, event.parameter)
	return event
end

s.enabled = { "test" }
s:startAll()
assert(run("step").delay == 2000, "first row waits for its own time")
assert(log[#log] == "one move 10 0 200", "moveTo walks to the node's cell")
assert(run("step").delay == 1000 and log[#log] == "two say @test:hi", "other actors carry on while one walks")

-- row 3 belongs to the walking actor: held until it has arrived and the slack has passed
run("step")
assert(log[#log] == "two say @test:hi" and events[#events].method == "step" and events[#events].delay == 1000)
run("watchMove")
assert(#events == 2, "not arrived: keep watching and keep holding")
one.x, one.cell = 10, 200
run("watchMove")
run("step")
assert(log[#log] == "two say @test:hi", "arrival alone is not enough")
assert(run("finishMove").delay == s.arrivalSlack * 1000)
run("step")
assert(log[#log] == "one face two")

run("step")
assert(log[#log] == "two turn 1.57", "facing a waypoint turns toward it (+x is a quarter turn)")
run("step") assert(log[#log] == "two animation wave1")
run("step") assert(log[#log] == "two mood angry")
run("step") assert(log[#log] == "two effect x.cef 5")
local count = #log
run("step") assert(#log == count, "moveTo without walk or run does nothing, as in NGE")
run("step")
assert(events[#events].method == "step" and events[#events].delay == 2000, "goto restarts at the first row's time")
run("step") assert(log[#log] == "one move 10 0 200")

-- a move that never completes is re-issued, then abandoned so the loop cannot freeze
one.x, one.cell = 0, 100
events = {}
s:watchMove(one, "one|spot|test")
for i = 2, s.moveTimeout do
	if (#events > 0) then run("watchMove") end
end
assert(#events == 0 and readData("mensix:moving:one") == 0 and #errors == 1)
local moves = 0
for _, line in ipairs(log) do if (line == "one move 10 0 200") then moves = moves + 1 end end
assert(moves > 3, "waypoint re-issued while stuck")

-- short moves can carry their own, smaller slack
events = {}
data["mensix:moving:one"] = 1
one.x, one.cell = 10, 200
s.sequenceSlack = { test = 1 }
s:watchMove(one, "one|spot|test")
assert(run("finishMove").delay == 1000)
s:watchMove(one, "one|spot|other")
assert(run("finishMove").delay == s.arrivalSlack * 1000)
assert(s.sequenceSlack.test == 1)
dofile("scripts/screenplays/dungeon/mustafar_trials/mustafarMensixSequence.lua")
assert(MustafarMensixSequence.sequenceSlack.must_cantina1 == 1 and MustafarMensixSequence.sequenceSlack.must_miner_patrol == 1.5)

-- a shortened gap replaces the source delay before that row; the arrival hold still applies
s = MustafarMensixSequence
assert(s.rowGaps.must_miner_patrol[83] == 1 and s.rowGaps.must_miner_patrol[120] == 10)
s.rowGaps = { test = { [3] = 0.5 } }
events, data["mensix:moving:one"], data["mensix:moving:two"] = {}, nil, nil
data["mensix:seq:test"] = 1
s:step(nil, "test")
assert(events[#events].method == "step" and events[#events].delay == 500)

-- run and walk are both passed on to the AI
s:startMove(one, "test", "one", "spot", true)
assert(one.running == true)
s.enabled, s.startingMoods = { "test" }, {}
events, data["mensix:moving:one"] = {}, nil
s:perform("test", { actor = "one", action = "moveTo", target = "spot", data = "walk" })
assert(one.running == false)
s:perform("test", { actor = "one", action = "moveTo", target = "spot", data = "run" })
assert(one.running == true)

-- nobody near means the NPC is not walking: neither time out nor give up
events, errors, data["mensix:moving:one"] = {}, {}, 1
one.x, one.cell, one.players = 0, 100, 0
data["mensix:walked:one"] = 0
s:watchMove(one, "one|spot|test")
for i = 1, s.moveTimeout * 2 do run("watchMove") end
assert(#errors == 0 and readData("mensix:moving:one") == 1 and readData("mensix:walked:one") == 0)
one.players = 1
run("watchMove")
assert(readData("mensix:walked:one") == 1, "counting resumes once a player is near")

-- starting moods are applied when their sequence starts
log, events = {}, {}
s.startingMoods = { test = { two = "sorry" } }
s:startAll()
assert(log[#log] == "two mood sorry")

-- every NGE sequence is enabled, and every actor and target in the real data resolves
dofile("scripts/screenplays/dungeon/mustafar_trials/mustafarMensixSequence.lua")
s = MustafarMensixSequence
dofile("scripts/screenplays/dungeon/mustafar_trials/mustafarMensixData.lua")
dofile("scripts/screenplays/dungeon/mustafar_trials/mustafarMensixSequenceData.lua")
local actors, nodes, enabled = {}, {}, {}
for _, npc in ipairs(MustafarMensixData.npcs) do if (npc.actor) then actors[npc.actor] = true end end
for _, node in ipairs(MustafarMensixData.nodes) do nodes[node.actor] = true end
for _, name in ipairs(s.enabled) do enabled[name] = true end
local total = 0
for name, rows in pairs(MustafarMensixSequences) do
	total = total + 1
	assert(enabled[name], name .. " not enabled")
	for _, row in ipairs(rows) do
		assert(row.actor == nil or actors[row.actor], name .. ": no actor " .. tostring(row.actor))
		assert(row.target == nil or actors[row.target] or nodes[row.target], name .. ": no target " .. tostring(row.target))
	end
end
assert(total == #s.enabled and total == 9)
assert(s.startingMoods.must_mining_traveler.male_traveler == "sorry")
assert(s.startingMoods.must_mining_traveler.female_traveler == "angry")

print("MustafarMensixSequence: OK")
