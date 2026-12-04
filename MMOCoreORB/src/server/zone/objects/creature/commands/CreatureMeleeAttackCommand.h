/* Copyright <SWGEmu>. See the server COPYING file for license terms. */
#ifndef CREATUREMELEEATTACKCOMMAND_H_
#define CREATUREMELEEATTACKCOMMAND_H_

#include "CreatureCombatCommand.h"

class CreatureMeleeAttackCommand : public CreatureCombatCommand {
public:
	CreatureMeleeAttackCommand(const String& name, ZoneProcessServer* server)
		: CreatureCombatCommand(name, server) {
	}

	int doQueueCommand(CreatureObject* creature, const uint64& target, const UnicodeString& arguments) const {
		if (!checkStateMask(creature))
			return INVALIDSTATE;

		if (!checkInvalidLocomotions(creature))
			return INVALIDLOCOMOTION;

		if (!creature->isAiAgent())
			return GENERALERROR;

		ManagedReference<WeaponObject*> weapon = creature->getWeapon();

		if (weapon == nullptr || !weapon->isMeleeWeapon())
			return INVALIDWEAPON;

		return doCombatAction(creature, target, arguments);
	}
};

#endif // CREATUREMELEEATTACKCOMMAND_H_
