/*
				Copyright <SWGEmu>
		See file COPYING for copying conditions. */

#ifndef JEDIMEDITATIONCOMMAND_H_
#define JEDIMEDITATIONCOMMAND_H_

#include "QueueCommand.h"
#include "server/zone/objects/creature/CreatureObject.h"
#include "server/zone/ZoneServer.h"
#include "server/zone/managers/player/PlayerManager.h"

// What the two Jedi meditations share: /forceMeditate (the Meditative Discipline visions) and /forceRecovery
// (Force Synergy IV's triple Force regen) make the same checks, with the same messages, and start the same way;
// each keeps its own pending task (see JediMeditation.h).
class JediMeditationCommand : public QueueCommand {
public:

	JediMeditationCommand(const String& name, ZoneProcessServer* server)
		: QueueCommand(name, server) {

	}

	int checkCanMeditate(CreatureObject* creature) const {
		if (!checkStateMask(creature))
			return INVALIDSTATE;

		if (!checkInvalidLocomotions(creature))
			return INVALIDLOCOMOTION;

		if (!creature->isPlayerCreature())
			return GENERALERROR;

		if (isWearingArmor(creature))
			return NOJEDIARMOR;

		if (creature->isInCombat()) {
			creature->sendSystemMessage("@jedi_spam:not_while_in_combat");
			return GENERALERROR;
		}

		if (creature->isMeditating()) {
			creature->sendSystemMessage("@jedi_spam:already_in_meditative_state");
			return GENERALERROR;
		}

		return SUCCESS;
	}

	void startMeditation(CreatureObject* creature, const char* taskName, Task* task) const {
		Reference<Task*> meditationTask = task;

		creature->playEffect("clienteffect/pl_force_meditate_self.cef", "");
		creature->sendSystemMessage("@teraskasi:med_begin");

		creature->addPendingTask(taskName, meditationTask, 3500);

		creature->setMeditateState();

		PlayerManager* playerManager = server->getZoneServer()->getPlayerManager();
		creature->registerObserver(ObserverEventType::POSTURECHANGED, playerManager);
	}

};

#endif //JEDIMEDITATIONCOMMAND_H_
