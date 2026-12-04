/* Copyright <SWGEmu>. See the server COPYING file for license terms. */
#ifndef CREATUREINTIMIDATIONATTACKCOMMAND_H_
#define CREATUREINTIMIDATIONATTACKCOMMAND_H_

#include "IntimidationAttackCommand.h"

class CreatureIntimidationAttackCommand : public IntimidationAttackCommand {
public:
	CreatureIntimidationAttackCommand(const String& name, ZoneProcessServer* server)
		: IntimidationAttackCommand(name, server) {
	}
};

#endif // CREATUREINTIMIDATIONATTACKCOMMAND_H_
