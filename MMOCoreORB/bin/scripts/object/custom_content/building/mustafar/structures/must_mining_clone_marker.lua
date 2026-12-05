object_building_mustafar_structures_must_mining_clone_marker = object_building_mustafar_structures_shared_must_mining_clone_marker:new {
	-- NGE map icon only, at its own position (world 368.189, 225, -1331.42). It stays a cloning template so
	-- MapLocationEntry keeps its "cloningfacility" icon; with no spawn points, isValidClosestCloner skips it.
	-- The respawn point is in the Mensix Mining Facility (must_new_mining_facility.lua).
	planetMapCategory = "cloningfacility",
	facilityType = CLONER_STANDARD,
	spawningPoints = {},
	-- A cloning template cannot read the marker's static (STAT) client file, so restate what the server needs
	-- from it. Without gameObjectType (5, static object) creation fails and Core3 crashes loading the snapshot.
	gameObjectType = 5,
	objectName = "@som/som_item:must_new_mining_facility_n",
	templateType = CLONINGBUILDING,}ObjectTemplates:addTemplate(object_building_mustafar_structures_must_mining_clone_marker, "object/building/mustafar/structures/must_mining_clone_marker.iff")