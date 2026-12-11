cinderclaw = Creature:new {
	customName = "Cinderclaw",
	socialGroup = "jundak",
	faction = "",
	mobType = MOB_CARNIVORE,
	level = 98,
	chanceHit = 0.95,
	damageMin = 620,
	damageMax = 950,
	baseXp = 9336,
	baseHAM = 20000,
	baseHAMmax = 25000,
	armor = 2,
	resists = {129,137,0,157,157,157,0,0,-1},
	meatType = "meat_insect",
	meatAmount = 23,
	hideType = "hide_scaley",
	hideAmount = 35,
	boneType = "",
	boneAmount = 0,
	milk = 0,
	tamingChance = 0,
	ferocity = 0,
	pvpBitmask = ATTACKABLE,
	creatureBitmask = PACK + STALKER,
	optionsBitmask = AIENABLED,
	diet = CARNIVORE,
	scale = 2.1,
	customAiMap = "",

	templates = {
		"object/mobile/som/cinderclaw.iff"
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
	primaryAttacks = { {"creaturepoisonattack", ""} },
	secondaryAttacks = {},
	conversationTemplate = ""
}

CreatureTemplates:addCreatureTemplate(cinderclaw, "cinderclaw")