-- The client shared_droid_factory_exterior_door.iff is a tangible (STOT); the building template registered for it cannot be spawned dynamically.
object_tangible_dungeon_mustafar_shared_droid_factory_hall_door = SharedTangibleObjectTemplate:new {
	clientTemplateFileName = "object/building/mustafar/structures/shared_droid_factory_exterior_door.iff"
}

object_tangible_dungeon_mustafar_droid_factory_hall_door = object_tangible_dungeon_mustafar_shared_droid_factory_hall_door:new {}

ObjectTemplates:addTemplate(object_tangible_dungeon_mustafar_droid_factory_hall_door, "object/tangible/dungeon/mustafar/droid_factory_hall_door.iff")
