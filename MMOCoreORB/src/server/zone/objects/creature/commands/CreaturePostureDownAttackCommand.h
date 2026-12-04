/* Copyright <SWGEmu>. See the server COPYING file for license terms. */
#ifndef CREATUREPOSTUREDOWNATTACKCOMMAND_H_
#define CREATUREPOSTUREDOWNATTACKCOMMAND_H_

#include "PostureDownAttackCommand.h"

class CreaturePostureDownAttackCommand : public PostureDownAttackCommand {
public:
	CreaturePostureDownAttackCommand(const String& name, ZoneProcessServer* server)
		: PostureDownAttackCommand(name, server) {
	}
};

#endif // CREATUREPOSTUREDOWNATTACKCOMMAND_H_
