-- Run from MMOCoreORB/bin: lua ../src/tests/MustafarDecrepitDroidFactoryTest.lua
local objects, data, strings, events, messages, errors, suis = {}, {}, {}, {}, {}, {}, {}
local now, nextId, randomValue = 100000, 1000, nil

ScreenPlay = {}
function ScreenPlay:new(value) return setmetatable(value, { __index = self }) end
function registerScreenPlay() end
function isZoneEnabled() return true end
function getTimestampMilli() return now end
function getRandomNumber(minimum) return randomValue or minimum end
function readData(key) return data[key] or 0 end
function writeData(key, value) data[key] = value end
function deleteData(key) data[key] = nil end
function readStringData(key) return strings[key] or "" end
function writeStringData(key, value) strings[key] = value end
function deleteStringData(key) strings[key] = nil end
function getSceneObject(id) return objects[id] end
function SceneObject(object) return object end
function BuildingObject(object) return object end
function CreatureObject(object) return object end
function printLuaError(message) errors[#errors + 1] = message end
function createEvent(delay, screenplay, method, object, parameter)
	events[#events + 1] = { delay = delay, screenplay = screenplay, method = method, object = object, parameter = parameter }
end
local observers = {}
function createObserver(event, _, method, object) observers[#observers + 1] = { event = event, method = method, object = object } end
function LuaObjectMenuResponse(response) return response end
WALKIN, OBJECTDESTRUCTION, STARTCOMBAT, DAMAGERECEIVED = 1, 1, 2, 99

local function newSui(kind, screenplay, callback)
	local sui = { kind = kind, screenplay = screenplay, callback = callback }
	sui.setTitle = function(value) sui.title = value end
	sui.setPrompt = function(value) sui.prompt = value end
	sui.setTargetNetworkId = function(value) sui.target = value end
	sui.setForceCloseDistance = function(value) sui.closeDistance = value end
	sui.hideCancelButton = function() sui.noCancel = true end
	sui.sendTo = function(player) sui.player = player; suis[#suis + 1] = sui end
	return sui
end
SuiMessageBox = { new = function(screenplay, callback) return newSui("message", screenplay, callback) end }
SuiInputBox = { new = function(screenplay, callback) return newSui("input", screenplay, callback) end }

MustafarInstances = { resetHandlers = {}, badges = { victory_ddf = 145 } }
function MustafarInstances:awardBadgeToPlayersInside(_, badge) self.awarded = badge end
function MustafarInstances:exitInstance(player, key) self.exited = { player, key } end

local function newObject()
	nextId = nextId + 1
	local object = { id = nextId }
	function object:getObjectID() return self.id end
	function object:isDead() return self.dead == true end
	function object:isInCombat() return self.combat == true end
	function object:getMaxHAM() return self.maxHAM or 100 end
	function object:getHAM() return self.ham or self.maxHAM or 100 end
	function object:isAiAgent() return self.name ~= nil end
	function object:getPositionX() return self.x or 0 end
	function object:getPositionY() return self.z or 0 end
	function object:getPositionZ() return self.y or 0 end
	function object:getParentID() return self.parent end
	function object:showFlyText(_, text) self.flyText = text end
	function object:inflictDamage(attacker, _, amount) self.damage = (self.damage or 0) + amount; self.damagedBy = attacker end
	function object:setObjectMenuComponent(name) self.menu = name end
	function object:destroyObjectFromWorld() objects[self.id] = nil; self.destroyed = true end
	function object:isPlayerCreature() return self.player == true end
	function object:isInRangeWithObject() return self.inRange ~= false end
	function object:sendSystemMessage(message) messages[#messages + 1] = message end
	function object:engageCombat(target) self.target = target end
	function object:getMainDefender() return self.mainDefender end
	function object:applyMustafarDecrepitDebuff(name)
		self.debuffs = self.debuffs or {}
		self.debuffs[name] = (self.debuffs[name] or 0) + 1
		return true
	end
	objects[object.id] = object
	return object
end

local building = newObject()
objects[building.id] = nil
building.id = 700003549
objects[building.id] = building
building.cells, building.cellList = {}, {}
function building:isBuildingObject() return true end
function building:getNamedCell(name) return self.cells[name] end
function building:getTotalCellNumber() return #self.cellList end
function building:getCell(index) return self.cellList[index] end
function building:broadcastSpecificCellPermissions() end

for _, name in ipairs({ "hall1", "hall2", "hall5", "hall13", "mainroom27", "smallroom4", "smallroom11", "smallroom12",
	"smallroom20", "smallroom21", "smallroom23", "smallroom26", "mediumroom10", "centralroom28" }) do
	local cell = newObject()
	cell.contents = {}
	function cell:getContainerObjectIds()
		local ids = {}
		for _, object in ipairs(self.contents) do ids[#ids + 1] = object.id end
		return ids
	end
	function cell:setContainerInheritPermissionsFromParent() end
	function cell:setContainerDefaultDenyPermission() self.deny = true end
	function cell:clearContainerDefaultDenyPermission() self.deny = false end
	function cell:setContainerDefaultAllowPermission() end
	function cell:clearContainerDefaultAllowPermission() end
	building.cells[name] = cell
	building.cellList[#building.cellList + 1] = cell
end
local cells = building.cells

local spawned = {}
function spawnSceneObject(_, template, x, y, z, cell)
	local object = newObject()
	object.template, object.parent = template, cell
	return object
end
function spawnMobile(_, name, _, x, y, z, yaw, cell)
	local object = newObject()
	object.name, object.x, object.y, object.z, object.yaw, object.parent = name, x, y, z, yaw, cell
	spawned[#spawned + 1] = object
	return object
end

dofile("scripts/screenplays/dungeon/mustafar_trials/mustafarDecrepitDroidFactory.lua")
local factory = MustafarDecrepitDroidFactory
local component = MustafarDecrepitTerminalMenuComponent
local function key(name) return factory:getStateKey(name) end
local function terminal(name) return assert(objects[readData(key(name))], name) end
local function lastMessage() return messages[#messages] end
local function popEvent(method)
	for i = #events, 1, -1 do
		if (events[i].method == method) then
			return table.remove(events, i)
		end
	end
	error("no event " .. method)
end
local function runEvent(method)
	local event = popEvent(method)
	factory[method](factory, event.object, event.parameter)
	return event
end
local function menuLabel(name)
	local response = {}
	function response:addRadialMenuItem(id, _, label) self.id, self.label = id, label end
	component:fillObjectMenuResponse(terminal(name), response, nil)
	return response.label
end

local player = newObject()
player.player, player.maxHAM = true, 2200
local function moveTo(cellName)
	for _, cell in pairs(cells) do
		for i = #cell.contents, 1, -1 do
			if (cell.contents[i] == player) then table.remove(cell.contents, i) end
		end
	end
	table.insert(cells[cellName].contents, player)
	player.parent = cells[cellName].id
end
local function use(name)
	local object = terminal(name)
	for cellName, cell in pairs(cells) do
		if (cell.id == object.parent) then moveTo(cellName) end
	end
	component:handleObjectMenuSelect(object, player, 20)
end

-- Start: thirteen terminals, the gated rooms locked, smallroom11 left open, OR-5 on the mediumroom10 floor.
factory:start()
local terminalCount = 0
for name in pairs(factory.terminals) do
	terminal(name)
	terminalCount = terminalCount + 1
end
assert(terminalCount == 13)
assert(terminal("powerCore").template == "object/tangible/dungeon/mustafar/decrepit_droid_factory/master_power_core.iff")
assert(terminal("data1").menu == "MustafarDecrepitTerminalMenuComponent")
for _, room in ipairs({ "mainroom27", "hall2", "hall5", "smallroom12", "hall13", "centralroom28" }) do
	assert(cells[room].deny, room)
end
assert(not cells.smallroom11.deny)
local colonel = assert(objects[readData(key("colonel"))])
assert(colonel.name == "som_decrepit_colonel_or5" and colonel.x == 63 and colonel.y == -38 and colonel.z == -50
	and colonel.yaw == 90 and colonel.parent == cells.mediumroom10.id)
assert(MustafarInstances.resetHandlers.decrepit_droid_factory ~= nil)
assert(#errors == 0, errors[1])

-- Range and cell checks.
player.inRange = false
use("mainHall")
assert(cells.mainroom27.deny)
player.inRange = true

-- Main hall.
assert(menuLabel("mainHall") == "@mustafar/decrepit_droid_factory:decrepit_open_main_hall")
use("mainHall")
assert(not cells.mainroom27.deny and lastMessage() == "@mustafar/decrepit_droid_factory:access_granted")
use("mainHall")
assert(lastMessage() == "@mustafar/decrepit_droid_factory:decrepit_not_locked")
assert(menuLabel("mainHall") == "@mustafar/decrepit_droid_factory:decrepit_not_locked")

-- Code fragments: two digits each, 120 s life, a 10 s countdown.
randomValue = 123456
events = {}
use("data1")
local sui = suis[#suis]
assert(sui.title == "@mustafar/decrepit_droid_factory:slave_text_title")
assert(sui.prompt == "This code will automatically reset in 120 seconds.\n\nCode Portion: 12....", sui.prompt)
randomValue = 654321
now = now + 30000
use("data2")
assert(string.find(suis[#suis].prompt, "reset in 90 seconds.\n\nCode Portion: ..34..", 1, true), suis[#suis].prompt)
use("data3")
assert(string.find(suis[#suis].prompt, "....56", 1, true))
local countdowns = 0
for _, event in ipairs(events) do
	if (event.method == "codeCountdown") then
		countdowns = countdowns + 1
		assert(event.delay == (110 + countdowns - 1) * 1000)
	end
end
assert(countdowns == 10)
runEvent("codeCountdown")
assert(terminal("codeMaster").flyText == "one" and terminal("data1").flyText == "one")

-- Code entry.
use("codeMaster")
sui = suis[#suis]
assert(sui.kind == "input" and sui.callback == "codeEntryCallback" and sui.target == terminal("codeMaster").id)
factory:codeEntryCallback(player, nil, 1, "123456")
assert(cells.hall2.deny)
factory:codeEntryCallback(player, nil, 0, "123457")
assert(cells.hall2.deny and lastMessage() == "@mustafar/decrepit_droid_factory:invalid_code")
now = now + 90000
factory:codeEntryCallback(player, nil, 0, "123456")
assert(cells.hall2.deny and lastMessage() == "@mustafar/decrepit_droid_factory:reset_security_code")
use("data1")
assert(string.find(suis[#suis].prompt, "654321", 1, true) == nil and string.find(suis[#suis].prompt, "65....", 1, true))
use("codeMaster")
factory:codeEntryCallback(player, nil, 0, "654321")
assert(not cells.hall2.deny and lastMessage() == "@mustafar/decrepit_droid_factory:access_granted")
events = {}
factory:codeCountdown(building, factory:epoch() .. "|" .. readData(key("codeGeneration")) .. "|1")
terminal("codeMaster").flyText = nil
factory:codeCountdown(building, factory:epoch() .. "|" .. readData(key("codeGeneration")) .. "|2")
assert(terminal("codeMaster").flyText == nil)

-- Trap: an active scanner trips it; the trap holds for 45 s.
randomValue = nil
events = {}
spawned = {}
use("trapMaster")
assert(cells.hall5.deny and lastMessage() == "@mustafar/decrepit_droid_factory:trap_triggered")
local event = runEvent("springTrap")
assert(event.delay == 2000)
assert(player.debuffs.biological_suppression == 1)
assert(#spawned == 3 and spawned[1].name == "decrepit_blastromech" and spawned[3].name == "decrepit_battle_droid")
assert(spawned[1].target == player and spawned[1].parent == cells.smallroom4.id)
use("trapMaster")
assert(lastMessage() == "@mustafar/decrepit_droid_factory:trap_active")
now = now + 45000
use("scanner1")
assert(lastMessage() == "@mustafar/decrepit_droid_factory:sensor_obscured")
assert(menuLabel("scanner1") == "@mustafar/decrepit_droid_factory:sensor_obscured")
assert(menuLabel("scanner2") == "@mustafar/decrepit_droid_factory:sensor_obscure")
now = now + 15000
use("scanner2")
use("trapMaster")
assert(cells.hall5.deny and lastMessage() == "@mustafar/decrepit_droid_factory:trap_triggered", "scanner 1 expired")
runEvent("springTrap")
now = now + 45000
use("scanner1")
now = now + 14000
use("scanner2")
event = runEvent("scannerReset")
assert(event.delay == 15000 and terminal("scanner2").flyText == "sensor_reset")
terminal("scanner1").flyText = nil
factory:scannerReset(building, factory:epoch() .. "|1|1")
assert(terminal("scanner1").flyText == nil, "stale scanner reset")
use("trapMaster")
assert(not cells.hall5.deny and lastMessage() == "@mustafar/decrepit_droid_factory:access_granted")
assert(menuLabel("trapMaster") == "@mustafar/decrepit_droid_factory:decrepit_not_locked")

-- Heat cell: 5% of maximum Health every 5 s while the heat is on and OR-5 lives.
events = {}
moveTo("mediumroom10")
factory:heatTick(building)
assert(player.damage == 110 and player.damagedBy == colonel)
assert(events[#events].method == "heatTick" and events[#events].delay == 5000)
use("fireAccess")
assert(not cells.smallroom12.deny and lastMessage() == "@mustafar/decrepit_droid_factory:environmental_granted")
use("environmental")
assert(lastMessage() == "@mustafar/decrepit_droid_factory:heat_effect_disabled")
moveTo("mediumroom10")
factory:heatTick(building)
assert(player.damage == 110)

-- OR-5's death opens hall13; a kill from before a reset does not.
events = {}
colonel.dead = true
assert(factory:onColonelKilled(colonel) == 1)
runEvent("colonelDefeated")
assert(not cells.hall13.deny)

-- Guardian.
spawned = {}
use("powerCore")
local guardian = assert(objects[readData(key("guardian"))])
assert(guardian.name == "som_decrepit_guardian" and guardian.x == 65.7 and guardian.y == -24 and guardian.z == -1.3
	and guardian.yaw == -90 and guardian.parent == cells.mainroom27.id)
assert(lastMessage() == "@mustafar/decrepit_droid_factory:core_active")
use("powerCore")
assert(#spawned == 1)
use("finalSecurity")
assert(cells.centralroom28.deny and lastMessage() == "@mustafar/decrepit_droid_factory:guardian_lock_on")

events = {}
guardian.combat, guardian.mainDefender = true, player
factory:onGuardianCombat(guardian)
factory:onGuardianCombat(guardian)
assert(#events == 1 and events[1].method == "guardianPulse" and events[1].delay == 4000)
runEvent("guardianPulse")
assert(player.debuffs.hunted == 1 and player.debuffs.guardian_taint == 1)
assert(events[1].method == "guardianPulse" and events[1].delay == 60000)
guardian.combat = false
runEvent("guardianPulse")
assert(#events == 0 and readData(key("guardianPulsing")) == 0)

guardian.dead = true
assert(factory:onGuardianKilled(guardian) == 1)
runEvent("guardianDefeated")
assert(MustafarInstances.awarded == 145 and lastMessage() == "@mustafar/decrepit_droid_factory:factory_active")
assert(menuLabel("finalSecurity") == "@mustafar/decrepit_droid_factory:disable_guardian_lock")
use("finalSecurity")
assert(not cells.centralroom28.deny)
assert(menuLabel("endTerminal") == "@mustafar/decrepit_droid_factory:decrepit_exit")
use("endTerminal")
sui = suis[#suis]
assert(sui.callback == "exitConfirmCallback" and sui.prompt == "@mustafar/decrepit_droid_factory:decrepit_exit_confirm")
factory:exitConfirmCallback(player, nil, 1, "")
assert(MustafarInstances.exited == nil)
factory:exitConfirmCallback(player, nil, 0, "")
assert(MustafarInstances.exited[2] == "decrepit_droid_factory")

-- Reset: rooms relock, trap droids and the guardian go, a new OR-5 spawns and stale kills are ignored.
local trapDroid = objects[tonumber(string.match(readStringData(key("trapMobiles")), "^(%d+),"))]
assert(trapDroid ~= nil)
local oldColonel = colonel
MustafarInstances.resetHandlers.decrepit_droid_factory(MustafarInstances, building)
for _, room in ipairs({ "mainroom27", "hall2", "hall5", "smallroom12", "hall13", "centralroom28" }) do
	assert(cells[room].deny, room)
end
assert(trapDroid.destroyed and guardian.destroyed and readStringData(key("trapMobiles")) == "")
colonel = assert(objects[readData(key("colonel"))])
assert(colonel ~= oldColonel and not colonel.dead)
for _, name in ipairs({ "won", "guardianSpawned", "guardianDefeated", "heatOff", "code", "trapUntil" }) do
	assert(readData(key(name)) == 0, name)
end
assert(menuLabel("endTerminal") == "@mustafar/decrepit_droid_factory:activate_factory")
events = {}
assert(factory:onColonelKilled(oldColonel) == 1 and #events == 0)
factory:colonelDefeated(building, tostring(factory:epoch() - 1))
assert(cells.hall13.deny)

-- The end terminal also wins on its own.
MustafarInstances.awarded = nil
use("endTerminal")
assert(MustafarInstances.awarded == 145 and readData(key("won")) == 1)

-- The heat burns again after a reset.
player.damage = 0
moveTo("mediumroom10")
factory:heatTick(building)
assert(player.damage == 110)

assert(#errors == 0, errors[1])

-- Damage logging: bosses and trap droids are watched once, players by the 1 s tick; hits and the 5 s summary go to the log.
local function damageObservers(object)
	local count = 0
	for _, observer in ipairs(observers) do
		if (observer.event == DAMAGERECEIVED and observer.object == object) then count = count + 1 end
	end
	return count
end
events = {}
factory:start()
local logEvent = popEvent("logTick")
assert(logEvent.delay == 1000)
colonel = objects[readData(key("colonel"))]
assert(damageObservers(colonel) == 1 and readStringData(colonel.id .. ":decrepitLogRole") == "som_decrepit_colonel_or5")
assert(damageObservers(trapDroid) == 1 and readStringData(trapDroid.id .. ":decrepitLogRole") == "trap_decrepit_blastromech")
factory:watch(colonel, "som_decrepit_colonel_or5")
assert(damageObservers(colonel) == 1)
moveTo("mediumroom10")
table.insert(cells.mediumroom10.contents, colonel)
player.ham = 1800
data[key("logAt")] = nil
factory:logTick(building)
assert(damageObservers(player) == 1 and readStringData(player.id .. ":decrepitLogRole") == "player")
assert(events[#events].method == "logTick")
assert(factory:onDamageLogged(colonel, player, 300) == 0)
assert(factory:onDamageLogged(player, colonel, 120.6) == 0)
factory:onDamageLogged(player, colonel, 0)
assert(errors[#errors] == "MustafarDecrepitDroidFactory: hit som_decrepit_colonel_or5 -> player 120", errors[#errors])
assert(errors[#errors - 1] == "MustafarDecrepitDroidFactory: hit player -> som_decrepit_colonel_or5 300")
local logged = #errors
factory:logTick(building)
assert(#errors == logged)
now = now + 5000
factory:logTick(building)
assert(errors[#errors] == "MustafarDecrepitDroidFactory fight: out 300 (1 hits, 60/s) in 120 (1 hits, 24/s) player Health 1800/2200 alive: mobiles 1",
	errors[#errors])
factory.damageLog = false
assert(factory:onDamageLogged(colonel, player, 300) == 0 and #errors == logged + 1)
factory.damageLog = true

print("MustafarDecrepitDroidFactoryTest passed")
