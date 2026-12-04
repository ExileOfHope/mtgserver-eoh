local weapons = {
	{"ranged/carbine/ep3", "mustafar_malevolent_bowcaster", object_weapon_ranged_carbine_carbine_laser,
		object_weapon_ranged_carbine_ep3_carbine_wookiee_bowcaster_generic, "object/weapon/ranged/carbine/carbine_laser.iff"},
	{"ranged/pistol", "mustafar_malevolent_pistol", object_weapon_ranged_pistol_pistol_de_10,
		object_weapon_ranged_pistol_pistol_renegade_generic, "object/weapon/ranged/pistol/pistol_de_10.iff"},
	{"melee/special", "mustafar_malevolent_knuckler", object_weapon_melee_special_vibroknuckler,
		object_weapon_melee_special_blacksun_razor_generic, "object/weapon/melee/special/vibroknuckler.iff"},
	{"melee/sword", "mustafar_malevolent_sword", object_weapon_melee_sword_sword_blade_ryyk,
		object_weapon_melee_sword_som_sword_obsidian_generic, "object/weapon/melee/sword/sword_blade_ryyk.iff"},
	{"melee/2h_sword", "mustafar_malevolent_heavy_sword", object_weapon_melee_2h_sword_2h_sword_scythe,
		object_weapon_melee_2h_sword_som_2h_sword_massassi, "object/weapon/melee/2h_sword/2h_sword_scythe.iff"},
	{"melee/polearm", "mustafar_malevolent_lance", object_weapon_melee_polearm_polearm_vibro_axe,
		object_weapon_melee_polearm_lance_kashyyk_generic, "object/weapon/melee/polearm/polearm_vibro_axe.iff"},
}

for _, entry in ipairs(weapons) do
	local weapon = entry[3]:new {}
	-- Shared-variable readers iterate raw fields, not inherited Lua fields.
	for key, value in pairs(entry[3]) do
		if key ~= "__index" then
			weapon[key] = value
		end
	end
	weapon.clientTemplateFileName = entry[4].clientTemplateFileName
	weapon.playerRaces = entry[4].playerRaces
	weapon.combatTemplate = entry[5]
	weapon.useCount = 0
	ObjectTemplates:addTemplate(weapon, "object/weapon/" .. entry[1] .. "/" .. entry[2] .. ".iff")
end
