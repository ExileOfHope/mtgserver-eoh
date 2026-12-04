must_salvage_bandit_01 = Creature:new {
	customName = "Salvage Bandit",
	socialGroup = "townsperson",
	faction = "",
	mobType = MOB_NPC,
	level = 76,
	chanceHit = 0.75,
	damageMin = 520,
	damageMax = 750,
	baseXp = 7207,
	baseHAM = 12000,
	baseHAMmax = 15000,
	armor = 1,
	resists = {19,19,27,13,24,32,13,16,-1},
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
		"object/mobile/som/must_salvage_bandit_01.iff"
	},

	lootGroups = {
		{
			groups = {
				{group = "mustafar_npc_junk", chance = 10000000}
			},
			lootChance = 10000000
		}
	},

	-- Primary and secondary weapon should be different types (rifle/carbine, carbine/pistol, rifle/unarmed, etc)
	-- Unarmed should be put on secondary unless the mobile doesn't use weapons, in which case "unarmed" should be put primary and "none" as secondary
	primaryWeapon = "pirate_carbine",
	secondaryWeapon = "none",

	-- primaryAttacks and secondaryAttacks should be separate skill groups specific to the weapon type listed in primaryWeapon and secondaryWeapon
	-- Use merge() to merge groups in creatureskills.lua together. If a weapon is set to "none", set the attacks variable to empty brackets
	primaryAttacks = merge(marksmannovice),
	secondaryAttacks = {},
	conversationTemplate = ""
}

CreatureTemplates:addCreatureTemplate(must_salvage_bandit_01, "must_salvage_bandit_01")

crystal_flats_salvage_bandit_thug = deepcopy(must_salvage_bandit_01)
crystal_flats_salvage_bandit_thug.secondaryWeapon = "pirate_unarmed"
crystal_flats_salvage_bandit_thug.lootGroups = {
	{
		groups = {
			{group = "mustafar_mustafarian_bandit_cubes", chance = 5000000},
			{group = "mustafar_npc_junk", chance = 5000000}
		},
		lootChance = 10000000
	}
}

CreatureTemplates:addCreatureTemplate(crystal_flats_salvage_bandit_thug, "crystal_flats_salvage_bandit_thug")