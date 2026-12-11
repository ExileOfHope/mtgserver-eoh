tulrus_magma_drenched = Creature:new {
	customName = "a Magma Drenched Tulrus",
	socialGroup = "tulrus",
	faction = "",
	mobType = MOB_CARNIVORE,
	level = 84,
	chanceHit = 0.7,
	damageMin = 535,
	damageMax = 780,
	baseXp = 7945,
	baseHAM = 29000,
	baseHAMmax = 36000,
	armor = 1,
	resists = {138,119,10,-1,-1,-1,10,138,-1},
	meatType = "meat_wild",
	meatAmount = 33,
	hideType = "hide_leathery",
	hideAmount = 30,
	boneType = "",
	boneAmount = 0,
	milk = 0,
	tamingChance = 0,
	ferocity = 0,
	pvpBitmask = ATTACKABLE,
	creatureBitmask = PACK + STALKER,
	optionsBitmask = AIENABLED,
	diet = CARNIVORE,
	scale = 1.5,
	customAiMap = "",

	templates = {
		"object/mobile/som/tulrus_magma_drenched.iff"
	},

	lootGroups = {
		{
			groups = {
				{group = "mustafar_creature_cube_1p", chance = 5000000},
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

CreatureTemplates:addCreatureTemplate(tulrus_magma_drenched, "tulrus_magma_drenched")