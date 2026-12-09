-- NGE som_reporter_talper: an ambient corpse placed by screenplays/static_spawns/mustafar_static_spawns.lua
-- (lying in the npc_dead_01 mood). Not attackable, invulnerable, no AI, no loot.
som_reporter_talper = Creature:new {
	objectName = "",
	customName = "Talper",
	socialGroup = "commoner",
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
		"object/mobile/som/reporter_talper.iff"
	},

	lootGroups = {},

	primaryWeapon = "unarmed",
	secondaryWeapon = "none",
	primaryAttacks = {},
	secondaryAttacks = {},
	conversationTemplate = ""
}

CreatureTemplates:addCreatureTemplate(som_reporter_talper, "som_reporter_talper")
