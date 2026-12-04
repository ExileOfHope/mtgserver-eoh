/* Copyright <SWGEmu>. See the server COPYING file for license terms. */
#ifndef CREATUREBLINDATTACKCOMMAND_H_
#define CREATUREBLINDATTACKCOMMAND_H_

#include "BlindAttackCommand.h"

class CreatureBlindAttackCommand : public BlindAttackCommand {
public:
	CreatureBlindAttackCommand(const String& name, ZoneProcessServer* server)
		: BlindAttackCommand(name, server) {
	}
};

#endif // CREATUREBLINDATTACKCOMMAND_H_
