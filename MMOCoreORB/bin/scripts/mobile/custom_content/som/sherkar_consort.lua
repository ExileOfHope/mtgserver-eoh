-- Malfosa, NGE som_sherkar_consort: Sher Kar's consort, an overworld spawn (spawner malfosa), not part of the Sher Kar
-- fight. Name, appearance, scale, hue, harvests and social group from NGE (level 80 BOSS, 225,000 health against Sher
-- Kar's 885,000; root, snare, stun and mez immune, which templates cannot carry). Level, HAM, damage, chanceHit, armor,
-- resists and baseXp are Combat Balancing's (2026-12-11, anchored to the ORF ancient overworld bosses; Template
-- Updates/Mobiles.md, "Malfosa, overworld boss"), not the Sher Kar fight's adds, which are calibrated per fight.
-- NGE loot (cube_loot_3r) follows with the loot work.
sherkar_consort = Creature:new {
	customName = "Malfosa",
	socialGroup = "sherkar",
	faction = "",
	mobType = MOB_CARNIVORE,
	level = 165,
	chanceHit = 6.0,
	damageMin = 895,
	damageMax = 1510,
	baseXp = 15650,
	baseHAM = 112000,
	baseHAMmax = 136000,
	armor = 2,
	resists = {149,149,149,149,149,149,149,149,-1},
	meatType = "meat_insect",
	meatAmount = 19,
	hideType = "hide_scaley",
	hideAmount = 33,
	boneType = "",
	boneAmount = 0,
	milk = 0,
	tamingChance = 0,
	ferocity = 0,
	pvpBitmask = AGGRESSIVE + ATTACKABLE + ENEMY,
	creatureBitmask = PACK + KILLER,
	optionsBitmask = AIENABLED,
	diet = CARNIVORE,
	scale = 0.65,
	hues = {3},
	customAiMap = "",

	templates = {
		"object/mobile/som/sher_kar.iff"
	},

	lootGroups = {
	},

	-- Primary and secondary weapon should be different types (rifle/carbine, carbine/pistol, rifle/unarmed, etc)
	-- Unarmed should be put on secondary unless the mobile doesn't use weapons, in which case "unarmed" should be put primary and "none" as secondary
	primaryWeapon = "unarmed",
	secondaryWeapon = "none",

	-- primaryAttacks and secondaryAttacks should be separate skill groups specific to the weapon type listed in primaryWeapon and secondaryWeapon
	-- Use merge() to merge groups in creatureskills.lua together. If a weapon is set to "none", set the attacks variable to empty brackets
	primaryAttacks = { {"creaturemeleeattack",""}, {"creaturepoisonattack",""}, {"creatureintimidationattack",""}, {"creaturestunattack",""} },
	secondaryAttacks = {},
	conversationTemplate = ""
}

CreatureTemplates:addCreatureTemplate(sherkar_consort, "sherkar_consort")
