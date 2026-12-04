-- Run from MMOCoreORB/bin: lua ../src/tests/MustafarInstanceResetTest.lua
local data, events = {}, {}

ScreenPlay = {}
function ScreenPlay:new(value) return setmetatable(value, { __index = self }) end
function registerScreenPlay() end
function readData(key) return data[key] or 0 end
function writeData(key, value) data[key] = value end
function deleteData(key) data[key] = nil end
function SceneObject(object) return object end
function createEvent(delay, screenplay, method, object, parameter)
	events[#events + 1] = { delay = delay, screenplay = screenplay, method = method, object = object, parameter = parameter }
end

dofile("scripts/screenplays/dungeon/mustafar_trials/mustafarInstances.lua")

local building = {}
function building:getObjectID() return 123 end
local player = {}
function player:isPlayerCreature() return true end
local occupied, resets = false, 0
function MustafarInstances:hasPlayersInside() return occupied end
function MustafarInstances:resetInstance() resets = resets + 1 end

local instances = MustafarInstances
instances:onExitInstance(building, player)
instances:onExitInstance(building, player)
assert(#events == 2 and events[1].delay == 600000 and events[2].delay == 600000)
instances:checkReset(building, events[1].parameter)
assert(resets == 0)
instances:checkReset(building, events[2].parameter)
assert(resets == 1)

instances:onExitInstance(building, player)
occupied = true
instances:checkReset(building, events[3].parameter)
assert(resets == 1)
occupied = false
instances:onExitInstance(building, player)
instances:checkReset(building, events[3].parameter)
assert(resets == 1)
instances:checkReset(building, events[4].parameter)
assert(resets == 2)

print("Mustafar instance reset tests passed")
