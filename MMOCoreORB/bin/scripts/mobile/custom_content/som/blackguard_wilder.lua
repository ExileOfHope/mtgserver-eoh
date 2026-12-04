blackguard_wilder = Creature:new {
	customName = "Blackguard Wilder",
	socialGroup = "townsperson",
	faction = "",
	mobType = MOB_NPC,
	level = 80,
	chanceHit = 0.8,
	damageMin = 625,
	damageMax = 960,
	baseXp = 7668,
	baseHAM = 11000,
	baseHAMmax = 14000,
	armor = 1,
	resists = {13,13,13,13,13,13,13,13,-1},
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
		"object/mobile/som/blackguard_wilder.iff"
	},

	lootGroups = {
		{
			groups = {
				{group = "mustafar_blackguard_cubes", chance = 5000000},
				{group = "mustafar_npc_junk", chance = 5000000}
			},
			lootChance = 10000000
		},
		{
			groups = {
				{group = "mustafar_blackguard_cubes", chance = 5000000},
				{group = "mustafar_npc_junk", chance = 5000000}
			},
			lootChance = 10000000
		}
	},

	-- Primary and secondary weapon should be different types (rifle/carbine, carbine/pistol, rifle/unarmed, etc)
	-- Unarmed should be put on secondary unless the mobile doesn't use weapons, in which case "unarmed" should be put primary and "none" as secondary
	primaryWeapon = "jedi_dark",
	secondaryWeapon = "pirate_carbine",

	-- primaryAttacks and secondaryAttacks should be separate skill groups specific to the weapon type listed in primaryWeapon and secondaryWeapon
	-- Use merge() to merge groups in creatureskills.lua together. If a weapon is set to "none", set the attacks variable to empty brackets
	primaryAttacks = merge(marksmannovice,brawlernovice),
	secondaryAttacks = {},
	conversationTemplate = ""
}

CreatureTemplates:addCreatureTemplate(blackguard_wilder, "blackguard_wilder")