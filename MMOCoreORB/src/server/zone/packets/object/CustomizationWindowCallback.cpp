/*
				Copyright <SWGEmu>
		See file COPYING for copying conditions. */

#include "CustomizationWindowCallback.h"

#include "server/zone/managers/director/DirectorManager.h"
#include "server/zone/objects/creature/CreatureObject.h"

void CustomizationWindowCallback::run() {
	ManagedReference<CreatureObject*> player = client->getPlayer();

	if (player == nullptr)
		return;

	Lua* lua = DirectorManager::instance()->getLuaInstance();

	LuaFunction windowAnswered(lua->getLuaState(), "ArmorColorKitMenuComponent", "windowAnswered", 0);
	windowAnswered << player.get();
	windowAnswered << itemID;
	windowAnswered << text;

	windowAnswered.callFunction();
}
