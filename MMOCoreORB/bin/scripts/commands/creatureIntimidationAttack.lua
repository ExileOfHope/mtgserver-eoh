CreatureIntimidationAttackCommand = {
	name = "creatureintimidationattack",
	combatSpam = "attack",
	animation = "creature_attack_special_1",
	animType = GENERATE_INTENSITY,
	stateEffects = {
		StateEffect(
			INTIMIDATE_EFFECT,
			{},
			{"intimidate_defense"},
			{"jedi_state_defense", "resistance_states"},
			85,
			0,
			10
		)
	}
}

AddCommand(CreatureIntimidationAttackCommand)
