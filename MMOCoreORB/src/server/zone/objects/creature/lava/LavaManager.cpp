/*
 * LavaManager.cpp
 */

#include "LavaManager.h"
#include "LavaDamageTask.h"
#include "LavaRules.h"
#include "server/zone/Zone.h"
#include "server/zone/ZoneServer.h"
#include "server/zone/managers/planet/PlanetManager.h"
#include "server/zone/managers/player/PlayerManager.h"
#include "templates/params/creature/CreatureAttribute.h"
#include "terrain/manager/TerrainManager.h"

namespace {
const char* const kBurningEffect = "clienteffect/lava_player_burning.cef";
}

LavaManager::LavaManager() : Logger("LavaManager") {
	tasks.setNoDuplicateInsertPlan();
	tasks.setNullValue(nullptr);
}

LavaStep LavaManager::evaluate(CreatureObject* creature, float& resistance) {
	resistance = 0;

	if (!LavaRules::instance()->getLava().causesDamage)
		return LavaStep::Skip;

	// NGE burns players only (LAVA_DAMAGE_DESIGN.md 9): leave before any terrain lookup for NPCs, pets and vehicles.
	if (!creature->isPlayerCreature())
		return lavaStep(true, false, creature->isDead(), true, false, false, 0);

	Zone* zone = creature->getZoneUnsafe();

	if (zone == nullptr)
		return LavaStep::Stop;

	PlanetManager* planetManager = zone->getPlanetManager();
	TerrainManager* terrain = planetManager != nullptr ? planetManager->getTerrainManager() : nullptr;

	if (terrain == nullptr || !terrain->hasLava())
		return LavaStep::Skip;

	// A rider stands where the mount does and is protected by the mount's immunity. Any other parent is a cell.
	ManagedReference<SceneObject*> parent = creature->getParent().get();
	bool inCell = parent != nullptr && !parent->isCreatureObject();
	SceneObject* body = (parent != nullptr && parent->isCreatureObject()) ? parent.get() : creature;

	float x = body->getPositionX();
	float y = body->getPositionY();
	float z = body->getPositionZ();

	// The highest lava lake here: the lava sea (0 m) contains most other lakes, so the first water found is not enough.
	float lakeHeight = 0;
	bool lavaLake = terrain->getLavaLakeHeight(x, y, lakeHeight);

	float ribbonHeight = 0;
	bool onRibbon = terrain->getRibbonSurface(x, y, ribbonHeight);

	SharedObjectTemplate* objectTemplate = body->getObjectTemplate();

	if (objectTemplate != nullptr)
		resistance = LavaRules::instance()->getResistance(objectTemplate->getFullTemplateString());

	bool inLava = lavaContact(lavaLake, lakeHeight, onRibbon, ribbonHeight, z);

	return lavaStep(true, true, creature->isDead(), true, inCell, inLava, resistance);
}

void LavaManager::burn(CreatureObject* creature, float resistance) {
	const LavaWaterValues& lava = LavaRules::instance()->getLava();

	creature->playEffect(kBurningEffect, "");

	float damage = lavaTickDamage(creature->getMaxHAM(CreatureAttribute::HEALTH), lava.percent, resistance);
	int health = creature->getHAM(CreatureAttribute::HEALTH);

	// damage_kills: a player dies, never left incapacitated. The player is their own destructor, as for Core3's
	// damage over time. Only players reach here (evaluate).
	if (lava.damageKills && (damage >= health || creature->isIncapacitated())) {
		ZoneServer* zoneServer = creature->getZoneServer();
		PlayerManager* playerManager = zoneServer != nullptr ? zoneServer->getPlayerManager() : nullptr;

		if (playerManager != nullptr)
			playerManager->killPlayer(creature, creature, 0, false);

		return;
	}

	creature->inflictDamage(creature, CreatureAttribute::HEALTH, damage, true, true, false);
}

void LavaManager::update(CreatureObject* creature) {
	float resistance = 0;
	LavaStep step = evaluate(creature, resistance);

	if (step != LavaStep::Burn && burning.get() == 0)
		return;

	uint64 objectID = creature->getObjectID();

	if (step != LavaStep::Burn) {
		stop(objectID);
		return;
	}

	Reference<Task*> task;

	{
		Locker guard(&mutex);

		if (tasks.contains(objectID))
			return;

		task = new LavaDamageTask(creature);
		tasks.put(objectID, task);
		burning.increment();
	}

	task->execute();
}

void LavaManager::stop(uint64 objectID) {
	Reference<Task*> task;

	{
		Locker guard(&mutex);

		int index = tasks.find(objectID);

		if (index < 0)
			return;

		task = tasks.elementAt(index).getValue();
		tasks.remove(index);
		burning.decrement();
	}

	if (task != nullptr && task->isScheduled())
		task->cancel();
}

bool LavaManager::isCurrent(uint64 objectID, Task* task) {
	Locker guard(&mutex);

	return tasks.get(objectID) == task;
}
