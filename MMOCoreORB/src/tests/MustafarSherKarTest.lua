-- Run from MMOCoreORB/bin: lua ../src/tests/MustafarSherKarTest.lua
local objects, data, events, observers = {}, {}, {}, {}
local nextId = 1000

ScreenPlay = {}
function ScreenPlay:new(value) return setmetatable(value, { __index = self }) end
function registerScreenPlay() end
function readData(key) return data[key] or 0 end
function writeData(key, value) data[key] = value end
function getSceneObject(id) return objects[id] end
function getRandomNumber(minimum) return minimum end
function createObserver(event, _, method, object) observers[#observers + 1] = { event = event, method = method, object = object } end
function createEvent(delay, _, method, object, parameter)
	events[#events + 1] = { delay = delay, method = method, object = object, parameter = parameter }
end
STARTCOMBAT, OBJECTDESTRUCTION, IMMOBILIZED = 1, 2, 3
LuaStringIdChatParameter = function()
	local message = {}
	function message:setTU() end
	function message:setTT() end
	function message:setDI() end
	function message:_getObject() return "message" end
	return message
end

-- Like the engine, SceneObject() returns one wrapper shared by every object.
local shared = { target = nil }
for _, name in ipairs({ "getObjectID", "getPositionX", "getPositionY", "getPositionZ", "getParentID", "isPlayerCreature",
	"isAiAgent", "isCreatureObject", "playEffect", "getContainerObjectsSize", "getContainerObject" }) do
	shared[name] = function(_, ...) return shared.target[name](shared.target, ...) end
end
function SceneObject(object) shared.target = object return shared end
function CreatureObject(object) return object end
function AiAgent(object) return object end

MustafarInstances = { badges = {} }
function MustafarInstances:awardBadge(pPlayer, badge) pPlayer.badge = badge end

local function newObject(x, z, y, parent)
	nextId = nextId + 1
	local object = { id = nextId, x = x or 0, z = z or 0, y = y or 0, parent = parent, damage = 0 }
	function object:getObjectID() return self.id end
	function object:getPositionX() return self.x end
	function object:getPositionY() return self.y end
	function object:getPositionZ() return self.z end
	function object:getParentID() return self.parent end
	function object:isPlayerCreature() return self.player == true end
	function object:isAiAgent() return self.ai == true end
	function object:isCreatureObject() return true end
	function object:isPet() return self.pet == true end
	function object:isDead() return self.dead == true end
	function object:isIncapacitated() return self.incapacitated == true end
	function object:isInCombat() return self.combat == true end
	function object:getFollowObject() return self.follow end
	function object:engageCombat(target) self.combat, self.follow = true, target end
	function object:getDamageMin() return 100 end
	function object:getDamageMax() return 100 end
	function object:hasState(state) return self.states ~= nil and self.states[state] == true end
	function object:setState(state) self.states = self.states or {} self.states[state] = true end
	function object:clearState(state) if (self.states) then self.states[state] = nil end end
	function object:playEffect(effect) self.played = self.played or {} self.played[#self.played + 1] = effect end
	function object:sendSystemMessage(message) self.message = message end
	function object:inflictDamage(_, _, amount) self.damage = self.damage + amount end
	function object:healDamage(amount) self.healed = (self.healed or 0) + amount end
	objects[object.id] = object
	return object
end

local cell = newObject()
objects[cell.id] = nil
cell.id = 700004562
objects[cell.id] = cell
cell.contents = {}
function cell:getContainerObjectsSize() return #cell.contents end
function cell:getContainerObject(index) return cell.contents[index + 1] end
local building = newObject()
objects[building.id] = nil
building.id = 700004561
objects[building.id] = building
function building:getTotalCellNumber() return 1 end
function building:getCell() return cell end
function BuildingObject(object) return object end

dofile("scripts/screenplays/dungeon/mustafar_trials/mustafarSherKar.lua")
local sk = MustafarSherKar

local names = { "sherkar", "sherkar_praetorian", "sherkar_praetorian", "sherkar_karling", "sherkar_symbiot" }
MustafarInteriorSpawnData = { sher_kar_cave = { spawns = {} } }
local mobs = {}
for i, name in ipairs(names) do
	MustafarInteriorSpawnData.sher_kar_cave.spawns[i] = { name }
	mobs[i] = newObject(i * 2, 0, 0, cell.id)
	mobs[i].ai = true
	data["mustafarInterior:sher_kar_cave:" .. i] = mobs[i].id
	cell.contents[#cell.contents + 1] = mobs[i]
end
local boss, praetorianA, praetorianB, karling, symbiot = mobs[1], mobs[2], mobs[3], mobs[4], mobs[5]
local player = newObject(0, 0, 0, cell.id)
player.player = true
cell.contents[#cell.contents + 1] = player
local far = newObject(500, 0, 0, cell.id)
far.player = true
cell.contents[#cell.contents + 1] = far

local function reset()
	for _, mob in ipairs(mobs) do mob.combat, mob.follow, mob.dead = nil, nil, nil end
	data["mustafarSherKar:active"] = 0
	events = {}
end

-- Spawning registers the combat observer on everything and the death observer on the boss only.
for i, name in ipairs(names) do sk:onSpawn(mobs[i], name) end
local deaths = 0
for _, observer in ipairs(observers) do
	if (observer.event == OBJECTDESTRUCTION) then deaths = deaths + 1 assert(observer.object == boss) end
end
assert(#observers == 6 and deaths == 1)

-- A second STARTCOMBAT notification carries the agent itself and is ignored.
assert(sk:onCombatStart(boss, boss) == 0 and #events == 0)

-- Aggro link: engaging any member pulls in the whole group, and the engaged one is not re-engaged.
reset()
praetorianA.combat, praetorianA.follow = true, player
sk:beginFight(praetorianA)
for _, mob in ipairs({ boss, praetorianB, karling, symbiot }) do assert(mob.combat and mob.follow == player) end
assert(data["mustafarSherKar:active"] == 1 and events[#events].method == "tick")

-- Regression: a dead karling used to leave a nil in the list and stop the link early.
reset()
karling.dead = true
praetorianA.combat, praetorianA.follow = true, player
sk:beginFight(praetorianA)
assert(boss.combat and symbiot.combat and praetorianB.combat and not karling.combat)
karling.dead = nil

-- The shared SceneObject wrapper must not make every distance zero.
assert(sk:distanceSquared(boss, player) == 4)
assert(sk:distanceSquared(boss, far) == 498 ^ 2)
assert(sk:distanceSquared(boss, newObject(0, 0, 0, 1)) == math.huge)

-- Targets: only living players in range, never the distant one.
local targets = sk:getTargets(boss, sk.aeRadiusSq)
assert(#targets == 1 and targets[1] == player)
player.incapacitated = true
assert(#sk:getTargets(boss, sk.aeRadiusSq) == 0)
player.incapacitated = nil

-- Cave-in and life tap use the scaled numbers; the tap also heals both attackers.
sk:caveIn(boss)
assert(player.damage == sk.aeDamage and far.damage == 0 and sk.aeDamage == 78)
assert(player.played[#player.played] == "clienteffect/cave_in_roof.cef" and far.played == nil)
player.damage = 0
symbiot.follow = player
sk:lifeTap(symbiot, boss)
assert(player.damage == sk.tapDamage and boss.healed == sk.tapBossHeal and symbiot.healed == sk.tapSymbiotHeal)
local drain = "clienteffect/mustafar/som_force_crystal_drain.cef"
assert(player.played[#player.played] == drain and boss.played[#boss.played] == drain)
player.damage = 0
symbiot.follow = far
sk:lifeTap(symbiot, boss)
assert(far.damage == 0 and player.damage == 0)

-- Shockwave roots only players that are not already rooted, and the release clears the state.
praetorianA.x = 0
sk:shockWave(praetorianA)
assert(player.states and player.states[IMMOBILIZED] and not (far.states and far.states[IMMOBILIZED]))
assert(events[#events].method == "releaseShock" and events[#events].delay == sk.shockDuration * 1000)
assert(player.played[#player.played] == "clienteffect/combat_special_defender_stun.cef"
	and praetorianA.played[#praetorianA.played] == "clienteffect/combat_special_attacker_berserk.cef")
sk:releaseShock(player)
assert(not player.states[IMMOBILIZED])
player:setState(IMMOBILIZED)
local before = #events
sk:shockWave(praetorianA)
assert(#events == before)
player:clearState(IMMOBILIZED)

-- Enrage: warning at the start of each interval, buff from tick 5 for 15 s, one extra 10% hit every third second.
reset()
data["mustafarSherKar:rageEnd"] = -1
boss.follow = player
player.damage = 0
sk:enrage(boss, 0)
assert(player.message == "@mustafar/sher_kar:enrage_warning" and player.damage == 0)
sk:enrage(boss, 5)
assert(data["mustafarSherKar:rageEnd"] == 20 and player.damage == 10)
assert(boss.played[#boss.played] == "clienteffect/combat_special_attacker_berserk.cef")
sk:enrage(boss, 6)
assert(player.damage == 10)
sk:enrage(boss, 8)
assert(player.damage == 20)
sk:enrage(boss, 20)
assert(player.damage == 20)

-- The fight loop: the cave-in lands on tick 0 and every 32 s, and the fight ends when the boss leaves combat.
reset()
data["mustafarSherKar:epoch"], data["mustafarSherKar:tick"], data["mustafarSherKar:active"] = 7, 0, 1
boss.combat = true
player.damage = 0
sk:tick(boss, "7")
assert(player.damage >= sk.aeDamage and data["mustafarSherKar:tick"] == 1 and events[#events].method == "tick")
sk:tick(boss, "6")
assert(data["mustafarSherKar:tick"] == 1)
data["mustafarSherKar:tick"] = 5
boss.combat = false
sk:tick(boss, "7")
assert(data["mustafarSherKar:active"] == 0 and data["mustafarSherKar:epoch"] == 8)

-- Killing the boss tells everyone in the cave and awards the badge.
sk:onBossKilled(boss)
assert(player.badge == 140 and far.badge == 140 and player.message == "@mustafar/sher_kar:sk_defeated")

print("Mustafar Sher Kar tests passed")
