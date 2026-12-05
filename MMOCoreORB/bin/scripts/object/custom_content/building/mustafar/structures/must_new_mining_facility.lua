object_building_mustafar_structures_must_new_mining_facility = object_building_mustafar_structures_shared_must_new_mining_facility:new {
	-- Mustafar's only usable cloner, and still a cantina (one map category per building; Core3's clone menu
	-- also accepts "cantina" buildings with a cloning template). Players respawn in the clone-tube room
	-- small_room_01 (POB cell 11), per NGE cloning_facility_respawn.tab and the cloning_tube prop (floor 10.8).
	planetMapCategory = "cantina",
	templateType = CLONINGBUILDING,
	facilityType = CLONER_STANDARD,
	spawningPoints = {
		{ x = -120.7, z = 10.8, y = 122.1, ow = 1, ox = 0, oz = 0, oy = 0, cellid = 11 },
	},
	-- Standard city cantina (cantina_tatooine) and hospital (hospital_tatooine) skill mods.
	skillMods = {
		{"private_med_wound_mind", 20},
		{"private_buff_mind", 100},
		{"private_med_battle_fatigue", 5},
		{"private_medical_rating", 100},
		{"private_med_wound_health", 100},
		{"private_med_wound_action", 100},
		{"private_safe_logout", 1}
	},}ObjectTemplates:addTemplate(object_building_mustafar_structures_must_new_mining_facility, "object/building/mustafar/structures/must_new_mining_facility.iff")