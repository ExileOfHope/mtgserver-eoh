object_draft_schematic_chemistry_instant_stimpack_stimpack_e = object_draft_schematic_chemistry_instant_stimpack_shared_stimpack_e:new {
	templateType = DRAFTSCHEMATIC,

	customObjectName = "Instant Stimpack - E",

	craftingToolTab = 64,
	complexity = 32,
	size = 3,
	factoryCrateSize = 50,
	factoryCrateType = "object/factory/factory_crate_chemicals.iff",

	xpType = "crafting_medicine_general",
	xp = 80,

	assemblySkill = "medicine_assembly",
	experimentingSkill = "medicine_experimentation",
	customizationSkill = "medicine_customization",

	customizationOptions = {},
	customizationStringNames = {},
	customizationDefaults = {},

	ingredientTemplateNames = {"craft_chemical_ingredients_n", "craft_chemical_ingredients_n", "craft_chemical_ingredients_n", "craft_chemical_ingredients_n", "craft_chemical_ingredients_n"},
	ingredientTitleNames = {"organic_element", "inorganic_element", "delivery_medium", "drug_duration_compound", "drug_strength_compound"},
	ingredientSlotType = {0, 0, 1, 1, 1},
	resourceTypes = {"fruit", "fiberplast_tatooine", "object/tangible/component/chemistry/shared_liquid_delivery_suspension_advanced.iff", "object/tangible/component/chemistry/shared_release_mechanism_duration_advanced.iff", "object/tangible/component/chemistry/shared_biologic_effect_controller_advanced.iff"},
	resourceQuantities = {30, 30, 2, 2, 3},
	contribution = {100, 100, 100, 100, 100},

	targetTemplate = "object/tangible/medicine/instant_stimpack/stimpack_e.iff",

	additionalTemplates = {}
}

ObjectTemplates:addTemplate(object_draft_schematic_chemistry_instant_stimpack_stimpack_e, "object/draft_schematic/chemistry/instant_stimpack/stimpack_e.iff")
