-- Scaled copy of the Sher Kar entrance rock; the client files are added by build_sherkar_exit_rock.py in mtg_precu_balance.tre.
object_tangible_dungeon_mustafar_shared_sherkar_exit_rock = SharedTangibleObjectTemplate:new {
	clientTemplateFileName = "object/tangible/dungeon/mustafar/shared_sherkar_exit_rock.iff"
}

ObjectTemplates:addClientTemplate(object_tangible_dungeon_mustafar_shared_sherkar_exit_rock, "object/tangible/dungeon/mustafar/shared_sherkar_exit_rock.iff")

object_tangible_dungeon_mustafar_sherkar_exit_rock = object_tangible_dungeon_mustafar_shared_sherkar_exit_rock:new {}

ObjectTemplates:addTemplate(object_tangible_dungeon_mustafar_sherkar_exit_rock, "object/tangible/dungeon/mustafar/sherkar_exit_rock.iff")
