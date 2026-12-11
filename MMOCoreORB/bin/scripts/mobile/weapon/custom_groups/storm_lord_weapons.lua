-- Storm Lord zealot's ranged secondary. NGE ai_weapons.tab force_sword_ranged holds only the ranged sword_02, but Core3
-- treats a secondary named "force_sword_ranged" as "<primary>_ranged", which the imperial_sword knives don't have.
storm_lord_sword_ranged = {
	"object/weapon/melee/sword/sword_02_ranged.iff",
}

addWeapon("storm_lord_sword_ranged", storm_lord_sword_ranged)
