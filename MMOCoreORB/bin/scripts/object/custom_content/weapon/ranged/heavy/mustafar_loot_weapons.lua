local weapons = {
	{"som_republic_flamer_generic", object_weapon_ranged_rifle_rifle_flame_thrower, "bolt", 21, "object/weapon/ranged/rifle/rifle_flame_thrower.iff", 0},
	{"som_lava_cannon_generic", object_weapon_ranged_rifle_rifle_flame_thrower, "bolt", 21, "object/weapon/ranged/rifle/rifle_flame_thrower.iff", 10},
	{"heavy_acid_beam_static", object_weapon_ranged_rifle_rifle_acid_beam, "bolt", 39, "object/weapon/ranged/rifle/rifle_acid_beam.iff", 10},
}

for _, entry in ipairs(weapons) do
	local weapon = entry[2]:new {}
	-- Shared-variable readers iterate raw fields, not inherited Lua fields.
	for key, value in pairs(entry[2]) do
		if key ~= "__index" then
			weapon[key] = value
		end
	end
	weapon.clientTemplateFileName = "object/weapon/ranged/heavy/shared_" .. entry[1] .. ".iff"
	weapon.weaponEffect = entry[3]
	weapon.weaponEffectIndex = entry[4]
	weapon.combatTemplate = entry[5]
	weapon.area = entry[6]
	weapon.gameObjectType = 0x20006 -- Equipped special-heavy weapon, not a consumable heavy weapon.
	weapon.useCount = 0
	ObjectTemplates:addTemplate(weapon, "object/weapon/ranged/heavy/" .. entry[1] .. ".iff")
end
