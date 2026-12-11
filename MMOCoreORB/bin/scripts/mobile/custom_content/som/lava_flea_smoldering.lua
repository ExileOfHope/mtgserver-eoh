lava_flea_smoldering = Creature:new {
	customName = "Smoldering Lava Flea",
	socialGroup = "lava_flea",
	faction = "",
	mobType = MOB_CARNIVORE,
	level = 80,
	chanceHit = 0.75,
	damageMin = 570,
	damageMax = 850,
	baseXp = 7668,
	baseHAM = 12000,
	baseHAMmax = 15000,
	armor = 1,
	resists = {16,133,16,155,155,155,16,16,-1},
	meatType = "meat_insect",
	meatAmount = 19,
	hideType = "hide_scaley",
	hideAmount = 24,
	boneType = "",
	boneAmount = 0,
	milk = 0,
	tamingChance = 0,
	ferocity = 0,
	pvpBitmask = ATTACKABLE,
	creatureBitmask = PACK + STALKER,
	optionsBitmask = AIENABLED,
	diet = CARNIVORE,
	scale = 2,
	customAiMap = "",

	templates = {
		"object/mobile/som/lava_flea_smoldering.iff"
	},

	lootGroups = {
		{
			groups = {
				{group = "mustafar_creature_cube_1x", chance = 5000000},
				{group = "mustafar_insect_junk", chance = 5000000}
			},
			lootChance = 10000000
		}
	},

	-- Primary and secondary weapon should be different types (rifle/carbine, carbine/pistol, rifle/unarmed, etc)
	-- Unarmed should be put on secondary unless the mobile doesn't use weapons, in which case "unarmed" should be put primary and "none" as secondary
	primaryWeapon = "unarmed",
	secondaryWeapon = "none",

	-- primaryAttacks and secondaryAttacks should be separate skill groups specific to the weapon type listed in primaryWeapon and secondaryWeapon
	-- Use merge() to merge groups in creatureskills.lua together. If a weapon is set to "none", set the attacks variable to empty brackets
	primaryAttacks = {},
	secondaryAttacks = {},
	conversationTemplate = ""
}

CreatureTemplates:addCreatureTemplate(lava_flea_smoldering, "lava_flea_smoldering")