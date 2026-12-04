/* Copyright <SWGEmu>. See the server COPYING file for license terms. */
#ifndef CREATUREDIZZYATTACKCOMMAND_H_
#define CREATUREDIZZYATTACKCOMMAND_H_

#include "DizzyAttackCommand.h"

class CreatureDizzyAttackCommand : public DizzyAttackCommand {
public:
	CreatureDizzyAttackCommand(const String& name, ZoneProcessServer* server)
		: DizzyAttackCommand(name, server) {
	}
};

#endif // CREATUREDIZZYATTACKCOMMAND_H_
