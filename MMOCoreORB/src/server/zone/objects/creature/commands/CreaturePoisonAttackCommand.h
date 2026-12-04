/* Copyright <SWGEmu>. See the server COPYING file for license terms. */
#ifndef CREATUREPOISONATTACKCOMMAND_H_
#define CREATUREPOISONATTACKCOMMAND_H_

#include "CreatureCombatCommand.h"

class CreaturePoisonAttackCommand : public CreatureCombatCommand {
public:
	CreaturePoisonAttackCommand(const String& name, ZoneProcessServer* server)
		: CreatureCombatCommand(name, server) {
	}
};

#endif // CREATUREPOISONATTACKCOMMAND_H_
