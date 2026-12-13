-- Run from MMOCoreORB/bin with: lua ../src/tests/ArmorColorKitTest.lua
-- The Crafted Armor Color Kit: who can use it, which armor it lists, what it asks the client's color window to show,
-- and that only a proper answer to that window changes a piece and takes a use.

local ARMOR = "object/tangible/wearables/armor/"
local KIT = "object/tangible/item/crafted_armor_recolor_kit.iff"
local SCHEMATIC = "object/draft_schematic/armor/crafted_armor_recolor_kit.iff"

local objects, shared, nextId, lastSui = {}, {}, 0x1000000000, nil

-- Palette sizes per template; the number is the N of /private/index_color_N
local PALETTES = {
	[ARMOR .. "composite/armor_composite_chest_plate.iff"] = { [1] = 224, [2] = 256 },
	[ARMOR .. "composite/armor_composite_helmet.iff"] = { [1] = 224 },
	[ARMOR .. "scout_trooper/armor_scout_trooper_helmet.iff"] = { [2] = 3 },
	[ARMOR .. "marauder/armor_marauder_s01_chest_plate.iff"] = { [1] = 224, [2] = 224, [3] = 208, [5] = 208 },
	[ARMOR .. "clone_trooper/neutral/armor_clone_trooper_neutral_s01_boots.iff"] = { [1] = 16 },
	[ARMOR .. "stormtrooper/armor_stormtrooper_helmet.iff"] = { [2] = 16, [3] = 31 },
	["object/tangible/wearables/shirt/shirt_s03.iff"] = { [1] = 256 },
	["many.iff"] = { [0] = 5, [1] = 5, [2] = 5, [3] = 5, [4] = 5, [5] = 5 },
}
PALETTES[ARMOR .. "bone/armor_bone_s01_helmet.iff"] = PALETTES["many.iff"]
local CHEST = ARMOR .. "composite/armor_composite_chest_plate.iff"

local Entity = {}
Entity.__index = Entity
local function alive(self) assert(not self.destroyed, "a destroyed object was used"); return self end
function Entity:getObjectID() return alive(self).id end
function Entity:getParent() return alive(self).parent end
function Entity:getParentID() return alive(self).parent and self.parent.id or 0 end
function Entity:getDisplayedName() return alive(self).name end
function Entity:getTemplateObjectPath() return alive(self).template end
function Entity:getContainerObjectsSize() return #alive(self).items end
function Entity:getContainerObject(index) return alive(self).items[index + 1] end
function Entity:getSlottedObject(slot) return alive(self).slots[slot] end
function Entity:getCraftersName() return alive(self).crafter end
function Entity:isASubChildOf(other)
	local parent = self.parent
	while (parent ~= nil) do
		if (parent == other) then return true end
		parent = parent.parent
	end
	return false
end
function Entity:getPaletteColorCount(name)
	local palettes = PALETTES[alive(self).template] or {}
	return palettes[tonumber(name:match("^/private/index_color_(%d)$") or error("odd name " .. name))] or 0
end
function Entity:getCustomizationVariable(name)
	if (self:getPaletteColorCount(name) == 0) then return nil end
	return self.colors[name] or 7
end
function Entity:setCustomizationVariable(name, value)
	assert(math.type(value) == "integer", "not a whole number")
	alive(self).colors[name] = value
	self.writes = self.writes + 1
end
function Entity:getUseCount() return alive(self).uses end
function Entity:decreaseUseCount()
	alive(self).uses = self.uses - 1
	if (self.uses < 1) then self:destroy() end
end
function Entity:sendSystemMessage(message) table.insert(self.messages, message) end
function Entity:sendCustomizationWindow(id, text)
	assert(math.type(id) == "integer" and type(text) == "string")
	table.insert(self.windows, { id = id, text = text })
end
function Entity:getPlayerObject() return self end
function Entity:isPrivileged() return self.staff end
function Entity:remove()
	if (self.parent ~= nil) then
		for i, item in ipairs(self.parent.items) do
			if (item == self) then table.remove(self.parent.items, i) end
		end
		for slot, item in pairs(self.parent.slots) do
			if (item == self) then self.parent.slots[slot] = nil end
		end
	end
	self.parent = nil
