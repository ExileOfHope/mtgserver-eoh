-- The armor dye kits: which pieces each kit works on, and the colors it offers (ArmorDyeKitMenuComponent.lua uses it).
--
-- A choice is { name = text, colors = { [N] = value } }: N is the piece's /private/index_color_N, value a row of that
-- color's palette. The values are NGE's (armor_stats.tab, item_stats.tab), except "Standard Issue", which is the
-- piece's own default, and the grey Rebel right bicep, which here matches the left one (NGE has 5, 5).
-- Every piece offers "Standard Issue" first, so a dyed piece can go back to how it was made.

local ARMOR = "object/tangible/wearables/armor/"

-- choices("cadk_color_", standard colors, {"white", {[1] = 31, [2] = 0}}, ...)
local function choices(prefix, standard, ...)
	local list = {{name = "@tool/customizer:cadk_color_original", colors = standard}}

	for _, choice in ipairs({...}) do
		table.insert(list, {name = "@tool/customizer:" .. prefix .. choice[1], colors = choice[2]})
	end

	return list
end

local function addPieces(pieces, path, names, colors)
	for _, name in ipairs(names) do
		pieces[ARMOR .. path .. name .. ".iff"] = colors
	end
end

local SET = {"belt", "bicep_l", "bicep_r", "boots", "bracer_l", "bracer_r", "chest_plate", "gloves", "helmet", "leggings"}

-- Crusader: [1] and [2] trade places between the two factions' sets
local crusader = {}

addPieces(crusader, "mandalorian_imperial/armor_mandalorian_imperial_", SET, choices("cadk_color_", {[1] = 86, [2] = 3},
	{"white", {[1] = 31, [2] = 0}},
	{"black", {[1] = 31, [2] = 2}},
	{"red", {[1] = 31, [2] = 6}},
	{"blue", {[1] = 31, [2] = 4}},
	{"green", {[1] = 31, [2] = 5}}
))

addPieces(crusader, "mandalorian_rebel/armor_mandalorian_rebel_", SET, choices("cadk_color_", {[1] = 34, [2] = 79},
	{"white", {[1] = 0, [2] = 31}},
	{"black", {[1] = 55, [2] = 31}},
	{"red", {[1] = 119, [2] = 31}},
	{"blue", {[1] = 127, [2] = 31}},
	{"green", {[1] = 143, [2] = 31}}
))

-- Imperial Spec Ops: every stormtrooper piece. [1] = shoulder pad, [2] = armor, [3] = trim
local imperial = {}
local STORMTROOPER = "stormtrooper/armor_stormtrooper_"

addPieces(imperial, STORMTROOPER, {
	"chest_plate", "chest_plate_quest", "chest_plate_camo", "chest_plate_gcw",
	"leggings", "leggings_quest", "leggings_camo", "leggings_gcw",
	"utility_belt", "utility_belt_camo", "utility_belt_gcw"
}, choices("imppvp_color_", {[2] = 0},
	{"white", {[2] = 0}},
	{"black", {[2] = 1}}
))

addPieces(imperial, STORMTROOPER, {"gloves", "gloves_camo", "gloves_gcw"}, choices("imppvp_color_", {[2] = 0, [3] = 0},
	{"white", {[2] = 0, [3] = 0}},
	{"black", {[2] = 1, [3] = 2}}
))

addPieces(imperial, STORMTROOPER, {
	"helmet", "helmet_quest", "helmet_camo", "helmet_gcw",
	"boots", "boots_camo", "boots_gcw",
	"bicep_l", "bicep_r", "bicep_camo_l", "bicep_camo_r", "bicep_l_gcw", "bicep_r_gcw",
	"bracer_l", "bracer_r", "bracer_camo_l", "bracer_camo_r", "bracer_l_gcw", "bracer_r_gcw"
}, choices("imppvp_color_", {[2] = 0, [3] = 0},
	{"white", {[2] = 0, [3] = 2}},
	{"black", {[2] = 1, [3] = 2}}
))

addPieces(imperial, STORMTROOPER, {"pvp_officer_chest_plate", "chest_plate_groupleader_gcw"}, choices("imppvp_color_", {[2] = 0, [1] = 0},
	{"white_orange", {[2] = 0, [1] = 0}},
	{"white_white", {[2] = 0, [1] = 6}},
	{"white_black", {[2] = 0, [1] = 8}},
	{"white_red", {[2] = 0, [1] = 1}},
	{"white_blue", {[2] = 0, [1] = 4}},
	{"white_yellow", {[2] = 0, [1] = 2}},
	{"black_orange", {[2] = 1, [1] = 0}},
	{"black_white", {[2] = 1, [1] = 6}},
	{"black_black", {[2] = 1, [1] = 8}},
	{"black_red", {[2] = 1, [1] = 1}},
	{"black_blue", {[2] = 1, [1] = 4}},
	{"black_yellow", {[2] = 1, [1] = 2}}
))

-- Rebel Spec Ops: 0 = grey, 3 = olive, 4 = green, 5 = black; which of the two colors is the plate differs per piece
local rebel = {}
local REBEL_SPEC_OPS = "rebel_assault/armor_rebel_spec_ops_"

addPieces(rebel, REBEL_SPEC_OPS, {"bicep_l", "bicep_r", "bracer_r", "helmet"}, choices("rebpvp_color_", {[1] = 3, [2] = 4},
	{"grey", {[1] = 5, [2] = 0}},
	{"green", {[1] = 5, [2] = 4}}
))

addPieces(rebel, REBEL_SPEC_OPS, {"boots", "leggings"}, choices("rebpvp_color_", {[1] = 3, [2] = 4},
	{"grey", {[1] = 0, [2] = 5}},
	{"green", {[1] = 5, [2] = 4}}
))

addPieces(rebel, REBEL_SPEC_OPS, {"bracer_l"}, choices("rebpvp_color_", {[1] = 3, [2] = 4},
	{"grey", {[1] = 0, [2] = 5}},
	{"green", {[1] = 4, [2] = 5}}
))

addPieces(rebel, REBEL_SPEC_OPS, {"belt"}, choices("rebpvp_color_", {[1] = 3, [2] = 4},
	{"grey", {[1] = 5, [2] = 0}},
	{"green", {[1] = 4, [2] = 5}}
))

addPieces(rebel, REBEL_SPEC_OPS, {"gloves"}, choices("rebpvp_color_", {[1] = 3},
	{"grey", {[1] = 5}},
	{"green", {[1] = 4}}
))

addPieces(rebel, REBEL_SPEC_OPS, {"chest_plate"}, choices("rebpvp_color_", {[1] = 3, [2] = 4},
	{"black_grey", {[1] = 0, [2] = 5}},
	{"black_green", {[1] = 4, [2] = 5}},
	{"black_black", {[1] = 5, [2] = 5}}
))

-- prefix: the kit's lines in string/en/tool/customizer.stf
ArmorDyeKitData = {
	kits = {
		["object/tangible/item/crusader_armor_dye_kit.iff"] = {prefix = "cadk", pieces = crusader},
		["object/tangible/item/pvp_spec_ops_imperial_dye_kit.iff"] = {prefix = "imppvp", pieces = imperial},
		["object/tangible/item/pvp_spec_ops_rebel_dye_kit.iff"] = {prefix = "rebpvp", pieces = rebel}
	}
}
