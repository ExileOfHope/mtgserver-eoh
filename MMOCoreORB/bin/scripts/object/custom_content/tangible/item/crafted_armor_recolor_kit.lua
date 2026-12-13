object_tangible_item_crafted_armor_recolor_kit = object_tangible_item_shared_crafted_armor_recolor_kit:new {
	objectMenuComponent = "ArmorColorKitMenuComponent",
	useCount = 10, -- Made by staff; crafting sets its own number

	-- 1 to 10 uses
	numberExperimentalProperties = {1, 1, 1, 2},
	experimentalProperties = {"XX", "XX", "XX", "CD", "OQ"},
	experimentalWeights = {1, 1, 1, 1, 1},
	experimentalGroupTitles = {"null", "null", "null", "exp_quality"},
	experimentalSubGroupTitles = {"null", "null", "hit_points", "charges"},
	experimentalMin = {0, 0, 1000, 1},
	experimentalMax = {0, 0, 1000, 10},
	experimentalPrecision = {0, 0, 0, 0},
	experimentalCombineType = {0, 0, 1, 1},
}

ObjectTemplates:addTemplate(object_tangible_item_crafted_armor_recolor_kit, "object/tangible/item/crafted_armor_recolor_kit.iff")