end
function Entity:destroy() self:remove(); self.destroyed = true; objects[self.id] = nil end
function Entity:putIn(container) self:remove(); self.parent = container; table.insert(container.items, self); return self end
function Entity:wear(player, slot) self:remove(); self.parent = player; player.slots[slot] = self; return self end

local function new(template, crafter)
	nextId = nextId + 1
	local entity = setmetatable({ id = nextId, template = template or "", name = "Item " .. nextId, crafter = crafter or "", items = {}, slots = {}, colors = {}, writes = 0, messages = {}, windows = {}, uses = 0 }, Entity)
	objects[nextId] = entity
	return entity
end

local function newPlayer(staff)
	local player = new("player")
	player.staff = staff ~= false
	player.slots.inventory = new("inventory")
	player.inventory = player.slots.inventory
	player.inventory.parent = player
	return player
end

function SceneObject(value) return value end
CreatureObject, TangibleObject, PlayerObject = SceneObject, SceneObject, SceneObject
function LuaObjectMenuResponse(value) return value end
function getSceneObject(id) assert(math.type(id) == "integer", "getSceneObject needs a whole number"); return objects[id] end
function writeData(key, value) assert(type(key) == "string" and math.type(value) == "integer"); shared[key] = value end
function readData(key) return shared[key] or 0 end
function deleteData(key) shared[key] = nil end
function LuaStringIdChatParameter(id)
	return { id = id, setTT = function(self, value) self.tt = value end, _getObject = function(self) return self end }
