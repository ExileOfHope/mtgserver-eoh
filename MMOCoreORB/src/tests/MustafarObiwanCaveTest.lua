-- Run from MMOCoreORB/bin: lua ../src/tests/MustafarObiwanCaveTest.lua
local objects, data, strings, events, errors, observers = {}, {}, {}, {}, {}, {}
local nextId, failedName, failLoot = 1000, nil, false
local rewards = {}
local allMinions = {}
local allBosses = {}
ScreenPlay = {}
function ScreenPlay:new(value) return setmetatable(value, { __index = self }) end
function registerScreenPlay() end
function isZoneEnabled() return true end
local rollMaximum = false
function getRandomNumber(minimum, maximum) return rollMaximum and maximum or minimum end
function readData(key) return data[key] or 0 end
function writeData(key, value) data[key] = value end
function deleteData(key) data[key] = nil end
function readStringData(key) return strings[key] or "" end
function writeStringData(key, value) strings[key] = value end
function deleteStringData(key) strings[key] = nil end
function readStringPairWithObjectLocks(_, _, a, b) return readStringData(a), readStringData(b), 0 end
function getSceneObject(id) return objects[id] end
function SceneObject(object) return object end
function CreatureObject(object) return object end
function AiAgent(object) return object end
function createObserver(event, _, method, object) observers[#observers + 1] = { event, method, object } end
function dropObserver(event, _, method, object) observers[#observers + 1] = { "drop", event, method, object } end
groundEffects = {}
function playClientEffectLoc(_, effect, _, x, z, y, cell) groundEffects[#groundEffects + 1] = { effect = effect, x = x, z = z, y = y, cell = cell } end
function printLuaError(message) errors[#errors + 1] = message end
function createEvent(delay, screenplay, method, object, parameter)
	events[#events + 1] = { delay = delay, screenplay = screenplay, method = method, object = object, parameter = parameter }
end
OBJECTDESTRUCTION, DAMAGERECEIVED = 1, 2
PLAYERKILLED, LOGGEDOUT, ZONESWITCHED = 3, 4, 5
MustafarInstances = { resetHandlers = {}, badges = { obiwan_story_good = 143, obiwan_story_bad = 142 }, awarded = {} }
function MustafarInstances:awardBadge(_, badge) self.awarded[#self.awarded + 1] = badge end
function MustafarInstances:hasPlayersInside() return true end
function MustafarInstances:exitInstance(player) player.exited = true end

local function newObject(x, z, y, parent)
	nextId = nextId + 1
	local object = { id = nextId, x = x or 0, z = z or 0, y = y or 0, parent = parent, ham = { [0] = 100, [3] = 100, [6] = 100 } }
	function object:getObjectID() return self.id end
	function object:getPositionX() return self.x end
	function object:getPositionY() return self.y end
	function object:getPositionZ() return self.z end
	function object:getParentID() return self.parent end
	function object:getSlottedObject(slot) if slot == "inventory" then return self.inventory end end
	function object:isInRangeWithObject(other, range)
		return self.parent == other.parent and (self.x - other.x) ^ 2 + (self.y - other.y) ^ 2 <= range ^ 2
	end
	function object:isPlayerCreature() return self.player == true end
	function object:isDead() return self.dead == true end
	function object:isIncapacitated() return self.incapacitated == true end
	function object:isInCombat() return self.combat == true end
	function object:getHAM(pool) return self.ham[pool] end
	function object:setPvpStatusBitmask(value) self.pvp = value end
	function object:setMoodString(value) self.mood = value end
	function object:faceObject(target, notify) self.facing = target end
	function object:clearDots() self.dotsCleared = (self.dotsCleared or 0) + 1 end
	function object:equipPrimaryWeapon() self.weaponEquipped = true end
	function object:getWeaponType() return 0 end
	function object:getPvpStatusBitmask() return self.pvp or 1 end
	function object:setScriptDamageImmune(value) self.immune = value end
	function object:setScriptNonlethalDamage(value) self.nonlethal = value end
	function object:setHamRegenDisabled(value) self.regenDisabled = value end
	function object:setFollowObject(target) self.follow = target end
	function object:addDefender(target) self.defender = target end
	function object:forcePeace() self.combat = false end
	function object:healPrimaryHAMIfOutOfCombat() self.ham = { [0] = 100, [3] = 100, [6] = 100 } end
	function object:doAnimation(value) self.animation = value end
	function object:playEffect(value) self.effect = value self.effects = (self.effects or 0) + 1 end
	function object:sendSystemMessage(value) self.message = value end
	function object:inflictDamage(_, pool, value) assert(pool == 0); self.damage = (self.damage or 0) + value end
	function object:setObjectMenuComponent(value) self.menu = value end
	function object:applyObiwanCrystalBuff() self.crystalBuff = true end
	function object:removeObiwanCrystalBuff() self.crystalBuff = false end
	function object:getFirstName() return "Tester" end
	function object:setHomeLocation(x, z, y, parent) self.home = { x, z, y, parent } end
	function object:setRunning(value) self.running = value end
	function object:setNextPosition(x, z, y, parent) self.nextPosition = { x, z, y, parent } end
	function object:destroyObjectFromWorld() objects[self.id] = nil end
	objects[object.id] = object
	return object
end
local building = newObject()
objects[building.id] = nil
building.id = 700003525
objects[building.id] = building
local cell = newObject()
objects[cell.id] = nil
cell.id = 700003526
objects[cell.id] = cell
cell.contents = {}
function cell:getContainerObjectsSize() return #self.contents end
function cell:getContainerObject(index) return self.contents[index + 1] end
local player = newObject(57, 0, 6, cell.id)
player.player = true
player.inventory = newObject()
cell.contents[1] = player
function createLoot(inventory, group)
	assert(inventory == player.inventory)
	if failLoot then return 0 end
	rewards[#rewards + 1] = group
	return #rewards
end
function spawnSceneObject(_, _, x, z, y, parent) return newObject(x, z, y, parent) end
function spawnMobile(_, name, _, x, z, y, _, parent)
	if (name == failedName) then return nil end
	local object = newObject(x, z, y, parent)
	object.name = name
	if (string.find(name, "finale_minion")) then allMinions[#allMinions + 1] = object end
	if (name == "som_dark_jedi_boss") then allBosses[#allBosses + 1] = object end
	return object
end

local chats = {}
function LuaStringIdChatParameter(text)
	local parameter = { text = text }
	function parameter:setTT(name) self.tt = name end
	function parameter:_getObject() return self end
	return parameter
end
function spatialChat(speaker, message) chats[#chats + 1] = { speaker = speaker, text = message.text, tt = message.tt } end
function spatialMoodChat(speaker, message, mood, chatType) chats[#chats + 1] = { speaker = speaker, text = message.text, tt = message.tt, mood = mood, chatType = chatType } end
local function spoken(key)
	for _, chat in ipairs(chats) do
		if (chat.text == "@mustafar/obiwan_finale:" .. key) then return chat end
	end
end
local function runEvents(method)
	for _, event in ipairs(events) do
		if (event.method == method) then MustafarObiwanCave[method](MustafarObiwanCave, event.object, event.parameter) end
	end
end

dofile("scripts/screenplays/dungeon/mustafar_trials/mustafarObiwanCave.lua")
local cave = MustafarObiwanCave
local function key(name) return cave:key(name) end
local function finishWave()
	local wave = readData(key("wave"))
	for index = 1, #cave.waves[wave] do
		local minion = assert(objects[readData(key("minion" .. index))])
		minion.dead = true
		cave:onMinionKilled(minion)
		cave:handleMinionDeath(building, events[#events].parameter)
	end
end

cave:watch(building)
assert(readData(key("phase")) == 1 and objects[readData(key("crystal"))].menu == "MustafarObiwanCrystalMenuComponent")
cave:watch(building)
assert(readData(key("phase")) == 2 and readData(key("owner")) == player.id)
local epoch = readData(key("epoch"))
cave:spawnBoss(building, tostring(epoch))
local boss = assert(objects[readData(key("boss"))])
assert(boss.immune and boss.nonlethal and boss.pvp == 0)
-- NGE choreography: posture runs one second (boss) and two seconds (Obi-Wan) after the spawn, then the boss goes home.
local moves = {}
for _, event in ipairs(events) do
	if (event.method == "moveNpc") then moves[#moves + 1] = event end
end
assert(#moves == 3 and moves[1].delay == 1000 and moves[1].parameter == epoch .. "|boss|posture"
	and moves[2].delay == 2000 and moves[2].parameter == epoch .. "|obiwan|posture"
	and moves[3].delay == 50000 and moves[3].parameter == epoch .. "|boss|home")
cave:moveNpc(building, moves[1].parameter)
assert(boss.nextPosition[1] == 53 and boss.nextPosition[3] == 5 and boss.running == true and boss.home[1] == 53)
cave:moveNpc(building, moves[3].parameter)
assert(boss.nextPosition[1] == 31 and boss.nextPosition[3] == 6)
local obiwanObject = assert(objects[readData(key("obiwan"))])
cave:moveNpc(building, moves[2].parameter)
assert(obiwanObject.nextPosition[1] == 53.8 and obiwanObject.nextPosition[3] == 5.9)
cave:spawnWave(building, epoch .. "|1")
assert(readData(key("phase")) == 3)
-- Minions are held (no pvp flags) while they run to their home point, and released with their original flags at engage time.
assert(#allMinions >= 1)
for _, minion in ipairs(allMinions) do assert(minion.pvp == 0 and minion.nextPosition and minion.running) end
local released = false
for _, event in ipairs(events) do
	if (event.method == "engageMinion") then
		cave:engageMinion(building, event.parameter)
		released = true
		break
	end
end
assert(released)
finishWave()
assert(events[#events].method == "spawnWave" and events[#events].delay == 14000)
failedName = "som_kenobi_finale_minion_melee"
cave:spawnWave(building, epoch .. "|2")
assert(readData(key("phase")) == 3 and readData(key("waveReady")) == 0)
local firstMinion = assert(objects[readData(key("minion1"))])
firstMinion.dead = true
cave:onMinionKilled(firstMinion)
cave:handleMinionDeath(building, events[#events].parameter)
failedName = nil
cave:spawnWave(building, epoch .. "|2")
assert(readData(key("phase")) == 4 and readData(key("minionDead1")) == 1)
for index = 2, 3 do
	local minion = assert(objects[readData(key("minion" .. index))])
	minion.dead = true
	cave:onMinionKilled(minion)
	cave:handleMinionDeath(building, events[#events].parameter)
end
assert(events[#events].method == "startFight" and events[#events].delay == 31000)
cave:startFight(building, epoch .. "|1")
assert(readData(key("phase")) == 5 and not boss.immune and boss.nonlethal and boss.follow == player)
assert(player.crystalBuff == true)
assert(observers[#observers - 2][1] == PLAYERKILLED and observers[#observers - 1][1] == LOGGEDOUT
	and observers[#observers][1] == ZONESWITCHED)
cave:windup(building, tostring(epoch))
local attack = events[#events].parameter
cave:onBossDamaged(boss, player, 2401)
cave:executeForceAttack(building, attack)
assert(player.damage == nil)
cave:windup(building, tostring(epoch))
attack = events[#events].parameter
cave:onBossDamaged(boss, player, 2400)
cave:executeForceAttack(building, attack)
assert(player.damage == 250)

local expectedRanges = { {250, 500}, {500, 1000}, {1000, 1500}, {1500, 2000} }
for _, phase in ipairs({5, 7}) do
	writeData(key("phase"), phase)
	for index, range in ipairs(expectedRanges) do
		for _, maximum in ipairs({false, true}) do
			for _, interruptDamage in ipairs({2399, 2400, 2401}) do
				rollMaximum = maximum
				cave:windup(building, tostring(epoch))
				local args = events[#events].parameter
				writeData(key("attack"), index)
				local before = player.damage
				cave:onBossDamaged(boss, player, interruptDamage)
				cave:executeForceAttack(building, args)
				assert(player.damage - before == (interruptDamage > 2400 and 0 or range[maximum and 2 or 1]))
			end
		end
	end
end
rollMaximum = false
writeData(key("phase"), 5)
cave:windup(building, tostring(epoch))
attack = events[#events].parameter
local before = player.damage
cave:onBossDamaged(boss, player, 1001)
cave:onBossDamaged(boss, player, 1001)
cave:executeForceAttack(building, attack)
assert(player.damage - before == 250) -- Separate hits do not accumulate toward the interrupt.

boss.ham[3] = 1
cave:watch(building)
assert(readData(key("phase")) == 9 and boss.immune)
cave:finishBossIntermission(building, epoch .. "|30")
assert(readData(key("phase")) == 10 and boss.ham[3] == 100)
cave:windup(building, tostring(epoch))
assert(readData(key("phase")) == 10)
cave:spawnWave(building, epoch .. "|3")
assert(readData(key("phase")) == 6)
finishWave()
assert(events[#events].method == "startFight" and events[#events].delay == 18000)
cave:startFight(building, epoch .. "|2")
assert(readData(key("phase")) == 7 and not boss.nonlethal and not boss.immune)
boss.dead = true
cave:onBossKilled(boss)
local death = events[#events].parameter
cave:handleBossDeath(building, death)
assert(readData(key("phase")) == 8 and player.crystalBuff == false)
local crystal = assert(objects[readData(key("crystal"))])
local stranger = newObject(57, 0, 6, cell.id)
stranger.player = true
local eventCount = #events
MustafarObiwanCrystalMenuComponent:handleObjectMenuSelect(crystal, stranger, 20)
assert(#events == eventCount)
MustafarObiwanCrystalMenuComponent:handleObjectMenuSelect(crystal, player, 20.0)
local choice = events[#events].parameter
failLoot = true
cave:completeChoice(building, choice)
assert(readData(key("phase")) == 8 and #rewards == 0 and objects[crystal.id] ~= nil)
failLoot = false
cave:completeChoice(building, choice)
cave:completeChoice(building, choice)
assert(readData(key("phase")) == 11 and #rewards == 1 and rewards[1] == "mustafar_finale_retaliation_reward")
assert(groundEffects[#groundEffects].effect == "clienteffect/mustafar/som_force_crystal_destruction.cef"
	and groundEffects[#groundEffects].cell == cave.cellId)
assert(objects[crystal.id] == nil)
cave:reset(building)
assert(readData(firstMinion.id .. ":obiEpoch") == 0 and readData(firstMinion.id .. ":obiWave") == 0
	and readData(firstMinion.id .. ":obiIndex") == 0)
cave:handleBossDeath(building, death)
assert(readData(key("phase")) == 0 and objects[boss.id] == nil)
cave:initialize(building)
crystal = assert(objects[readData(key("crystal"))])
writeData(key("owner"), player.id)
writeData(key("phase"), 8)
cave:completeChoice(building, choice)
assert(#rewards == 1)
MustafarObiwanCrystalMenuComponent:handleObjectMenuSelect(crystal, player, 21)
cave:completeChoice(building, events[#events].parameter)
assert(#rewards == 2 and rewards[2] == "mustafar_finale_lair_crystal_reward")
for _, event in ipairs({ PLAYERKILLED, LOGGEDOUT, ZONESWITCHED }) do
	player:applyObiwanCrystalBuff()
	createObserver(event, "MustafarObiwanCave", "onOwnerBuffCleanup", player)
	cave:onOwnerBuffCleanup(player)
	assert(player.crystalBuff == false)
end

-- The first nearby player owns the shared cave; another player cannot take over.
cave:reset(building)
cave:initialize(building)
cell.contents = { player, stranger }
cave:watch(building)
assert(readData(key("owner")) == player.id)
local ownerEpoch = readData(key("epoch"))
cave:watch(building)
assert(readData(key("owner")) == player.id and readData(key("epoch")) == ownerEpoch)

-- Same-zone exits, disappeared owners, death and incapacitation invalidate callbacks.
for _, reason in ipairs({ "exit", "missing", "dead", "incapacitated" }) do
	cave:reset(building)
	cave:initialize(building)
	writeData(key("owner"), player.id)
	writeData(key("phase"), 5)
	player:applyObiwanCrystalBuff()
	local staleEpoch = readData(key("epoch"))
	local damageBefore = player.damage
	if reason == "exit" then player.parent = 0
	elseif reason == "missing" then objects[player.id] = nil
	elseif reason == "dead" then player.dead = true
	else player.incapacitated = true end
	cave:watch(building)
	assert(readData(key("phase")) == 0 and readData(key("owner")) == 0)
	if reason ~= "missing" then assert(player.crystalBuff == false) end
	local eventCount = #events
	cave:spawnBoss(building, tostring(staleEpoch))
	cave:spawnWave(building, staleEpoch .. "|1")
	cave:startFight(building, staleEpoch .. "|1")
	cave:executeForceAttack(building, staleEpoch .. "|1")
	assert(#events == eventCount and player.damage == damageBefore)
	objects[player.id] = player
	player.parent, player.dead, player.incapacitated = cell.id, false, false
	player:removeObiwanCrystalBuff()
end

-- NGE speech sequence and the minion move into the main room.
local obiwanId = readData(key("obiwan"))
assert(spoken("som_obi_crystal_speech1") and spoken("som_obi_crystal_speech1").tt == "Tester")
for _, line in ipairs({ "som_dark_jedi_attack_minions_1", "som_dark_jedi_attack_minions_2" }) do
	assert(spoken(line), line)
end
-- Delayed lines are queued with the NGE offsets (delay, speaker, key).
local queued = {}
for _, event in ipairs(events) do
	if (event.method == "speak") then
		local _, who, line = string.match(event.parameter, "^(%d+)|(%a+)|([%w_]+)$")
		queued[line] = { event.delay, who }
	end
end
for line, expected in pairs({
	som_obi_crystal_speech2 = { 5000, "obiwan" }, som_dark_jedi_crystal_speech1 = { 26000, "boss" },
	som_dark_jedi_cannot_defeat_me = { 8000, "boss" }, som_obi_be_careful = { 11000, "obiwan" },
	som_dark_jedi_destroy_you_myself = { 8000, "boss" }, som_obi_be_careful2 = { 13000, "obiwan" },
	som_dark_jedi_snap_you_half = { 25000, "boss" },
}) do
	assert(queued[line] and queued[line][1] == expected[1] and queued[line][2] == expected[2], line)
end
-- Minions spawn 1.5-3 m from the dark Jedi's hold position (33, 4.7) and are sent to their home point near (55, 6).
assert(#allMinions >= 1)
for _, object in ipairs(allMinions) do
	local dx, dy = object.x - 33, object.y - 4.7
	assert(dx ^ 2 + dy ^ 2 >= 2.2499 and dx ^ 2 + dy ^ 2 <= 9.0001 and object.parent == cell.id)
end
assert(allBosses[1] and allBosses[1].x == 33 and allBosses[1].y == 4.7)

-- Dark Jedi speech howls with the malevolent mood; Obi-Wan's carries no mood.
local sawBoss, sawObi = false, false
for _, chat in ipairs(chats) do
	if chat.mood ~= nil then
		if string.find(chat.text, "som_dark_jedi", 1, true) then
			assert(chat.chatType == 45 and (chat.mood == 184 or chat.mood == 49)); sawBoss = true
		elseif string.find(chat.text, "som_obi", 1, true) then
			assert(chat.chatType == 0 and chat.mood == 0); sawObi = true
		end
	end
end
assert(sawBoss and sawObi)

print("Mustafar Obi-Wan Cave tests passed")
