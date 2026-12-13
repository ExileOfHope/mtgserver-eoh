object_draft_schematic_armor_pvp_spec_ops_imperial_armor_dye_kit = object_draft_schematic_armor_shared_pvp_spec_ops_imperial_armor_dye_kit:new {
	templateType = DRAFTSCHEMATIC,

	customObjectName = "Imperial Spec Ops Armor Dye Kit",

	craftingToolTab = 524288, -- (See DraftSchematicObjectTemplate.h)
	complexity = 12,
	size = 1,
	factoryCrateType = "object/factory/factory_crate_electronics.iff",

	xpType = "crafting_general",
	xp = 26,

	assemblySkill = "general_assembly",
	experimentingSkill = "general_experimentation",
	customizationSkill = "clothing_customization",

	customizationOptions = {},
	customizationStringNames = {},
	customizationDefaults = {},

	ingredientTemplateNames = {"craft_item_ingredients_n", "craft_item_ingredients_n"},
	ingredientTitleNames = {"kit_structure", "dye_base"},
	ingredientSlotType = {0, 0},
	resourceTypes = {"metal", "gemstone"},
	resourceQuantities = {20, 20},
	contribution = {100, 100},

	targetTemplate = "object/tangible/item/pvp_spec_ops_imperial_dye_kit.iff",

	additionalTemplates = {}
}

ObjectTemplates:addTemplate(object_draft_schematic_armor_pvp_spec_ops_imperial_armor_dye_kit, "object/draft_schematic/armor/pvp_spec_ops_imperial_armor_dye_kit.iff")
