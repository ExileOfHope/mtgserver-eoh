lislot_bloodscar = Creature:new {
	customName = "Lislot Bloodscar",
	socialGroup = "treasure_hunter",
	faction = "",
	mobType = MOB_NPC,
	level = 96,
	chanceHit = 0.95,
	damageMin = 620,
	damageMax = 950,
	baseXp = 9057,
	baseHAM = 20000,
	baseHAMmax = 25000,
	armor = 2,
	resists = {23,23,34,20,31,40,20,23,-1},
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
	scale = 1.3,
	customAiMap = "",

	templates = {
		"object/mobile/som/lislot_bloodscar.iff"
	},

	lootGroups = {
		{
			groups = {
				{group = "mustafar_lislot_cubes", chance = 10000000}
			},
			lootChance = 5000000
		},
		{
			groups = {
				{group = "mustafar_lislot_cubes", chance = 10000000}
			},
			lootChance = 5000000
		}
	},

	-- Primary and secondary weapon should be different types (rifle/carbine, carbine/pistol, rifle/unarmed, etc)
	-- Unarmed should be put on secondary unless the mobile doesn't use weapons, in which case "unarmed" should be put primary and "none" as secondary
	primaryWeapon = "pirate_pistol",
	secondaryWeapon = "pirate_pistol",

	-- primaryAttacks and secondaryAttacks should be separate skill groups specific to the weapon type listed in primaryWeapon and secondaryWeapon
	-- Use merge() to merge groups in creatureskills.lua together. If a weapon is set to "none", set the attacks variable to empty brackets
	primaryAttacks = merge(marksmannovice,brawlernovice),
	secondaryAttacks = {},
	conversationTemplate = ""
}

CreatureTemplates:addCreatureTemplate(lislot_bloodscar, "lislot_bloodscar")