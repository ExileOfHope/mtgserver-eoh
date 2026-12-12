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
#include "server/zone/managers/collision/CollisionManager.h"
#include "server/zone/managers/collision/IntersectionResults.h"

#include <vector>

namespace {
const char* const kBurningEffect = "clienteffect/lava_player_burning.cef";

// The solid floor nearest the creature's height: the ground or a collidable object's floor (a bridge, say), as
// findClosestWorldFloor picks it. Creatures and vehicles are never collidable, so a mount is not its rider's floor.
float closestSolidFloor(Zone* zone, SceneObject* body, float x, float y, float z, float ground) {
	IntersectionResults intersections;
	CollisionManager::getWorldFloorCollisions(x, y, zone, &intersections, body->getCloseObjects());

	std::vector<float> floors;
	floors.reserve(intersections.size());

	for (int i = 0; i < intersections.size(); ++i)
		floors.push_back(16384.f - intersections.get(i).getIntersectionDistance());

	return lavaClosestFloor(ground, z, floors);
}

bool zoneHasLava(Zone* zone) {
	PlanetManager* planetManager = zone->getPlanetManager();
	TerrainManager* terrain = planetManager != nullptr ? planetManager->getTerrainManager() : nullptr;

	return terrain != nullptr && terrain->hasLava();
}
}

LavaManager::LavaManager() : Logger("LavaManager") {
	tasks.setNoDuplicateInsertPlan();
	tasks.setNullValue(nullptr);
}

bool LavaManager::isInLava(CreatureObject* creature) {
	Zone* zone = creature->getZoneUnsafe();

	if (zone == nullptr || !zoneHasLava(zone))
		return false;

	// A rider stands where the mount does. Any other parent is a cell.
	ManagedReference<SceneObject*> parent = creature->getParent().get();

	if (parent != nullptr && !parent->isCreatureObject())
		return false;

	SceneObject* body = parent != nullptr ? parent.get() : creature;

	float x = body->getPositionX();
	float y = body->getPositionY();
	float z = body->getPositionZ();

	float surface = 0;
	int waterType = 0;
	bool lavaHere = zone->getPlanetManager()->getTerrainManager()->getWaterHeightAndType(x, y, surface, waterType) && waterType == kLavaWaterType;

	// NGE's test: the lava must lie above the ground. Above the surface the creature is in the lava unless a solid
	// floor holds it there; only then is the collision query run.
	float ground = zone->getHeight(x, y);
	float floorHeight = ground;

	if (lavaNeedsFloorCheck(lavaHere, surface, ground, z))
		floorHeight = closestSolidFloor(zone, body, x, y, z, ground);

	return lavaContact(lavaHere, surface, ground, z, floorHeight);
}

LavaStep LavaManager::evaluate(CreatureObject* creature, float& resistance) {
	resistance = 0;

	if (!LavaRules::instance()->getLava().causesDamage)
		return LavaStep::Skip;

	// NGE burns players only: leave before any terrain lookup for NPCs, pets and vehicles.
	if (!creature->isPlayerCreature())
		return lavaStep(true, false, creature->isDead(), true, false, false, 0);

	Zone* zone = creature->getZoneUnsafe();

	if (zone == nullptr)
		return LavaStep::Stop;

	if (!zoneHasLava(zone))
		return LavaStep::Skip;

	// A rider is protected by the mount's immunity. Any other parent is a cell.
	ManagedReference<SceneObject*> parent = creature->getParent().get();
	bool inCell = parent != nullptr && !parent->isCreatureObject();
	SceneObject* body = (parent != nullptr && parent->isCreatureObject()) ? parent.get() : creature;
	SharedObjectTemplate* objectTemplate = body->getObjectTemplate();

	if (objectTemplate != nullptr)
		resistance = LavaRules::instance()->getResistance(objectTemplate->getFullTemplateString());

	bool inLava = isInLava(creature);

	return lavaStep(true, true, creature->isDead(), true, inCell, inLava, resistance);
}

void LavaManager::burn(CreatureObject* creature, float resistance) {
	const LavaWaterValues& lava = LavaRules::instance()->getLava();

	// NGE's client never shows the burning effect on a rider; the rider still takes the damage.
	ManagedReference<SceneObject*> parent = creature->getParent().get();

	if (lavaBurningEffect(parent != nullptr && parent->isCreatureObject()))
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