end
function LuaSuiBoxPage(sui) return { getSuiPageData = function() return sui end } end
function LuaSuiPageData(sui) return { getStoredData = function(_, key) return sui.stored[key] or "" end } end
SuiListBox = {}
function SuiListBox.new(play, callback)
	local sui = { play = play, callback = callback, rows = {}, stored = {} }
	sui.setTitle = function(value) sui.title = value end
	sui.setPrompt = function(value) sui.prompt = value end
	sui.setStoredData = function(key, value) assert(type(value) == "string"); sui.stored[key] = value end
	sui.add = function(text, value) sui.stored[tostring(#sui.rows)] = value; table.insert(sui.rows, text) end
	sui.sendTo = function() lastSui = sui end
	return sui
end

function includeFile() end
local FOLDER = "scripts/screenplays/custom_screenplays/armor_dye_kits/"
dofile(FOLDER .. "armorDyeKitData.lua")
dofile(FOLDER .. "ArmorDyeKitMenuComponent.lua")
dofile(FOLDER .. "ArmorColorKitMenuComponent.lua")

local passed, failed = 0, 0
local function test(name, run)
	lastSui, shared = nil, {}
	local released = ArmorColorKitMenuComponent.released
	local ok, message = pcall(run)
	ArmorColorKitMenuComponent.released = released
	if (ok) then passed = passed + 1 else failed = failed + 1 end
	print((ok and "ok    " or "FAIL  ") .. name .. (ok and "" or "\n      " .. tostring(message)))
end

local function equal(actual, expected, what)
	if (actual ~= expected) then error((what or "value") .. ": expected " .. tostring(expected) .. ", got " .. tostring(actual), 2) end
end

local function use(kit, player)
	lastSui = nil
	ArmorColorKitMenuComponent:handleObjectMenuSelect(kit, player, 20)
	return lastSui
end

local function choose(player, sui, piece, cancel)
	for row = 0, #sui.rows - 1 do
		if (sui.stored[tostring(row)] == tostring(piece.id)) then
			_G[sui.play][sui.callback](_G[sui.play], player, sui, cancel and 1 or 0, tostring(row))
			return player.windows[#player.windows]
		end
	end
	error("the piece is not in the list")
end

local function answer(player, piece, text) ArmorColorKitMenuComponent:windowAnswered(player, type(piece) == "table" and piece.id or piece, text) end

local function setup(template, uses)
	local player = newPlayer()
	local kit = new(KIT):putIn(player.inventory)
	kit.uses = uses or 5
	return player, kit, new(template or CHEST, "Maker"):putIn(player.inventory)
end

local function open(template, uses)
	local player, kit, piece = setup(template, uses)
	choose(player, use(kit, player), piece)
	return player, kit, piece
end

local function menuRows(kit, player)
	local rows = {}
	ArmorColorKitMenuComponent:fillObjectMenuResponse(kit, { addRadialMenuItem = function(_, id, _, text) table.insert(rows, text) end }, player)
	return rows
end

local GOOD = "private/index_color_1 70 private/index_color_2 255 "

test("until the kit is released only staff can use it", function()
	ArmorColorKitMenuComponent.released = false
	local player, kit, piece = setup()
	equal(#menuRows(kit, player), 1, "staff menu")
	player.staff = false
	equal(#menuRows(kit, player), 0, "player menu")
	equal(use(kit, player), nil, "list")
	writeData(player.id .. ":ArmorColorKit:kit", kit.id)
	writeData(player.id .. ":ArmorColorKit:piece", piece.id)
	answer(player, piece, GOOD)
	equal(piece.writes, 0, "writes")
end)

test("a released kit is for everyone", function()
	ArmorColorKitMenuComponent.released = true
	local player, kit, piece = setup()
	player.staff = false
	equal(menuRows(kit, player)[1], "@ui_radial:item_use")
	assert(choose(player, use(kit, player), piece), "no window")
end)

test("no menu without a use left or when someone else carries the kit", function()
	local player, kit = setup(nil, 0)
	equal(#menuRows(kit, player), 0, "empty kit")
	equal(use(kit, player), nil, "list")
	kit.uses = 5
	equal(#menuRows(kit, newPlayer()), 0, "other player")
end)

test("the list: crafted armor with a color, carried or worn", function()
	local player, kit, chest = setup()
	local helmet = new(ARMOR .. "composite/armor_composite_helmet.iff", "Maker"):wear(player, "hat")
	local bag = new("object/tangible/container/bag.iff"):putIn(player.inventory)
	local scout = new(ARMOR .. "scout_trooper/armor_scout_trooper_helmet.iff", "Maker"):putIn(bag)
	local left = {
		looted = new(CHEST),
		clone = new(ARMOR .. "clone_trooper/neutral/armor_clone_trooper_neutral_s01_boots.iff", "Maker"),
		dyeKit = new(ARMOR .. "stormtrooper/armor_stormtrooper_helmet.iff", "Maker"),
		colorless = new(ARMOR .. "deathtrooper/armor_deathtrooper_helmet.iff", "Maker"),
		clothing = new("object/tangible/wearables/shirt/shirt_s03.iff", "Maker"),
	}
	for _, item in pairs(left) do item:putIn(player.inventory) end
	new(CHEST, "Maker"):putIn(new("object/factory/factory_crate_armor.iff"):putIn(player.inventory))
	local sui = use(kit, player)
	equal(sui.title, "@tool/customizer:armor_customize_title")
	equal(sui.prompt, "@tool/customizer:armor_customize_prompt")
	equal(#sui.rows, 3, "rows")
	equal(sui.stored["0"], tostring(chest.id))
	equal(sui.stored["1"], tostring(scout.id))
	equal(sui.stored["2"], tostring(helmet.id))
	equal(sui.rows[3], helmet.name .. " (Worn)")
end)

test("no armor: a message and no list", function()
	local player, kit, piece = setup()
	piece:destroy()
	equal(use(kit, player), nil, "list")
	equal(player.messages[1], "@tool/customizer:no_armor")
end)

test("a worn piece has to come off first", function()
	local player, kit, piece = setup()
	piece:wear(player, "chest2")
	equal(choose(player, use(kit, player), piece), nil, "window")
	equal(player.messages[1].id, "@tool/customizer:unequip_first")
	equal(player.messages[1].tt, piece.name)
	equal(next(shared), nil, "stored data")
end)

test("a cancelled list opens nothing", function()
	local player, kit, piece = setup()
	equal(choose(player, use(kit, player), piece, true), nil, "window")
end)

test("a piece traded while the list was open opens nothing", function()
	local player, kit, piece = setup()
	local sui = use(kit, player)
	local id = piece.id
	piece:putIn(newPlayer().inventory)
	ArmorColorKitMenuComponent:pieceChosen(player, sui, 0, "0")
	equal(#player.windows, 0, "windows")
end)

test("the window gets the piece and each of its colors, at most four", function()
	for template, text in pairs({
		[CHEST] = "private/index_color_1 -1 -1 private/index_color_2 -1 -1",
		[ARMOR .. "scout_trooper/armor_scout_trooper_helmet.iff"] = "private/index_color_2 -1 -1",
		[ARMOR .. "marauder/armor_marauder_s01_chest_plate.iff"] = "private/index_color_1 -1 -1 private/index_color_2 -1 -1 private/index_color_3 -1 -1 private/index_color_5 -1 -1",
		[ARMOR .. "bone/armor_bone_s01_helmet.iff"] = "private/index_color_0 -1 -1 private/index_color_1 -1 -1 private/index_color_2 -1 -1 private/index_color_3 -1 -1",
	}) do
		local player, _, piece = open(template)
		equal(#player.windows, 1, "windows")
		equal(player.windows[1].id, piece.id, "item")
		equal(player.windows[1].text, text, template)
	end
end)

test("an answer sets the colors and takes one use", function()
	local player, kit, piece = open()
	answer(player, piece, GOOD)
	equal(piece.colors["/private/index_color_1"], 70)
	equal(piece.colors["/private/index_color_2"], 255)
	equal(piece.writes, 2, "writes")
	equal(kit.uses, 4, "uses")
	equal(#player.messages, 1, "messages")
	equal(player.messages[1].id, "@tool/customizer:prose_complete")
	equal(player.messages[1].tt, piece.name)
end)

test("only changed colors are written; a color the client left out stays", function()
	local player, kit, piece = open()
	answer(player, piece, "private/index_color_1 7 private/index_color_2 0 ")
	equal(piece.colors["/private/index_color_1"], nil)
	equal(piece.colors["/private/index_color_2"], 0)
	equal(kit.uses, 4, "uses")
	player, kit, piece = open()
	answer(player, piece, "private/index_color_2 3 ")
	equal(piece.writes, 1, "writes")
	equal(kit.uses, 4, "uses")
end)

test("the last use: colors first, then the kit is gone", function()
	local player, kit, piece = open(nil, 1)
	answer(player, piece, GOOD)
	equal(piece.writes, 2, "writes")
	equal(kit.destroyed, true, "kit")
end)

local function nothing(name, text)
	test("nothing happens: " .. name, function()
		local player, kit, piece = open()
		answer(player, piece, text)
		equal(piece.writes, 0, "writes")
		equal(kit.uses, 5, "uses")
		equal(#player.messages, 0, "messages")
		if (text ~= "") then equal(next(shared), nil, "stored data") end
	end)
end

nothing("cancelled", "")
nothing("every color as before", "private/index_color_1 7 private/index_color_2 7 ")
nothing("a value is missing", "private/index_color_1 70 private/index_color_2 ")
nothing("a color the piece does not have", "private/index_color_1 70 private/index_color_3 5 ")
nothing("the body shape", "private/index_color_1 70 shared_owner/blend_fat 5 ")
nothing("another way to write the name", "/private/index_color_1 70 ")
nothing("the same color twice", "private/index_color_1 70 private/index_color_1 71 ")
nothing("a value that is no number", "private/index_color_1 70 private/index_color_2 red ")
nothing("a fraction", "private/index_color_1 1.5 ")
nothing("an exponent", "private/index_color_1 1e1 ")
nothing("hexadecimal", "private/index_color_1 0x10 ")
nothing("nothing but spaces", "   ")

test("a value outside the palette leaves that color alone", function()
	for _, value in ipairs({ "-1", "224", "99999999999", "99999999999999999999999999" }) do
		local player, kit, piece = open()
		answer(player, piece, "private/index_color_1 " .. value .. " private/index_color_2 9 ")
		equal(piece.colors["/private/index_color_1"], nil, value)
		equal(piece.colors["/private/index_color_2"], 9, value)
		equal(kit.uses, 4, "uses")
		player, kit, piece = open()
		answer(player, piece, "private/index_color_1 " .. value .. " ")
		equal(kit.uses, 5, "uses when nothing else changes")
	end
end)

test("an answer nobody asked for, for another item, or a second one does nothing", function()
	local player, kit, piece = setup()
	answer(player, piece, GOOD)
	equal(piece.writes, 0, "no window")
	choose(player, use(kit, player), piece)
	local other = new(CHEST, "Maker"):putIn(player.inventory)
	answer(player, other, GOOD)
	equal(other.writes + piece.writes, 0, "other item")
	answer(player, piece, GOOD)
	answer(player, piece, "private/index_color_1 80 ")
	equal(piece.writes, 2, "second answer")
	equal(kit.uses, 4, "uses")
end)

test("another player's answer does nothing", function()
	local _, kit, piece = open()
	answer(newPlayer(), piece, GOOD)
	equal(piece.writes, 0, "writes")
	equal(kit.uses, 5, "uses")
end)

test("a second window replaces the first", function()
	local player, kit, first = open()
	local second = new(CHEST, "Maker"):putIn(player.inventory)
	local kit2 = new(KIT):putIn(player.inventory)
	kit2.uses = 3
	choose(player, use(kit2, player), second)
	answer(player, second, GOOD)
	equal(second.writes, 2, "second")
	equal(kit.uses, 5, "first kit")
	equal(kit2.uses, 2, "second kit")
	answer(player, first, GOOD)
	equal(first.writes, 0, "first")
end)

-- The client cancels the window that is open before it opens another, and only then shows the new one
test("the cancel of the first window does not touch the second, for another piece or the same one", function()
	for _, same in ipairs({ false, true }) do
		local player, kit, first = open()
		local second = same and first or new(CHEST, "Maker"):putIn(player.inventory)
		choose(player, use(kit, player), second)
		answer(player, first, "")
		equal(kit.uses, 5, "uses after the cancel")
		answer(player, second, GOOD)
		equal(second.writes, 2, same and "same piece" or "other piece")
		equal(kit.uses, 4, "uses")
	end
end)

test("a piece put on while the window was open: told to take it off", function()
	local player, kit, piece = open()
	piece:wear(player, "chest2")
	answer(player, piece, GOOD)
	equal(player.messages[1].id, "@tool/customizer:unequip_first")
	equal(piece.writes, 0, "writes")
	equal(kit.uses, 5, "uses")
end)

test("kit or piece gone, traded, worn or crated while the window was open", function()
	for name, change in pairs({
		kitDestroyed = function(_, kit) kit:destroy() end,
		kitTraded = function(_, kit) kit:putIn(newPlayer().inventory) end,
		kitEmpty = function(_, kit) kit.uses = 0 end,
		pieceDestroyed = function(_, _, piece) piece:destroy() end,
		pieceTraded = function(_, _, piece) piece:putIn(newPlayer().inventory) end,
		pieceWorn = function(player, _, piece) piece:wear(player, "chest2") end,
		pieceCrated = function(player, _, piece) piece:putIn(new("object/factory/factory_crate_armor.iff"):putIn(player.inventory)) end,
	}) do
		local player, kit, piece = open()
		local id, uses = piece.id, kit.uses
		change(player, kit, piece)
		if (name == "kitEmpty") then uses = 0 end
		answer(player, id, GOOD)
		equal(piece.writes, 0, name)
		equal(kit.uses, uses, name .. " uses")
	end
end)

-- The item, its schematic and the armor, read from their template files
local function load(path, name)
	local body
	setmetatable(_G, { __index = function(_, key) return key:match("^object_") and { new = function(_, object) body = object; return object end } or nil end })
	ObjectTemplates = { addTemplate = function(_, _, template) equal(template, name) end }
	DRAFTSCHEMATIC = "DRAFTSCHEMATIC"
	dofile(path)
	setmetatable(_G, nil)
	return body
end

test("the kit item: its menu, and 1 to 10 uses by experimentation", function()
	local kit = load("scripts/object/custom_content/tangible/item/crafted_armor_recolor_kit.lua", KIT)
	equal(kit.objectMenuComponent, "ArmorColorKitMenuComponent")
	equal(kit.useCount, 10, "a kit made by staff")
	equal(table.concat(kit.numberExperimentalProperties, " "), "1 1 1 2")
	equal(table.concat(kit.experimentalProperties, " "), "XX XX XX CD OQ")
	equal(table.concat(kit.experimentalWeights, " "), "1 1 1 1 1")
	equal(table.concat(kit.experimentalGroupTitles, " "), "null null null exp_quality")
	equal(table.concat(kit.experimentalSubGroupTitles, " "), "null null hit_points charges")
	equal(table.concat(kit.experimentalMin, " "), "0 0 1000 1")
	equal(table.concat(kit.experimentalMax, " "), "0 0 1000 10")
	equal(table.concat(kit.experimentalPrecision, " "), "0 0 0 0")
	equal(table.concat(kit.experimentalCombineType, " "), "0 0 1 1")
end)

test("the schematic: its ingredients, and it makes the kit", function()
	local schematic = load("scripts/object/custom_content/draft_schematic/armor/crafted_armor_recolor_kit.lua", SCHEMATIC)
	equal(schematic.templateType, "DRAFTSCHEMATIC")
	equal(schematic.targetTemplate, KIT)
	equal(schematic.complexity, 30)
	equal(schematic.craftingToolTab, 524288)
	equal(table.concat(schematic.ingredientTitleNames, " "), "kit_structure dye_base dye_pigment kit_circuit electronic_control_unit")
	equal(table.concat(schematic.ingredientSlotType, " "), "0 0 0 1 1")
	equal(table.concat(schematic.resourceTypes, " "), "metal gemstone vegetable_fungi object/tangible/component/item/shared_electronics_memory_module.iff object/tangible/component/item/shared_electronic_control_unit.iff")
	equal(table.concat(schematic.resourceQuantities, " "), "50 20 100 2 2")
	equal(table.concat(schematic.contribution, " "), "100 100 100 100 100")
	equal(#schematic.ingredientTemplateNames, 5)
end)

test("the schematic and those of its two components are loaded once", function()
	local file = assert(io.open("scripts/managers/crafting/schematics.lua"))
	local list = file:read("a")
	file:close()
	for _, path in ipairs({ SCHEMATIC, "object/draft_schematic/item/component/item_electronics_memory_module.iff", "object/draft_schematic/item/component/item_electronic_control_unit.iff" }) do
		local _, found = list:gsub('\n%s*{path="' .. path:gsub("%.", "%%."):gsub("%-", "%%-") .. '"}', "")
		equal(found, 1, path)
	end
end)

-- The free "Color Change" menu leaves the armor the kit works on when, and only when, players can have the kit
test("the free menu on armor goes with the kit's release", function()
	local free = {}
	for _, folder in ipairs({ "scripts/object/tangible/wearables", "scripts/object/custom_content/tangible/wearables" }) do
		for path in io.popen("grep -rlE '^[[:space:]]*objectMenuComponent.*ArmorObjectMenuComponent' " .. folder):lines() do
			local set = path:match("/wearables/armor/([^/]+)/") or "clothing"
			free[set] = (free[set] or 0) + 1
		end
	end
	equal(free.infiltrator, 20, "infiltrator, which has no colors at all")
	assert(free.clothing > 300, "clothing keeps the menu")
	for set, pieces in pairs({ composite = 9, rebel_battle = 10, rebel_assault = 10, marauder = 3, tantel = 6 }) do
		equal(free[set] or 0, ArmorColorKitMenuComponent.released and 0 or pieces, set)
		free[set] = nil
	end
	free.infiltrator, free.clothing = nil, nil
	equal(next(free), nil, "another set with the free menu")
end)

print(passed .. " passed, " .. failed .. " failed")
os.exit(failed == 0)
