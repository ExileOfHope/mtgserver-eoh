/* Copyright <SWGEmu>. See the server COPYING file for license terms. */
#ifndef CREATURESNAREATTACKCOMMAND_H_
#define CREATURESNAREATTACKCOMMAND_H_

#include "CreatureCombatCommand.h"
#include "server/zone/objects/creature/buffs/CreatureSnareBuff.h"

class CreatureSnareAttackCommand : public CreatureCombatCommand {
public:
	CreatureSnareAttackCommand(const String& name, ZoneProcessServer* server)
		: CreatureCombatCommand(name, server) {
	}

	void onSuccessfulHit(CreatureObject* attacker, CreatureObject* defender) const override {
		if (defender->isInvulnerable() || defender->isSnared()
				|| (defender->isPlayerCreature() && defender->isRidingMount())
				|| defender->hasBuff(Long::hashCode(CreatureState::IMMOBILIZED))
				|| !defender->checkCooldownRecovery("creatureSnareAttackRecovery"))
			return;

		Reference<CreatureSnareBuff*> snare = new CreatureSnareBuff(defender);
		Locker locker(snare);
		defender->addBuff(snare);
	}
};

#endif // CREATURESNAREATTACKCOMMAND_H_
