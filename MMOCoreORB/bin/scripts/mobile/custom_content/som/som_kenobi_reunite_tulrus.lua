som_kenobi_reunite_tulrus = Creature:new {
	customName = "Magma Horn",
	socialGroup = "tulrus",
	faction = "",
	mobType = MOB_CARNIVORE,
	level = 81,
	chanceHit = 0.65,
	damageMin = 570,
	damageMax = 850,
	baseXp = 7761,
	baseHAM = 16000,
	baseHAMmax = 19000,
	armor = 1,
	resists = {138,119,8,-1,-1,8,8,138,-1},
	meatType = "meat_wild",
	meatAmount = 42,
	hideType = "hide_leathery",
	hideAmount = 33,
	boneType = "",
	boneAmount = 0,
	milk = 0,
	tamingChance = 0,
	ferocity = 0,
	pvpBitmask = ATTACKABLE,
	creatureBitmask = PACK + STALKER,
	optionsBitmask = AIENABLED,
	diet = CARNIVORE,
	scale = 1.6,
	customAiMap = "",

	templates = {
		"object/mobile/som/som_kenobi_reunite_tulrus.iff"
	},

	lootGroups = {
		{
			groups = {
				{group = "mustafar_tulrus_horn_group", chance = 5000000},
				{group = "mustafar_creature_junk", chance = 5000000}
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
	primaryAttacks = {
		{"creatureknockdownattack", ""},
		{"creatureareaattack", ""},
		{"bm_trample", ""},
	},
	secondaryAttacks = {},
	conversationTemplate = ""
}

CreatureTemplates:addCreatureTemplate(som_kenobi_reunite_tulrus, "som_kenobi_reunite_tulrus")