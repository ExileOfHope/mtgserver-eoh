CreatureDizzyAttackCommand = {
	name = "creaturedizzyattack",
	combatSpam = "attack",
	animation = "creature_attack_special_2",
	animType = GENERATE_INTENSITY,
	stateEffects = {
		StateEffect(
			DIZZY_EFFECT,
			{},
			{"dizzy_defense"},
			{"jedi_state_defense", "resistance_states"},
			85,
			0,
			10
		)
	}
}

AddCommand(CreatureDizzyAttackCommand)
