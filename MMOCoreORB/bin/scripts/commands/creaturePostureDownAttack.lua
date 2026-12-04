CreaturePostureDownAttackCommand = {
	name = "creatureposturedownattack",
	combatSpam = "attack",
	animation = "creature_attack_special_1",
	animType = GENERATE_INTENSITY,
	stateEffects = {
		StateEffect(
			POSTUREDOWN_EFFECT,
			{ "postureDownRecovery" },
			{"posture_change_down_defense"},
			{"jedi_state_defense", "resistance_states"},
			85,
			0,
			0
		)
	}
}

AddCommand(CreaturePostureDownAttackCommand)
