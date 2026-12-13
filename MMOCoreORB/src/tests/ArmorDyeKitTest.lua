-- Run from MMOCoreORB/bin with: lua ../src/tests/ArmorDyeKitTest.lua
-- The Crusader and Spec Ops armor dye kits: pieces and colors, the two lists, the checks before a color is applied,
-- the kit items and schematics, the recruiters, and which armor keeps the free color menu.

local ARMOR = "object/tangible/wearables/armor/"
local CRUSADER = "object/tangible/item/crusader_armor_dye_kit.iff"
local IMPERIAL = "object/tangible/item/pvp_spec_ops_imperial_dye_kit.iff"
local REBEL = "object/tangible/item/pvp_spec_ops_rebel_dye_kit.iff"

local objects, nextId, lastSui = {}, 1000, nil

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
function Entity:isASubChildOf(other)
	local parent = self.parent
	while (parent ~= nil) do
		if (parent == other) then return true end
		parent = parent.parent
	end
	return false
end
function Entity:setCustomizationVariable(name, value) alive(self).colors[name] = value end
function Entity:getUseCount() return alive(self).uses end
function Entity:decreaseUseCount()
	alive(self).uses = self.uses - 1
	if (self.uses < 1) then self:destroy() end
end
function Entity:sendSystemMessage(message) table.insert(self.messages, message) end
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
function Entity:putIn(container) self:remove(); self.parent = container; table.insert(container.items, self) end
function Entity:wear(player, slot) self:remove(); self.parent = player; player.slots[slot] = self end

local function new(template, name)
	nextId = nextId + 1
	local entity = setmetatable({ id = nextId, template = template or "", name = name or template or "", items = {}, slots = {}, colors = {}, messages = {}, uses = 0 }, Entity)
	objects[nextId] = entity
	return entity
end

local function newPlayer()
	local player = new("player")
	player.inventory = new("inventory")
	player.inventory.parent = player
	player.slots.inventory = player.inventory
	return player
end

