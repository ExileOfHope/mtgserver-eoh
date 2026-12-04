CreatureBleedingCommand = {
	name = "creaturebleeding",
	combatSpam = "attack",
	animation = "creature_attack_special_2",
	animType = GENERATE_INTENSITY,

	dotEffects = {
		DotEffect(
			BLEEDING,
			{"resistance_bleeding", "bleed_resist"},
			ATTACK_POOL,
			true,
			0,
			100,
			50,
			120
		)
	}
}

AddCommand(CreatureBleedingCommand)
