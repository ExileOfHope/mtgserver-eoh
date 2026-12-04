local function registerCanonical(suffix)
	local templateName = "object_tangible_loot_mustafar_cube_loot_cube_loot_" .. suffix
	local original = assert(_G[templateName], "Missing Mustafar cube template " .. templateName)
	local canonical = original:new {}
	ObjectTemplates:addTemplate(canonical, "object/tangible/loot/mustafar/cube_loot/cube_loot_" .. suffix .. ".iff")
end

for _, range in ipairs({{"0", "c"}, {"1", "y"}, {"2", "t"}, {"3", "r"}}) do
	for letter = string.byte("a"), string.byte(range[2]) do
		registerCanonical(range[1] .. string.char(letter))
	end
end

for _, suffix in ipairs({"imp1", "imp2", "imp3", "reb1", "reb2", "reb3"}) do
	registerCanonical(suffix)
end
