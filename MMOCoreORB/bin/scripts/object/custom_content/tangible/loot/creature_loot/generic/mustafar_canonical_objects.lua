local templates = {
	{"generic_antennae", object_tangible_loot_creature_loot_generic_generic_antennae},
	{"mantis_arm", object_tangible_loot_creature_loot_generic_mantis_arm},
	{"generic_eye", object_tangible_loot_creature_loot_generic_generic_eye},
	{"generic_brain", object_tangible_loot_creature_loot_generic_generic_brain},
	{"humanoid_arm_bone", object_tangible_loot_creature_loot_generic_humanoid_arm_bone},
	{"generic_stomach", object_tangible_loot_creature_loot_generic_generic_stomach},
	{"generic_hide", object_tangible_loot_creature_loot_generic_generic_hide},
	{"generic_horn", object_tangible_loot_creature_loot_generic_generic_horn},
}

for _, entry in ipairs(templates) do
	local name, original = entry[1], entry[2]
	assert(original, "Missing Mustafar creature loot template " .. name)
	ObjectTemplates:addTemplate(original:new {}, "object/tangible/loot/creature_loot/generic/" .. name .. ".iff")
end
