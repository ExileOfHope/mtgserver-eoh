/* Copyright <SWGEmu>. See the server COPYING file for license terms. */
#ifndef CREATURECOMBATCOMMAND_H_
#define CREATURECOMBATCOMMAND_H_

#include "CombatQueueCommand.h"

class CreatureCombatCommand : public CombatQueueCommand {
public:
	CreatureCombatCommand(const String& name, ZoneProcessServer* server)
		: CombatQueueCommand(name, server) {
	}

	int doQueueCommand(CreatureObject* creature, const uint64& target, const UnicodeString& arguments) const {
		if (!checkStateMask(creature))
			return INVALIDSTATE;

		if (!checkInvalidLocomotions(creature))
			return INVALIDLOCOMOTION;

		if (!creature->isAiAgent())
			return GENERALERROR;

		return doCombatAction(creature, target, arguments);
	}
};

#endif // CREATURECOMBATCOMMAND_H_
