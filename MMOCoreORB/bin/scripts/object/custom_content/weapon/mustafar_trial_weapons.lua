local weapons = {
	{"ranged/carbine", "mustafar_foreman_carbine", object_weapon_ranged_carbine_carbine_cdef,
		object_weapon_ranged_carbine_som_carbine_republic_sfor_generic, "object/weapon/ranged/carbine/carbine_cdef.iff"},
	{"ranged/rifle", "mustafar_doom_dp23", object_weapon_ranged_rifle_rifle_dlt20a,
		object_weapon_ranged_rifle_som_rifle_dp23_generic, "object/weapon/ranged/rifle/rifle_dlt20a.iff"},
	{"ranged/pistol", "mustafar_engineer_pistol", object_weapon_ranged_pistol_pistol_de_10,
		object_weapon_ranged_pistol_pistol_kyd21_generic, "object/weapon/ranged/pistol/pistol_de_10.iff"},
}

for _, entry in ipairs(weapons) do
	local weapon = entry[3]:new {}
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
