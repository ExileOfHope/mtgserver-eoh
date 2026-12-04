local templates = {
	{"small_motor_generic", object_tangible_loot_npc_loot_small_motor_generic},
	{"elect_power_unit_generic", object_tangible_loot_npc_loot_elect_power_unit_generic},
	{"software_module_generic", object_tangible_loot_npc_loot_software_module_generic},
	{"shield_module_generic", object_tangible_loot_npc_loot_shield_module_generic},
	{"serum_vial_generic", object_tangible_loot_npc_loot_serum_vial_generic},
	{"installation_repair_device_generic", object_tangible_loot_npc_loot_installation_repair_device_generic},
	{"jewelry_ear_s12", object_tangible_loot_npc_loot_jewelry_ear_s12},
	{"clamp_generic", object_tangible_loot_npc_loot_clamp_generic},
	{"rock_generic", object_tangible_loot_npc_loot_rock_generic},
}

for _, entry in ipairs(templates) do
	local name, original = entry[1], entry[2]
	assert(original, "Missing Mustafar loot template " .. name)
	ObjectTemplates:addTemplate(original:new {}, "object/tangible/loot/npc_loot/" .. name .. ".iff")
end
