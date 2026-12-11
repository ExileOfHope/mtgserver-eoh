-- Run from MMOCoreORB/bin: lua ../src/tests/MustafarForemanConsumablesTest.lua
local now = 1000000
os.time = function() return now end

local screenData, applied, effects, radials = {}, {}, {}, {}
local buffResult = true

function readScreenPlayData(player, play, key) return screenData[key] or "" end
function writeScreenPlayData(player, play, key, value) screenData[key] = value end
function SceneObject(object) return object end
function CreatureObject(object) return object end
function LuaObjectMenuResponse(response) return response end

local player = {}
function player:applyMustafarFinaleClickBuff(name) applied[#applied + 1] = name return buffResult end
function player:sendSystemMessage() end
function player:playEffect(effect) effects[#effects + 1] = effect end
function player:isDead() return self.dead == true end
function player:isIncapacitated() return self.incapacitated == true end

local function item(path)
	local object = { carried = true }
	function object:getTemplateObjectPath() return path end
	function object:isASubChildOf() return self.carried end
	return object
end

dofile("scripts/screenplays/dungeon/mustafar_trials/mustafarFinaleClickItems.lua")

local stim = item("object/tangible/loot/generic/usable/mustafar_foreman_sprint_stim.iff")
local spray = item("object/tangible/loot/generic/usable/mustafar_foreman_cooling_spray.iff")
local shard = item("object/tangible/loot/generic/usable/jedi_relic_01_generic.iff")
local lair = item("object/tangible/loot/mustafar/lava_crystal_click.iff")

local function use(object)
	local before = #applied
	MustafarFinaleClickItemMenuComponent:handleObjectMenuSelect(object, player, 20)
	return applied[before + 1]
end

local function reset()
	screenData, applied, effects = {}, {}, {}
end

for object, buff in pairs({ [stim] = "sprint_stim", [spray] = "cooling_spray" }) do
	reset()
	assert(use(object) == buff, buff)
	assert(tonumber(screenData.long_reuse_4) == now + 1800, buff)
	assert(#effects == 0, buff)
end

-- A stim use locks the stim, spray and Shard for 1800s; the Lair Crystal is separate.
reset()
use(stim)
assert(use(lair) == "lair_crystal")
now = now + 1799
assert(use(spray) == nil and use(shard) == nil and use(stim) == nil)
now = now + 1
assert(use(spray) == "cooling_spray")

-- A Shard use locks them for its own 900s.
reset()
assert(use(shard) == "retaliation_shard")
now = now + 899
assert(use(stim) == nil)
now = now + 1
assert(use(stim) == "sprint_stim")

-- A refused buff spends no cooldown.
reset()
buffResult = false
use(stim)
assert(screenData.long_reuse_4 == nil)
buffResult = true

reset()
player.dead = true
assert(use(stim) == nil)
player.dead, player.incapacitated = false, true
assert(use(spray) == nil)
player.incapacitated = false
spray.carried = false
assert(use(spray) == nil)

-- The Shard's use locks these items for only 900s, so their text must not promise a 30 minute shared reuse.
for _, name in ipairs({ "sprint_stim", "cooling_spray" }) do
	local file = assert(io.open("scripts/object/custom_content/tangible/loot/generic_usable/mustafar_foreman_" .. name .. ".lua"))
	local text = file:read("*a")
	file:close()
	assert(not text:find("Shares a 30 minute reuse", 1, true), name)
	assert(text:find("Reusable after 30 minutes. Shares a reuse timer with", 1, true), name)
end

print("MustafarForemanConsumablesTest passed")
