/*
				Copyright <SWGEmu>
		See file COPYING for copying conditions. */

#ifndef FORCERECOVERYTASK_H_
#define FORCERECOVERYTASK_H_

#include "engine/engine.h"
#include "server/zone/objects/creature/CreatureObject.h"
#include "server/zone/objects/player/events/JediMeditation.h"

// Force Recovery's meditation. It only keeps its pending task alive while the player meditates;
// PlayerObject::doForceRegen triples the Force regen while that task is there.
class ForceRecoveryTask : public Task {
	ManagedReference<CreatureObject*> player;

public:
	ForceRecoveryTask(CreatureObject* pl) {
		player = pl;
	}

	void run() {
		Locker playerLocker(player);

		try {
			if (!player->isMeditating())
				return;

			Reference<Task*> recoveryTask = player->getPendingTask(JediMeditation::FORCE_RECOVERY_TASK);

			if (recoveryTask != nullptr)
				recoveryTask->reschedule(5000);

		} catch (Exception& e) {
			player->error("unreported exception caught in ForceRecoveryTask::run");
		}
	}

};

#endif /* FORCERECOVERYTASK_H_ */
