object_tangible_medicine_instant_stimpack_stimpack_c = object_tangible_medicine_instant_stimpack_shared_stimpack_c:new {
	gameObjectType = 8236,
	templateType = STIMPACK,
	useCount = 35,
	medicineUse = 30,
	effectiveness = 450,
	medicineClass = STIM_C,
	attributes = {0, 3},

	numberExperimentalProperties = {1, 1, 2, 2, 1, 1},
	experimentalProperties = {"XX", "XX", "OQ", "PE", "OQ", "UT", "XX", "XX"},
	experimentalWeights = {1, 1, 2, 1, 2, 1, 1, 1},
	experimentalGroupTitles = {"null", "null", "exp_effectiveness", "exp_charges", "null", "null"},
	experimentalSubGroupTitles = {"null", "null", "power", "charges", "skillmodmin", "hitpoints"},
	experimentalMin = {0, 0, 250, 5, 0, 1000},
	experimentalMax = {0, 0, 700, 15, 0, 1000},
	experimentalPrecision = {0, 0, 0, 0, 0, 0},
	experimentalCombineType = {0, 0, 1, 1, 1, 4},
}

ObjectTemplates:addTemplate(object_tangible_medicine_instant_stimpack_stimpack_c, "object/tangible/medicine/instant_stimpack/stimpack_c.iff")
