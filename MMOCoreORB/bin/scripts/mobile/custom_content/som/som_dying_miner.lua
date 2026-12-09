-- NGE som_dying_miner: an ambient corpse placed by screenplays/static_spawns/mustafar_static_spawns.lua
-- (lying in the npc_dead_01 mood). Not attackable, invulnerable, no AI, no loot.
som_dying_miner = Creature:new {
	objectName = "",
	customName = "a dying miner",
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
		"object/mobile/som/mustafarian_m_01.iff"
	},

	lootGroups = {},

	primaryWeapon = "unarmed",
	secondaryWeapon = "none",
	primaryAttacks = {},
	secondaryAttacks = {},
	conversationTemplate = ""
}

CreatureTemplates:addCreatureTemplate(som_dying_miner, "som_dying_miner")
