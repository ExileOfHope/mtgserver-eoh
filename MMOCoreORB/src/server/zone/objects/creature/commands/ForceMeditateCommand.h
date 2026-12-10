/*
				Copyright <SWGEmu>
		See file COPYING for copying conditions. */

#ifndef FORCEMEDITATECOMMAND_H_
#define FORCEMEDITATECOMMAND_H_

#include "JediMeditationCommand.h"
#include "server/zone/objects/player/events/ForceMeditateTask.h"

// /forceMeditate: the Meditative Discipline trial reward's vision meditation, sitting on the ground only.
class ForceMeditateCommand : public JediMeditationCommand {
public:

	ForceMeditateCommand(const String& name, ZoneProcessServer* server)
	: JediMeditationCommand(name, server) {

	}

	int doQueueCommand(CreatureObject* creature, const uint64& target, const UnicodeString& arguments) const {
		int result = checkCanMeditate(creature);

		if (result != SUCCESS)
			return result;

		if (!JediMeditation::canStartForceMeditate(creature->isSitting(), creature->hasState(CreatureState::SITTINGONCHAIR))) {
			creature->sendSystemMessage(JediMeditation::NOT_SITTING_MESSAGE);
			return GENERALERROR;
		}

		startMeditation(creature, JediMeditation::FORCE_MEDITATE_TASK, new ForceMeditateTask(creature));

		return SUCCESS;

	}

};

#endif //FORCEMEDITATECOMMAND_H_