function SceneObject(value) return value end
function CreatureObject(value) return value end
function TangibleObject(value) return value end
function LuaObjectMenuResponse(value) return value end
function getSceneObject(id) assert(type(id) == "number", "getSceneObject needs a number"); return objects[id] end
-- The server reads its own saved copy of the texts, which does not know lines added later
local savedTexts = {}
function getStringId(id) return savedTexts[id] or "" end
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
	sui.add = function(text, value)
		sui.stored[tostring(#sui.rows)] = value
		table.insert(sui.rows, text)
	end
	sui.sendTo = function() lastSui = sui end
	return sui
end

function includeFile() end
dofile("scripts/screenplays/custom_screenplays/armor_dye_kits/armorDyeKitData.lua")
dofile("scripts/screenplays/custom_screenplays/armor_dye_kits/ArmorDyeKitMenuComponent.lua")

-- The object templates, read as text: client name -> { path, body }
local templates = {}
for _, folder in ipairs({ "scripts/object/tangible/wearables/armor", "scripts/object/custom_content/tangible/wearables/armor", "scripts/object/custom_content/tangible/item", "scripts/object/custom_content/draft_schematic/armor" }) do
	for path in io.popen("find " .. folder .. " -name '*.lua'"):lines() do
		local file = assert(io.open(path))
		local body = file:read("a")
		file:close()
		local template = body:match('ObjectTemplates:addTemplate%([^,]+,%s*"([^"]+)"%)')
		if (template ~= nil) then templates[template] = { path = path, body = body } end
	end
end

local passed, failed = 0, 0
local function test(name, run)
	lastSui = nil
	local ok, message = pcall(run)
	if (ok) then passed = passed + 1 else failed = failed + 1 end
	print((ok and "ok    " or "FAIL  ") .. name .. (ok and "" or "\n      " .. tostring(message)))
end

local function equal(actual, expected, what)
	if (actual ~= expected) then error((what or "value") .. ": expected " .. tostring(expected) .. ", got " .. tostring(actual), 2) end
end

local function count(list)
	local total = 0
	for _ in pairs(list) do total = total + 1 end
	return total
end

local function newKit(player, template, uses)
	local kit = new(template, "kit")
	kit.uses = uses or 10
	kit:putIn(player.inventory)
	return kit
end

local function use(kit, player)
	lastSui = nil
	ArmorDyeKitMenuComponent:handleObjectMenuSelect(kit, player, 20)
	return lastSui
end

-- A player's click: the window closes, then its callback runs with the row as text
local function click(player, sui, row, cancel)
	lastSui = nil
	_G[sui.play][sui.callback](_G[sui.play], player, sui, cancel and 1 or 0, tostring(row))
	return lastSui
end

local function rowOf(sui, item)
	for row = 0, #sui.rows - 1 do
		if (sui.stored[tostring(row)] == tostring(item.id)) then return row end
	end
end

local function messageId(message) return type(message) == "table" and message.id or message end
local function lastMessage(player) return messageId(player.messages[#player.messages]) end

local function setup(kitTemplate, pieceTemplate, uses)
	local player = newPlayer()
	local kit = newKit(player, kitTemplate or CRUSADER, uses)
	local piece = new(pieceTemplate or ARMOR .. "mandalorian_rebel/armor_mandalorian_rebel_helmet.iff", "Helmet")
	piece:putIn(player.inventory)
	return player, kit, piece
end

local function untouched(kit, piece, uses)
	equal(count(piece.colors), 0, "colors set")
	equal(kit.uses, uses or 10, "uses")
end

test("65 pieces: 20 Crusader, 35 Imperial, 10 Rebel", function()
	equal(count(ArmorDyeKitData.kits), 3, "kits")
	equal(count(ArmorDyeKitData.kits[CRUSADER].pieces), 20, "Crusader")
	equal(count(ArmorDyeKitData.kits[IMPERIAL].pieces), 35, "Imperial")
	equal(count(ArmorDyeKitData.kits[REBEL].pieces), 10, "Rebel")
end)

test("the kits cover every template of their sets", function()
	local sets = { [CRUSADER] = { "^mandalorian_imperial/", "^mandalorian_rebel/" }, [IMPERIAL] = { "^stormtrooper/" }, [REBEL] = { "^rebel_assault/armor_rebel_spec_ops_" } }
	for kit, patterns in pairs(sets) do
		for template in pairs(templates) do
			local name = template:sub(1, #ARMOR) == ARMOR and template:sub(#ARMOR + 1)
			for _, pattern in ipairs(patterns) do
				if (name and name:match(pattern)) then
					assert(ArmorDyeKitData.kits[kit].pieces[template], template .. " is missing")
				end
			end
		end
		for piece in pairs(ArmorDyeKitData.kits[kit].pieces) do
			assert(templates[piece], piece .. " has no template")
		end
	end
end)

-- Expected numbers, written out here apart from the data file
local function crusader(one, two) return { [1] = one, [2] = two } end
local expected = {
	["mandalorian_imperial/armor_mandalorian_imperial_boots"] = { cadk_color_original = crusader(86, 3), cadk_color_white = crusader(31, 0), cadk_color_black = crusader(31, 2), cadk_color_red = crusader(31, 6), cadk_color_blue = crusader(31, 4), cadk_color_green = crusader(31, 5) },
	["mandalorian_rebel/armor_mandalorian_rebel_belt"] = { cadk_color_original = crusader(34, 79), cadk_color_white = crusader(0, 31), cadk_color_black = crusader(55, 31), cadk_color_red = crusader(119, 31), cadk_color_blue = crusader(127, 31), cadk_color_green = crusader(143, 31) },
	["stormtrooper/armor_stormtrooper_chest_plate"] = { cadk_color_original = { [2] = 0 }, imppvp_color_white = { [2] = 0 }, imppvp_color_black = { [2] = 1 } },
	["stormtrooper/armor_stormtrooper_leggings_quest"] = { cadk_color_original = { [2] = 0 }, imppvp_color_white = { [2] = 0 }, imppvp_color_black = { [2] = 1 } },
	["stormtrooper/armor_stormtrooper_utility_belt_gcw"] = { cadk_color_original = { [2] = 0 }, imppvp_color_white = { [2] = 0 }, imppvp_color_black = { [2] = 1 } },
	["stormtrooper/armor_stormtrooper_gloves_camo"] = { cadk_color_original = { [2] = 0, [3] = 0 }, imppvp_color_white = { [2] = 0, [3] = 0 }, imppvp_color_black = { [2] = 1, [3] = 2 } },
	["stormtrooper/armor_stormtrooper_helmet"] = { cadk_color_original = { [2] = 0, [3] = 0 }, imppvp_color_white = { [2] = 0, [3] = 2 }, imppvp_color_black = { [2] = 1, [3] = 2 } },
	["stormtrooper/armor_stormtrooper_bicep_camo_l"] = { cadk_color_original = { [2] = 0, [3] = 0 }, imppvp_color_white = { [2] = 0, [3] = 2 }, imppvp_color_black = { [2] = 1, [3] = 2 } },
	["rebel_assault/armor_rebel_spec_ops_bicep_l"] = { cadk_color_original = { [1] = 3, [2] = 4 }, rebpvp_color_grey = { [1] = 5, [2] = 0 }, rebpvp_color_green = { [1] = 5, [2] = 4 } },
	["rebel_assault/armor_rebel_spec_ops_bicep_r"] = { cadk_color_original = { [1] = 3, [2] = 4 }, rebpvp_color_grey = { [1] = 5, [2] = 0 }, rebpvp_color_green = { [1] = 5, [2] = 4 } },
	["rebel_assault/armor_rebel_spec_ops_helmet"] = { cadk_color_original = { [1] = 3, [2] = 4 }, rebpvp_color_grey = { [1] = 5, [2] = 0 }, rebpvp_color_green = { [1] = 5, [2] = 4 } },
	["rebel_assault/armor_rebel_spec_ops_boots"] = { cadk_color_original = { [1] = 3, [2] = 4 }, rebpvp_color_grey = { [1] = 0, [2] = 5 }, rebpvp_color_green = { [1] = 5, [2] = 4 } },
	["rebel_assault/armor_rebel_spec_ops_leggings"] = { cadk_color_original = { [1] = 3, [2] = 4 }, rebpvp_color_grey = { [1] = 0, [2] = 5 }, rebpvp_color_green = { [1] = 5, [2] = 4 } },
	["rebel_assault/armor_rebel_spec_ops_bracer_l"] = { cadk_color_original = { [1] = 3, [2] = 4 }, rebpvp_color_grey = { [1] = 0, [2] = 5 }, rebpvp_color_green = { [1] = 4, [2] = 5 } },
	["rebel_assault/armor_rebel_spec_ops_bracer_r"] = { cadk_color_original = { [1] = 3, [2] = 4 }, rebpvp_color_grey = { [1] = 5, [2] = 0 }, rebpvp_color_green = { [1] = 5, [2] = 4 } },
	["rebel_assault/armor_rebel_spec_ops_belt"] = { cadk_color_original = { [1] = 3, [2] = 4 }, rebpvp_color_grey = { [1] = 5, [2] = 0 }, rebpvp_color_green = { [1] = 4, [2] = 5 } },
	["rebel_assault/armor_rebel_spec_ops_gloves"] = { cadk_color_original = { [1] = 3 }, rebpvp_color_grey = { [1] = 5 }, rebpvp_color_green = { [1] = 4 } },
	["rebel_assault/armor_rebel_spec_ops_chest_plate"] = { cadk_color_original = { [1] = 3, [2] = 4 }, rebpvp_color_black_grey = { [1] = 0, [2] = 5 }, rebpvp_color_black_green = { [1] = 4, [2] = 5 }, rebpvp_color_black_black = { [1] = 5, [2] = 5 } },
}
for _, chest in ipairs({ "armor_stormtrooper_pvp_officer_chest_plate", "armor_stormtrooper_chest_plate_groupleader_gcw" }) do
	local colors = { cadk_color_original = { [2] = 0, [1] = 0 } }
	for pad, value in pairs({ orange = 0, white = 6, black = 8, red = 1, blue = 4, yellow = 2 }) do
		colors["imppvp_color_white_" .. pad] = { [2] = 0, [1] = value }
		colors["imppvp_color_black_" .. pad] = { [2] = 1, [1] = value }
	end
	expected["stormtrooper/" .. chest] = colors
end

test("the colors are the numbers of the design", function()
	for name, colors in pairs(expected) do
		local template, choices = ARMOR .. name .. ".iff", nil
		for _, kit in pairs(ArmorDyeKitData.kits) do choices = choices or kit.pieces[template] end
		assert(choices, name)
		equal(#choices, count(colors), name .. " choices")
		for _, choice in ipairs(choices) do
			local want = colors[choice.name:match("^@tool/customizer:(.+)$")]
			assert(want, name .. " " .. choice.name)
			equal(count(choice.colors), count(want), name .. " " .. choice.name .. " channels")
			for channel, value in pairs(want) do equal(choice.colors[channel], value, name .. " " .. choice.name .. " " .. channel) end
		end
	end
end)

test("every piece offers Standard Issue first, so a dyed piece can go back", function()
	for _, data in pairs(ArmorDyeKitData.kits) do
		for piece, choices in pairs(data.pieces) do
			equal(choices[1].name, "@tool/customizer:cadk_color_original", piece)
		end
	end
end)

test("every choice of every piece sets exactly its numbers, and one use goes", function()
	local total = 0
	for kitTemplate, data in pairs(ArmorDyeKitData.kits) do
		for pieceTemplate, choices in pairs(data.pieces) do
			for index, choice in ipairs(choices) do
				local player, kit, piece = setup(kitTemplate, pieceTemplate)
				local colors = click(player, use(kit, player), 0)
				equal(#colors.rows, #choices, "rows")
				equal(colors.rows[index], choice.name, "row text")
				click(player, colors, index - 1)
				equal(count(piece.colors), count(choice.colors), "channels set")
				for channel, value in pairs(choice.colors) do equal(piece.colors["/private/index_color_" .. channel], value, "color") end
				equal(kit.uses, 9, "uses")
				equal(lastMessage(player), "@tool/customizer:" .. data.prefix .. "_success", "message")
				total = total + 1
			end
		end
	end
	equal(total, 20 * 6 + 33 * 3 + 2 * 13 + 9 * 3 + 4, "choices tried")
end)

test("the windows use the kit's own text", function()
	local player, kit = setup(REBEL, ARMOR .. "rebel_assault/armor_rebel_spec_ops_boots.iff")
	local pieces = use(kit, player)
	equal(pieces.title, "@tool/customizer:rebpvp_sui_title")
	equal(pieces.prompt, "@tool/customizer:rebpvp_prompt1")
	local colors = click(player, pieces, 0)
	equal(colors.title, "@tool/customizer:rebpvp_sui_title")
	equal(colors.prompt, "@tool/customizer:rebpvp_prompt2")
end)

test("Crusader, Imperial and Rebel kits list only their own pieces", function()
	local player = newPlayer()
	local own = { [CRUSADER] = "mandalorian_imperial/armor_mandalorian_imperial_gloves", [IMPERIAL] = "stormtrooper/armor_stormtrooper_boots", [REBEL] = "rebel_assault/armor_rebel_spec_ops_belt" }
	local items = {}
	for kit, name in pairs(own) do items[kit] = new(ARMOR .. name .. ".iff", name); items[kit]:putIn(player.inventory) end
	new(ARMOR .. "composite/armor_composite_boots.iff"):putIn(player.inventory)
	new(ARMOR .. "rebel_assault/armor_rebel_assault_belt.iff"):putIn(player.inventory)
	for kit, piece in pairs(items) do
		local sui = use(newKit(player, kit), player)
		equal(#sui.rows, 1, kit)
		equal(sui.stored["0"], tostring(piece.id), kit)
	end
end)

test("no matching piece: a message and no window", function()
	local player, kit, piece = setup()
	piece:destroy()
	equal(use(kit, player), nil, "window")
	equal(lastMessage(player), "@tool/customizer:cadk_no_crusader_armor")
end)

test("a piece in a bag is listed; one in the bank or a house is not", function()
	local player, kit, piece = setup()
	local bag, bank, house = new("bag"), new("bank"), new("house")
	bag:putIn(player.inventory)
	bank.parent, player.slots.bank = player, bank
	piece:putIn(bag)
	new(piece.template):putIn(bank)
	new(piece.template):putIn(house)
	local sui = use(kit, player)
	equal(#sui.rows, 1, "rows")
	assert(rowOf(sui, piece), "the piece in the bag")
	click(player, click(player, sui, 0), 0)
	equal(kit.uses, 9, "uses")
end)

test("kit and piece in the backpack on the player's back", function()
	local player, kit, piece = setup()
	local backpack = new("backpack")
	backpack:wear(player, "back")
	kit:putIn(backpack)
	piece:putIn(backpack)
	local sui = use(kit, player)
	equal(sui.rows[1], "Helmet")
	click(player, click(player, sui, 0), 1)
	equal(piece.colors["/private/index_color_1"], 0)
	equal(kit.uses, 9, "uses")
end)

-- A crate's one piece stands for all in it; the kit in a crafting tool is not finished yet
test("a piece or a kit in a factory crate or a crafting tool is left alone", function()
	for _, template in ipairs({ "object/factory/factory_crate_armor.iff", "object/tangible/crafting/station/generic_tool.iff" }) do
		local player, kit, piece = setup()
		local holder = new(template)
		holder:putIn(player.inventory)
		local sui = use(kit, player)
		local colors = click(player, sui, 0)
		piece:putIn(holder)
		equal(use(kit, player), nil, "list with the piece in " .. template)
		click(player, colors, 0)
		untouched(kit, piece)
		piece:putIn(player.inventory)
		kit:putIn(holder)
		equal(use(kit, player), nil, "list with the kit in " .. template)
		click(player, colors, 0)
		untouched(kit, piece)
	end
end)

test("worn pieces are listed and marked, in every armor slot", function()
	local player, kit, piece = setup()
	piece:destroy()
	for _, slot in ipairs({ "hat", "chest2", "bicep_l", "bicep_r", "bracer_upper_l", "bracer_upper_r", "gloves", "pants1", "shoes", "utility_belt" }) do
		new(ARMOR .. "mandalorian_rebel/armor_mandalorian_rebel_helmet.iff", slot):wear(player, slot)
	end
	local sui = use(kit, player)
	equal(#sui.rows, 10, "rows")
	equal(sui.rows[1], "hat (Worn)")
end)

test("a worn piece gives unequip_first; no second list, no use taken", function()
	local player, kit, piece = setup()
	piece:wear(player, "hat")
	local sui = use(kit, player)
	equal(click(player, sui, 0), nil, "second window")
	equal(lastMessage(player), "@tool/customizer:unequip_first")
	equal(player.messages[#player.messages].tt, "Helmet")
	untouched(kit, piece)
end)

test("cancel in either list takes no use", function()
	local player, kit, piece = setup()
	equal(click(player, use(kit, player), 0, true), nil, "window after cancel")
	click(player, click(player, use(kit, player), 0), 0, true)
	untouched(kit, piece)
end)

local changes = {
	["traded"] = function(item) item:putIn(newPlayer().inventory) end,
	["dropped"] = function(item) item:remove() end,
	["destroyed"] = function(item) item:destroy() end,
}

test("piece traded, dropped, destroyed or put on before either choice: no change, no use", function()
	changes["put on"] = function(item, player) item:wear(player, "hat") end
	for _, change in pairs(changes) do
		for _, early in ipairs({ true, false }) do
			local player, kit, piece = setup()
			local sui = use(kit, player)
			if (early) then change(piece, player) end
			local colors = click(player, sui, 0)
			if (early) then equal(colors, nil, "second window") else change(piece, player); click(player, colors, 0) end
			untouched(kit, piece)
		end
	end
	changes["put on"] = nil
end)

test("kit traded, dropped or destroyed before either choice: no change", function()
	for _, change in pairs(changes) do
		for _, early in ipairs({ true, false }) do
			local player, kit, piece = setup()
			local sui = use(kit, player)
			if (early) then change(kit, player) end
			local colors = click(player, sui, 0)
			if (early) then equal(colors, nil, "second window") else change(kit, player); click(player, colors, 0) end
			untouched(kit, piece)
		end
	end
end)

test("one use left: the color is on and the kit is gone, not touched afterwards", function()
	local player, kit, piece = setup(nil, nil, 1)
	click(player, click(player, use(kit, player), 0), 1)
	equal(piece.colors["/private/index_color_1"], 0)
	equal(kit.destroyed, true, "kit destroyed")
	equal(lastMessage(player), "@tool/customizer:cadk_success")
end)

test("two windows from a kit with one use: the second changes nothing", function()
	local player, kit, piece = setup(nil, nil, 1)
	local second = new(piece.template, "Second")
	second:putIn(player.inventory)
	local pieces = use(kit, player)
	local first, other = click(player, pieces, rowOf(pieces, piece)), click(player, pieces, rowOf(pieces, second))
	click(player, first, 1)
	click(player, other, 1)
	equal(count(piece.colors), 2)
	equal(count(second.colors), 0)
end)

test("two windows open: each colors the piece it was opened for", function()
	local player, kit, piece = setup()
	local second = new(piece.template, "Second")
	second:putIn(player.inventory)
	local pieces = use(kit, player)
	local first, other = click(player, pieces, rowOf(pieces, piece)), click(player, pieces, rowOf(pieces, second))
	click(player, first, 1)
	click(player, other, 2)
	equal(piece.colors["/private/index_color_1"], 0)
	equal(second.colors["/private/index_color_1"], 55)
	equal(kit.uses, 8, "uses")
end)

test("a row number outside the list changes nothing", function()
	for _, row in ipairs({ "-1", "6", "99", "", "1.5", "kit", "piece", "nonsense" }) do
		local player, kit, piece = setup()
		local sui = use(kit, player)
		equal(click(player, sui, row), nil, "second window for " .. row)
		click(player, click(player, sui, 0), row)
		untouched(kit, piece)
	end
	local player, kit, piece = setup()
	ArmorDyeKitMenuComponent:pieceChosen(player, use(kit, player), 0)
	untouched(kit, piece)
end)

test("a kit without uses, or lying in a house, does nothing", function()
	local player, kit, piece = setup(nil, nil, 0)
	equal(use(kit, player), nil, "window")
	untouched(kit, piece, 0)
	player, kit, piece = setup()
	kit:putIn(new("house"))
	equal(use(kit, player), nil, "window")
	untouched(kit, piece)
end)

test("the menu offers Use only for a kit the player carries", function()
	local player, kit = setup()
	local function items()
		local list = {}
		ArmorDyeKitMenuComponent:fillObjectMenuResponse(kit, { addRadialMenuItem = function(_, id, _, text) list[id] = text end }, player)
		return list
	end
	equal(items()[20], "@ui_radial:item_use")
	kit:putIn(new("house"))
	equal(count(items()), 0)
	equal(use(kit, player), nil)
end)

-- Runs one template file and returns the table it registers; unknown names are the client templates they extend
local function load(template)
	local entry = assert(templates[template], template .. " has no template file")
	local env, result = {}, nil
	env.ObjectTemplates = { addTemplate = function(_, object, path) if (path == template) then result = object end end }
	setmetatable(env, { __index = function(_, name)
		return name:match("^object_") and { new = function(_, object) return object end } or name
	end })
	assert(loadfile(entry.path, "t", env))()
	return assert(result, template .. " registers nothing")
end

local SCHEMATICS = { [CRUSADER] = "crusader_armor_dye_kit", [IMPERIAL] = "pvp_spec_ops_imperial_armor_dye_kit", [REBEL] = "pvp_spec_ops_rebel_armor_dye_kit" }

test("each kit has 10 uses and the dye kit menu", function()
	for kit in pairs(SCHEMATICS) do
		equal(load(kit).useCount, 10, kit)
		equal(load(kit).objectMenuComponent, "ArmorDyeKitMenuComponent", kit)
	end
end)

test("each schematic: 20 metal, 20 gemstone, complexity 12, xp 26, makes its own kit", function()
	for kit, name in pairs(SCHEMATICS) do
		local schematic = load("object/draft_schematic/armor/" .. name .. ".iff")
		equal(schematic.templateType, "DRAFTSCHEMATIC", name)
		equal(schematic.targetTemplate, kit, name)
		equal(schematic.complexity, 12, name)
		equal(schematic.xp, 26, name)
		equal(schematic.craftingToolTab, 524288, name)
		equal(table.concat(schematic.resourceTypes, ","), "metal,gemstone", name)
		equal(table.concat(schematic.resourceQuantities, ","), "20,20", name)
		equal(table.concat(schematic.ingredientTitleNames, ","), "kit_structure,dye_base", name)
		for _, list in ipairs({ "ingredientTemplateNames", "ingredientSlotType", "contribution" }) do equal(#schematic[list], 2, name .. " " .. list) end
	end
end)

test("the three schematics are loaded once, the Color Kit's not yet", function()
	local file = assert(io.open("scripts/managers/crafting/schematics.lua"))
	local body = file:read("a")
	file:close()
	for _, name in pairs(SCHEMATICS) do
		local _, times = body:gsub('"object/draft_schematic/armor/' .. name .. '%.iff"', "")
		equal(times, 1, name)
	end
	equal(body:find("crafted_armor_recolor_kit", 1, true), nil, "Color Kit")
end)

-- Templates under a folder whose file sets this menu
local function withMenu(folder, menu)
	local found = {}
	for template, entry in pairs(templates) do
		if (template:sub(1, #ARMOR + #folder) == ARMOR .. folder and entry.body:find('objectMenuComponent = "' .. menu .. '"', 1, true)) then
			found[template] = true
		end
	end
	return found
end

test("no piece of a kit has the free color menu", function()
	local free = withMenu("", "ArmorObjectMenuComponent")
	for _, kit in pairs(ArmorDyeKitData.kits) do
		for piece in pairs(kit.pieces) do equal(free[piece], nil, piece) end
	end
end)

test("pieces that had it keep the other wearable options", function()
	equal(count(withMenu("mandalorian_imperial/", "WearableObjectMenuComponent")), 10)
	equal(count(withMenu("mandalorian_rebel/", "WearableObjectMenuComponent")), 10)
	equal(count(withMenu("stormtrooper/", "WearableObjectMenuComponent")), 2)
	equal(count(withMenu("clone_trooper/", "WearableObjectMenuComponent")), 9)
end)

-- As in NGE, its variants have fixed color schemes
test("clone trooper armor cannot be recolored: no kit and no free menu", function()
	equal(count(withMenu("clone_trooper/", "ArmorObjectMenuComponent")), 0, "free menu")
	for name, kit in pairs(ArmorDyeKitData.kits) do
		for piece in pairs(kit.pieces) do equal(piece:find("clone_trooper", 1, true), nil, name) end
	end
end)

test("composite, rebel_assault and rebel_battle still have the free menu", function()
	equal(count(withMenu("composite/", "ArmorObjectMenuComponent")), 9)
	equal(count(withMenu("rebel_assault/", "ArmorObjectMenuComponent")), 10)
	equal(count(withMenu("rebel_battle/", "ArmorObjectMenuComponent")), 10)
end)

-- item_n has no lines for them, here or in NGE, where these pieces were only sold under other item names
test("the Rebel Spec Ops pieces have names", function()
	local names = {}
	for piece in pairs(ArmorDyeKitData.kits[REBEL].pieces) do
		local name = load(piece).customName
		assert(name and name:match("^Rebel Spec Ops Armor %u"), piece)
		equal(names[name], nil, name)
		names[name] = true
	end
end)

-- The recruiters: the real price tables and screenplay, with only the server calls replaced
Object = { new = function(self, object) return setmetatable(object or {}, { __index = self }) end }
local winner
CriesOfAlderaan = { getWinningFaction = function() return winner end }
package.preload["managers.object.object_manager"] = function() return {} end
dofile("scripts/screenplays/gcw/recruiters/factionPerkData.lua")
dofile("scripts/screenplays/gcw/recruiters/recruiterScreenplay.lua")

local FORSALE = {
	imperial = { crusader_armor_dye_kit = "@item_n:crusader_armor_dye_kit_n", pvp_spec_ops_imperial_armor_dye_kit = "@item_n:pvp_spec_ops_imperial_dye_kit_n" },
	rebel = { crusader_armor_dye_kit = "@item_n:crusader_armor_dye_kit_n", pvp_spec_ops_rebel_armor_dye_kit = "@item_n:pvp_spec_ops_rebel_dye_kit_n" },
}

test("each recruiter sells the Crusader kit and its own side's kit: 750, permanent", function()
	for faction, kits in pairs(FORSALE) do
		local data = recruiterScreenplay:getFactionDataTable(faction)
		equal(#data.schematicList, 3, faction .. " list")
		equal(count(data.schematic), 3, faction .. " schematics")
		for name, display in pairs(kits) do
			local entry = assert(data.schematic[name], faction .. " " .. name)
			equal(entry.item, "object/draft_schematic/armor/" .. name .. ".iff", name)
			equal(entry.display, display, name)
			equal(entry.cost, 750, name)
			equal(entry.useCount, -1, name)
			equal(entry.type, data.schematic.dead_eye_prototype.type, name)
		end
	end
end)

test("the dead eye schematic is the last entry of both lists", function()
	for faction in pairs(FORSALE) do
		local list = recruiterScreenplay:getFactionDataTable(faction).schematicList
		equal(list[#list], "dead_eye_prototype", faction)
	end
end)

test("winning, losing or neither: the schematic in a row is the one its position buys", function()
	local hashes = recruiterScreenplay.factionHashCode
	for faction in pairs(FORSALE) do
		local data = recruiterScreenplay:getFactionDataTable(faction)
		for name, entry in pairs(data.schematic) do savedTexts[entry.display] = name end
		for _, side in ipairs({ hashes.imperial, hashes.rebel, 0 }) do
			winner = side
			local rows = recruiterScreenplay:getSchematicOptions(faction, 1, 1)
			equal(#rows, side == hashes[faction] and 3 or 2, faction .. " rows")
			for position, row in ipairs(rows) do
				local bought = recruiterScreenplay:getItemListTable(faction, "fp_schematics")[position]
				equal(row[1], recruiterScreenplay:generateSuiString(data.schematic[bought].display, 750), faction .. " row " .. position)
			end
		end
	end
end)

print(passed .. " passed, " .. failed .. " failed")
os.exit(failed == 0)
