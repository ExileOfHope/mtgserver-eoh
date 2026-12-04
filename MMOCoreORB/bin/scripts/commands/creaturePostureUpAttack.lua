CreaturePostureUpAttackCommand = {
	name = "creaturepostureupattack",
	combatSpam = "attack",
	animation = "creature_attack_special_2",
	animType = GENERATE_INTENSITY,
	stateEffects = {
		StateEffect(
			POSTUREUP_EFFECT,
			{ "postureUpRecovery" },
			{"posture_change_up_defense"},
			{"jedi_state_defense", "resistance_states"},
			85,
			0,
			0
		)
	}
}

AddCommand(CreaturePostureUpAttackCommand)
