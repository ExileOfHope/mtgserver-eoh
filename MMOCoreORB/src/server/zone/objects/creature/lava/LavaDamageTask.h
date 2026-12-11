/*
 * LavaDamageTask.h
 */

#ifndef LAVADAMAGETASK_H_
#define LAVADAMAGETASK_H_

#include "engine/engine.h"
#include "server/zone/objects/creature/CreatureObject.h"
#include "server/zone/objects/creature/lava/LavaManager.h"
#include "server/zone/objects/creature/lava/LavaRules.h"

class LavaDamageTask : public Task {
	ManagedWeakReference<CreatureObject*> creature;
	uint64 objectID;

public:
	LavaDamageTask(CreatureObject* creo) : Task(), creature(creo), objectID(creo->getObjectID()) {
	}

	void run() {
		LavaManager* manager = LavaManager::instance();
		ManagedReference<CreatureObject*> strongRef = creature.get();

		if (strongRef == nullptr) {
			manager->stop(objectID);
			return;
		}

		Locker locker(strongRef);

		if (!manager->isCurrent(objectID, this))
			return;

		float resistance = 0;

		if (LavaManager::evaluate(strongRef, resistance) != LavaStep::Burn) {
			manager->stop(objectID);
			return;
		}

		LavaManager::burn(strongRef, resistance);

		if (manager->isCurrent(objectID, this))
			reschedule(LavaRules::instance()->getLava().intervalSecs * 1000);
	}
};

#endif /* LAVADAMAGETASK_H_ */
