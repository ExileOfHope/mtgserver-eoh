CreatureConeAttackCommand = {
	name = "creatureconeattack",
	damageMultiplier = 1.5,
	speedMultiplier = 1,

	combatSpam = "attack",
	animation = "creature_attack_special_2",
	animType = GENERATE_INTENSITY,

	healthCostMultiplier = 0,
	actionCostMultiplier = 0,
	mindCostMultiplier = 0,

	range = 15,
	coneRange = 15,
	coneAngle = 30,
	coneAction = true,
	poolsToDamage = RANDOM_ATTRIBUTE
}

AddCommand(CreatureConeAttackCommand)
