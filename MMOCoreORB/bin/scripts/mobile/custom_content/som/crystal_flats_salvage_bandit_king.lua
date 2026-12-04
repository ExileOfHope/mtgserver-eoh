crystal_flats_salvage_bandit_king = Creature:new {
	customName = "Boss Uruli",
	socialGroup = "must_bandit",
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
		"object/mobile/som/mustafarian_m_02.iff"
	},

	lootGroups = {
		{
			groups = {
				{group = "mustafar_bandit_king_reward", chance = 5000000},
				{group = "mustafar_bandit_king_cubes", chance = 5000000}
			},
			lootChance = 10000000
		}
	},

	-- Primary and secondary weapon should be different types (rifle/carbine, carbine/pistol, rifle/unarmed, etc)
	-- Unarmed should be put on secondary unless the mobile doesn't use weapons, in which case "unarmed" should be put primary and "none" as secondary
	primaryWeapon = "commando_ranged",
	secondaryWeapon = "pirate_unarmed",

	-- primaryAttacks and secondaryAttacks should be separate skill groups specific to the weapon type listed in primaryWeapon and secondaryWeapon
	-- Use merge() to merge groups in creatureskills.lua together. If a weapon is set to "none", set the attacks variable to empty brackets
	primaryAttacks = merge(marksmannovice),
	secondaryAttacks = {},
	conversationTemplate = ""
}

CreatureTemplates:addCreatureTemplate(crystal_flats_salvage_bandit_king, "crystal_flats_salvage_bandit_king")
