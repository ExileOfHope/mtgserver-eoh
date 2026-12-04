CreaturePoisonAttackCommand = {
	name = "creaturepoisonattack",
	combatSpam = "attack",
	animation = "creature_attack_special_1",
	animType = GENERATE_INTENSITY,
	range = 32,
	poolsToDamage = ACTION_ATTRIBUTE,
	dotEffects = {
		-- Three pulses at about 33.3% of the unmitigated hit total about one hit.
		DotEffect(
			POISONED,
			{ "resistance_poison", "poison_disease_resist" },
			ACTION,
			true,
			0,
			100,
			0,
			30,
			33.333,
			0
		)
	}
}

AddCommand(CreaturePoisonAttackCommand)
