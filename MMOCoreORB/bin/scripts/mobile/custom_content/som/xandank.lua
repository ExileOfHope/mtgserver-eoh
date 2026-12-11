xandank = Creature:new {
	customName = "a xandank",
	socialGroup = "xandank",
	faction = "",
	mobType = MOB_CARNIVORE,
	level = 73,
	chanceHit = 0.75,
	damageMin = 570,
	damageMax = 850,
	baseXp = 7023,
	baseHAM = 12000,
	baseHAMmax = 15000,
	armor = 1,
	resists = {108,2,2,-1,-1,2,2,-1,-1},
	meatType = "meat_insect",
	meatAmount = 1,
	hideType = "hide_scaley",
	hideAmount = 2,
	boneType = "",
	boneAmount = 0,
	milk = 0,
	tamingChance = 0,
	ferocity = 0,
	pvpBitmask = ATTACKABLE,
	creatureBitmask = PACK + STALKER,
	optionsBitmask = AIENABLED,
	diet = CARNIVORE,
	scale = 1.25,
	customAiMap = "",

	templates = {
		"object/mobile/som/xandank.iff"
	},
	-- NGE creatures.tab hue 1 (xandank): palette indices 0-7
	hues = { 0, 1, 2, 3, 4, 5, 6, 7 },

	lootGroups = {
		{
			groups = {
				{group = "mustafar_xandank_jaw_group", chance = 5000000},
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
		{"creaturebleeding", ""},
	},
	secondaryAttacks = {},
	conversationTemplate = ""
}

CreatureTemplates:addCreatureTemplate(xandank, "xandank")

xandank_cobak = deepcopy(xandank)
-- NGE creatures.tab hue 2 (som_xandank_cobak): palette indices 8-15
xandank_cobak.hues = { 8, 9, 10, 11, 12, 13, 14, 15 }
xandank_cobak.lootGroups = {
	{
		groups = {
			{group = "mustafar_xandank_jaw_group", chance = 5000000},
			{group = "mustafar_creature_junk", chance = 5000000}
		},
		lootChance = 10000000
	},
	{
		groups = {
			{group = "mustafar_xandank_jaw_group", chance = 5000000},
			{group = "mustafar_creature_junk", chance = 5000000}
		},
		lootChance = 10000000
	}
}

CreatureTemplates:addCreatureTemplate(xandank_cobak, "xandank_cobak")