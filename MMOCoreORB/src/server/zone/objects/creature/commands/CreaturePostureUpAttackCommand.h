/* Copyright <SWGEmu>. See the server COPYING file for license terms. */
#ifndef CREATUREPOSTUREUPATTACKCOMMAND_H_
#define CREATUREPOSTUREUPATTACKCOMMAND_H_

#include "PostureUpAttackCommand.h"

class CreaturePostureUpAttackCommand : public PostureUpAttackCommand {
public:
	CreaturePostureUpAttackCommand(const String& name, ZoneProcessServer* server)
		: PostureUpAttackCommand(name, server) {
	}
};

#endif // CREATUREPOSTUREUPATTACKCOMMAND_H_
