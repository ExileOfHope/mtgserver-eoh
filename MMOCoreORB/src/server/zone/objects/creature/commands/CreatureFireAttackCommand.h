/* Copyright <SWGEmu>. See the server COPYING file for license terms. */
#ifndef CREATUREFIREATTACKCOMMAND_H_
#define CREATUREFIREATTACKCOMMAND_H_

#include "CreatureCombatCommand.h"

class CreatureFireAttackCommand : public CreatureCombatCommand {
public:
	CreatureFireAttackCommand(const String& name, ZoneProcessServer* server)
		: CreatureCombatCommand(name, server) {
	}
};

#endif // CREATUREFIREATTACKCOMMAND_H_
