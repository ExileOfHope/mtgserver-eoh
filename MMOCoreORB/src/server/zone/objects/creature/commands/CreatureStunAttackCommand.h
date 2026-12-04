/* Copyright <SWGEmu>. See the server COPYING file for license terms. */
#ifndef CREATURESTUNATTACKCOMMAND_H_
#define CREATURESTUNATTACKCOMMAND_H_

#include "StunAttackCommand.h"

class CreatureStunAttackCommand : public StunAttackCommand {
public:
	CreatureStunAttackCommand(const String& name, ZoneProcessServer* server)
		: StunAttackCommand(name, server) {
	}
};

#endif // CREATURESTUNATTACKCOMMAND_H_
