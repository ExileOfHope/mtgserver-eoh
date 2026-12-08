-- Run from MMOCoreORB/bin: lua ../src/tests/MustafarStaticSpawnsTest.lua
local spawned, errors, floorCalls, logged = {}, {}, {}, {}
local zoneEnabled = true

ScreenPlay = {}
function ScreenPlay:new(value) return setmetatable(value, { __index = self }) end
function registerScreenPlay() end
function isZoneEnabled(zone) return zoneEnabled and zone == "mustafar" end
function printLuaError(message) errors[#errors + 1] = message end
LT_INFO = 4
Logger = {}
function Logger:log(message, level) logged[#logged + 1] = message end
-- Template loading gives some factionless NPCs a random chat mood; mimic it on every third spawn
local rolled = 0
AI_STATIONARY = 4096

-- Terrain stand-in: the floor at or below the reference height is 2 m under it
function getWorldFloor(x, y, zone, reference)
	floorCalls[#floorCalls + 1] = { x = x, y = y, zone = zone, reference = reference }
	return reference - 2
end

function spawnMobile(zone, mobile, respawn, x, z, y, yaw, cell)
	if (mobile == "missing_template") then
		return nil
	end

	rolled = rolled + 1
	local randomMood = rolled % 3 == 0
	local o = { zone = zone, mobile = mobile, respawn = respawn, x = x, z = z, y = y, yaw = yaw, cell = cell, flags = 0,
		moodID = randomMood and 7 or 0, mood = randomMood and "happy" or "neutral" }
	function o:setCustomObjectName(name) self.name = name end
	function o:setPvpStatusBitmask(mask) self.pvp = mask end
	function o:addObjectFlag(flag) self.flags = self.flags + flag end
	function o:getMoodString() return self.mood end
	function o:setMood(id) self.moodID = id; self.mood = id == 0 and "neutral" or "happy" end
	function o:setMoodString(mood) self.mood = mood; self.moodSetWithID = self.moodID end
	spawned[#spawned + 1] = o
	return o
end
function SceneObject(object) return object end
function CreatureObject(object) return object end
function AiAgent(object) return object end

dofile("scripts/screenplays/static_spawns/mustafar_corpse_data.lua")
dofile("scripts/screenplays/static_spawns/mustafar_static_spawns.lua")

local failures = 0
local function check(condition, message)
	if (not condition) then
		failures = failures + 1
		print("FAIL: " .. message)
	end
end

-- Every corpse spawns once, outdoors, never respawning, and lies dead, named and harmless
MustafarStaticSpawnsScreenPlay:start()
check(#spawned == 16, "expected 16 corpses, got " .. #spawned)
check(#errors == 0, "unexpected errors: " .. table.concat(errors, "; "))

local counts = {}
for i, o in ipairs(spawned) do
	local source = MustafarCorpseData.corpses[i]
	counts[o.mobile] = (counts[o.mobile] or 0) + 1
	check(o.zone == "mustafar", "corpse " .. i .. " zone " .. tostring(o.zone))
	check(o.cell == 0, "corpse " .. i .. " is not outdoors")
	check(o.respawn == 0, "corpse " .. i .. " respawn " .. tostring(o.respawn))
	check(o.x == source.x and o.y == source.y, "corpse " .. i .. " moved from its source position")
	check(o.z == source.z - 2, "corpse " .. i .. " was not placed on the floor below its source height")
	check(o.yaw == source.yaw, "corpse " .. i .. " yaw " .. tostring(o.yaw) .. " is not its generated heading")
	check(o.mood == "npc_dead_01", "corpse " .. i .. " mood " .. tostring(o.mood))
	check(o.moodID == 0 and o.moodSetWithID == 0, "corpse " .. i .. " kept a chat mood ID, so the client would show it standing")
	check(o.name == source.name, "corpse " .. i .. " name " .. tostring(o.name))
	check(o.pvp == 0, "corpse " .. i .. " is attackable")
	check(o.flags == AI_STATIONARY, "corpse " .. i .. " is not stationary")
end
check(#logged == 5, "expected the 5 rolled chat moods to be logged, got " .. #logged)
check(logged[1] ~= nil and logged[1]:find("happy", 1, true) ~= nil, "rolled mood not named in the log")
check(counts.som_dying_miner == 12, "dying miners " .. tostring(counts.som_dying_miner))
check(counts.som_kenobi_treasure_hunter_corpse_mix == 3, "treasure hunters " .. tostring(counts.som_kenobi_treasure_hunter_corpse_mix))
check(counts.som_reporter_talper == 1, "Talper " .. tostring(counts.som_reporter_talper))
check(#floorCalls == 16 and floorCalls[1].zone == "mustafar" and floorCalls[1].reference == MustafarCorpseData.corpses[1].z,
	"getWorldFloor must be asked for the floor at or below the source height")

-- The quest corpses stay out (they belong to the Kenobi treasure-hunter quest work)
for _, corpse in ipairs(MustafarCorpseData.corpses) do
	check(not corpse.mobile:match("_0%d$"), "quest corpse " .. corpse.mobile .. " in the ambient data")
end

-- A failed spawn is reported and the rest still spawn
spawned, errors = {}, {}
local saved = MustafarCorpseData.corpses[1].mobile
MustafarCorpseData.corpses[1].mobile = "missing_template"
MustafarStaticSpawnsScreenPlay:start()
MustafarCorpseData.corpses[1].mobile = saved
check(#spawned == 15, "after a failed spawn expected 15, got " .. #spawned)
check(#errors == 1 and errors[1]:find("missing_template", 1, true) ~= nil, "failed spawn not reported")

-- Nothing spawns while Mustafar is disabled
spawned, errors, zoneEnabled = {}, {}, false
MustafarStaticSpawnsScreenPlay:start()
check(#spawned == 0, "spawned with the zone disabled")

if (failures > 0) then
	print(failures .. " failure(s)")
	os.exit(1)
end

print("MustafarStaticSpawnsTest: all checks passed")
