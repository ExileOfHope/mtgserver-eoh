vansk_blackguard = Creature:new {
	customName = "Vansk of the Blackguard",
	socialGroup = "townsperson",
	faction = "",
	mobType = MOB_NPC,
	level = 140,
	chanceHit = 4.75,
	damageMin = 945,
	damageMax = 1600,
	baseXp = 13178,
	baseHAM = 50000,
	baseHAMmax = 61000,
	armor = 2,
	resists = {45,45,45,45,45,45,45,45,-1},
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
	scale = 1,
	customAiMap = "",

	templates = {
		"object/mobile/som/vansk_blackguard.iff"
	},

	lootGroups = {
		{
			groups = {
				{group = "mustafar_vansk_reward", chance = 5000000},
				{group = "mustafar_vansk_cubes", chance = 5000000}
			},
			lootChance = 10000000
		},
		{
			groups = {
				{group = "mustafar_vansk_reward", chance = 5000000},
				{group = "mustafar_vansk_cubes", chance = 5000000}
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

CreatureTemplates:addCreatureTemplate(vansk_blackguard, "vansk_blackguard")