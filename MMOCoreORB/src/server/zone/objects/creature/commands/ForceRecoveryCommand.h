/*
				Copyright <SWGEmu>
		See file COPYING for copying conditions. */

#ifndef FORCERECOVERYCOMMAND_H_
#define FORCERECOVERYCOMMAND_H_

#include "JediMeditationCommand.h"
#include "server/zone/objects/player/events/ForceRecoveryTask.h"

// /forceRecovery, "Force Recovery": Force Synergy IV's meditation, which triples the Force regen while it lasts.
class ForceRecoveryCommand : public JediMeditationCommand {
public:

	ForceRecoveryCommand(const String& name, ZoneProcessServer* server)
		: JediMeditationCommand(name, server) {

	}

	int doQueueCommand(CreatureObject* creature, const uint64& target, const UnicodeString& arguments) const {
		int result = checkCanMeditate(creature);

		if (result != SUCCESS)
			return result;

		startMeditation(creature, JediMeditation::FORCE_RECOVERY_TASK, new ForceRecoveryTask(creature));

		return SUCCESS;
	}

};

#endif //FORCERECOVERYCOMMAND_H_
