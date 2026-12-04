CreatureKnockdownAttackCommand = {
	name = "creatureknockdownattack",
	combatSpam = "attack",
	animation = "creature_attack_special_1",
	animType = GENERATE_INTENSITY,
	stateEffects = {
		StateEffect(
			KNOCKDOWN_EFFECT,
			{ "knockdownRecovery", "lastKnockdown" },
			{"knockdown_defense"},
			{"jedi_state_defense", "resistance_states"},
			85,
			0,
			0
		)
	}
}

AddCommand(CreatureKnockdownAttackCommand)
