CreatureSnareAttackCommand = {
	name = "creaturesnareattack",
	combatSpam = "attack",
	animation = "creature_attack_ranged",
	animType = GENERATE_INTENSITY,
	damageMultiplier = 1,
	speedMultiplier = 1,
	poolsToDamage = RANDOM_ATTRIBUTE,
	trails = 255,
}

AddCommand(CreatureSnareAttackCommand)
