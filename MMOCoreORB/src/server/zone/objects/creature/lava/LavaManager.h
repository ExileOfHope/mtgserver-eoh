/*
 * LavaManager.h
 *
 * Mustafar lava burning: one repeating task per creature in lava.
 * update() runs on every position update; the task deals NGE's damage each interval and plays the burning effect.
 */

#ifndef LAVAMANAGER_H_
#define LAVAMANAGER_H_

#include "engine/engine.h"
#include "server/zone/objects/creature/lava/LavaDamage.h"

namespace server {
namespace zone {
namespace objects {
namespace creature {
class CreatureObject;
}
}
}
}

using namespace server::zone::objects::creature;

class LavaManager : public Singleton<LavaManager>, public Logger, public Object {
	Mutex mutex;
	VectorMap<uint64, Reference<Task*> > tasks;  // LavaDamageTask, one per burning creature
	AtomicInteger burning;

public:
	LavaManager();

	// Start the creature's task on entering lava, stop it the moment it is no longer burning.
	void update(CreatureObject* creature);

	void stop(uint64 objectID);

	// Whether this task is still the creature's current one (a stopped task must not reschedule).
	bool isCurrent(uint64 objectID, Task* task);

	// Whether the creature, or its mount, is in lava: lava over the ground, and not on a solid floor above the lava
	// (a bridge, say). False in a cell and out of a zone.
	static bool isInLava(CreatureObject* creature);

	// Where the creature stands now. resistance: the immunity that applies (a rider's mount's).
	static LavaStep evaluate(CreatureObject* creature, float& resistance);

	// One tick: the burning effect and NGE's damage. The creature is locked.
	static void burn(CreatureObject* creature, float resistance);
};

#endif /* LAVAMANAGER_H_ */
