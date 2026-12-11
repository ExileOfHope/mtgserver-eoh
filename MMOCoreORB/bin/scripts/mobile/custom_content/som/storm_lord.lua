storm_lord = Creature:new {
	customName = "Storm Lord",
	socialGroup = "storm_lord",
	faction = "",
	mobType = MOB_NPC,
	level = 265,
	chanceHit = 23.5,
	damageMin = 1645,
	damageMax = 3000,
	baseXp = 25266,
	baseHAM = 261000,
	baseHAMmax = 320000,
	armor = 3,
	resists = {52,52,52,52,52,52,52,52,-1},
	meatType = "",
	meatAmount = 0,
	hideType = "",
	hideAmount = 0,
	boneType = "",
	boneAmount = 0,
	milk = 0,
	tamingChance = 0,
	ferocity = 0,
	pvpBitmask = ATTACKABLE,
	creatureBitmask = PACK + STALKER,
	optionsBitmask = AIENABLED,
	diet = HERBIVORE,
	scale = 0.9,
	customAiMap = "",

	templates = {
		"object/mobile/som/storm_lord.iff"
	},

	lootGroups = {
		{
			groups = {
				{group = "mustafar_storm_lord_roll", chance = 10000000}
			},
			lootChance = 10000000
		},
		{
			groups = {
				{group = "mustafar_storm_lord_roll", chance = 10000000}
			},
			lootChance = 10000000
		},
		{
			groups = {
				{group = "mustafar_storm_lord_roll", chance = 10000000}
			},
			lootChance = 10000000
		}
	},

	-- Primary and secondary weapon should be different types (rifle/carbine, carbine/pistol, rifle/unarmed, etc)
	-- Unarmed should be put on secondary unless the mobile doesn't use weapons, in which case "unarmed" should be put primary and "none" as secondary
	primaryWeapon = "jedi_dark",
	secondaryWeapon = "jedi_dark_ranged",

	-- primaryAttacks and secondaryAttacks should be separate skill groups specific to the weapon type listed in primaryWeapon and secondaryWeapon
	-- Use merge() to merge groups in creatureskills.lua together. If a weapon is set to "none", set the attacks variable to empty brackets
	primaryAttacks = merge(marksmannovice,brawlernovice),
	secondaryAttacks = {},
	conversationTemplate = ""
}

CreatureTemplates:addCreatureTemplate(storm_lord, "storm_lord")