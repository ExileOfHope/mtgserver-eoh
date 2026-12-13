object_draft_schematic_armor_crafted_armor_recolor_kit = object_draft_schematic_armor_shared_crafted_armor_recolor_kit:new {
	templateType = DRAFTSCHEMATIC,

	customObjectName = "Crafted Armor Color Kit",

	craftingToolTab = 524288, -- (See DraftSchematicObjectTemplate.h)
	complexity = 30,
	size = 1,
	factoryCrateType = "object/factory/factory_crate_electronics.iff",

	xpType = "crafting_general",
	xp = 40,

	assemblySkill = "general_assembly",
	experimentingSkill = "general_experimentation",
	customizationSkill = "clothing_customization",

	customizationOptions = {},
	customizationStringNames = {},
	customizationDefaults = {},

	-- As in NGE, except for the control unit: NGE uses the advanced one, which nobody can learn to make here
	ingredientTemplateNames = {"craft_item_ingredients_n", "craft_item_ingredients_n", "craft_item_ingredients_n", "craft_item_ingredients_n", "craft_item_ingredients_n"},
	ingredientTitleNames = {"kit_structure", "dye_base", "dye_pigment", "kit_circuit", "electronic_control_unit"},
	ingredientSlotType = {0, 0, 0, 1, 1},
	resourceTypes = {"metal", "gemstone", "vegetable_fungi", "object/tangible/component/item/shared_electronics_memory_module.iff", "object/tangible/component/item/shared_electronic_control_unit.iff"},
	resourceQuantities = {50, 20, 100, 2, 2},
	contribution = {100, 100, 100, 100, 100},

	targetTemplate = "object/tangible/item/crafted_armor_recolor_kit.iff",

	additionalTemplates = {}
}

ObjectTemplates:addTemplate(object_draft_schematic_armor_crafted_armor_recolor_kit, "object/draft_schematic/armor/crafted_armor_recolor_kit.iff")
