-- NGE som_kenobi_treasure_hunter_corpse_mix: an ambient corpse placed by screenplays/static_spawns/mustafar_static_spawns.lua
-- (lying in the npc_dead_01 mood). Not attackable, invulnerable, no AI, no loot.
som_kenobi_treasure_hunter_corpse_mix = Creature:new {
	objectName = "",
	customName = "a dead Treasure Hunter",
	socialGroup = "mustafar_miner",
	faction = "",
	mobType = MOB_NPC,
	level = 1,
	chanceHit = 0.25,
	damageMin = 30,
	damageMax = 40,
	baseXp = 0,
	baseHAM = 100,
	baseHAMmax = 100,
	armor = 0,
	resists = {0, 0, 0, 0, 0, 0, 0, 0, -1},
	meatType = "",
	meatAmount = 0,
	hideType = "",
	hideAmount = 0,
	boneType = "",
	boneAmount = 0,
	milk = 0,
	tamingChance = 0,
	ferocity = 0,
	pvpBitmask = NONE,
	creatureBitmask = NONE,
	optionsBitmask = INVULNERABLE,
	diet = HERBIVORE,
	scale = 1,

	templates = {
		"object/mobile/dressed_nym_pirate_strong_hum_f.iff",
		"object/mobile/dressed_nym_pirate_strong_rod_m.iff",
		"object/mobile/dressed_nym_pirate_strong_nikto_m.iff",
		"object/mobile/dressed_nym_pirate_strong_hum_m.iff",
		"object/mobile/dressed_nym_pirate_strong_rod_f.iff",
		"object/mobile/dressed_nym_pirate_strong_wee_m.iff"
	},

	lootGroups = {},

	primaryWeapon = "unarmed",
	secondaryWeapon = "none",
	primaryAttacks = {},
	secondaryAttacks = {},
	conversationTemplate = ""
}

CreatureTemplates:addCreatureTemplate(som_kenobi_treasure_hunter_corpse_mix, "som_kenobi_treasure_hunter_corpse_mix")
