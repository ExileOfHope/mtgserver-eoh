-- Robes of the Storm Caller: reward-only Jedi robe with the robe_s05 client appearance.
object_tangible_wearables_robe_mustafar_robes_of_the_storm_caller = object_tangible_wearables_robe_robe_s05:new {
	-- Server fields are not inherited from the parent template, so the race list is referenced explicitly.
	playerRaces = object_tangible_wearables_robe_robe_s05.playerRaces,

	skillMods = {
		{"jedi_force_power_max", 250},
		{"jedi_force_power_regen", 10},
		{"onehandlightsaber_accuracy", 2},
		{"twohandlightsaber_accuracy", 2},
		{"polearmlightsaber_accuracy", 2}
	},

	equipHealthBonus = 400,
	equipActionBonus = 100,

	jediRobe = true,

	objectMenuComponent = "RobeObjectMenuComponent",
	certificationsRequired = {"force_title_jedi_rank_02"},
	attributeListComponent = "JediRobeAttributeListComponent",
}

ObjectTemplates:addTemplate(object_tangible_wearables_robe_mustafar_robes_of_the_storm_caller, "object/tangible/wearables/robe/mustafar_robes_of_the_storm_caller.iff")
