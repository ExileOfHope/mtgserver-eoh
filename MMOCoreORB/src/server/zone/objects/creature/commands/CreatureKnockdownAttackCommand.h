/* Copyright <SWGEmu>. See the server COPYING file for license terms. */
#ifndef CREATUREKNOCKDOWNATTACKCOMMAND_H_
#define CREATUREKNOCKDOWNATTACKCOMMAND_H_

#include "KnockdownAttackCommand.h"

class CreatureKnockdownAttackCommand : public KnockdownAttackCommand {
public:
	CreatureKnockdownAttackCommand(const String& name, ZoneProcessServer* server)
		: KnockdownAttackCommand(name, server) {
	}
};

#endif // CREATUREKNOCKDOWNATTACKCOMMAND_H_
