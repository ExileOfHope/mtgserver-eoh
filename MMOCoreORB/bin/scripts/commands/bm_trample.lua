BmTrampleCommand = {
	name = "bm_trample",
	damageMultiplier = 1.5,
	speedMultiplier = 1,

	combatSpam = "attack",
	animation = "creature_attack_special_2",
	animType = GENERATE_INTENSITY,

	healthCostMultiplier = 0,
	actionCostMultiplier = 0,
	mindCostMultiplier = 0,

	range = 30,
	coneRange = 30,
	coneAngle = 60,
	coneAction = true,
	poolsToDamage = RANDOM_ATTRIBUTE,

	stateEffects = {
		StateEffect(
			STUN_EFFECT,
			{},
			{"stun_defense"},
			{"jedi_state_defense", "resistance_states"},
			85,
			0,
			3
		)
	}
}

AddCommand(BmTrampleCommand)
