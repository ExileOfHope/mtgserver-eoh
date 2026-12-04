local weapons = {
	"droid_cww8",
	"droid_cww8_01",
	"droid_hk77_boss",
	"droid_union_sentry_01",
	"droid_union_sentry_02",
}

for _, name in ipairs(weapons) do
	local path = "object/weapon/ranged/droid/"
	local clientPath = path .. "shared_" .. name .. ".iff"
	local shared = SharedWeaponObjectTemplate:new {
		clientTemplateFileName = clientPath,
	}
	ObjectTemplates:addClientTemplate(shared, clientPath)

	local weapon = object_weapon_ranged_droid_droid_probot_ranged:new {
		clientTemplateFileName = clientPath,
	}
	ObjectTemplates:addTemplate(weapon, path .. name .. ".iff")
end
