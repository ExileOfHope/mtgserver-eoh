CreatureFireAttackCommand = {
	name = "creaturefireattack",
	combatSpam = "attack",
	animation = "creature_attack_special_1",
	animType = GENERATE_INTENSITY,
	range = 32,
	poolsToDamage = HEALTH_ATTRIBUTE,
	dotEffects = {
		-- Six pulses at 37.5% of the unmitigated hit total about 2.25 hits.
		DotEffect(
			ONFIRE,
			{ "resistance_fire", "fire_resist" },
			HEALTH,
			true,
			0,
			100,
			0,
			60,
			37.5,
			0
		)
	}
}

AddCommand(CreatureFireAttackCommand)
