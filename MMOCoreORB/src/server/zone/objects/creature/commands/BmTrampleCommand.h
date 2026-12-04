/* Copyright <SWGEmu>. See the server COPYING file for license terms. */
#ifndef BMTRAMPLECOMMAND_H_
#define BMTRAMPLECOMMAND_H_

#include "CreatureAreaAttackCommand.h"
#include "server/zone/objects/creature/buffs/Buff.h"
#include "server/zone/objects/creature/buffs/BuffType.h"

class BmTrampleCommand : public CreatureAreaAttackCommand {
public:
	BmTrampleCommand(const String& name, ZoneProcessServer* server)
		: CreatureAreaAttackCommand(name, server) {
	}

	int doQueueCommand(CreatureObject* creature, const uint64& target, const UnicodeString& arguments) const override {
		if (!checkStateMask(creature))
			return INVALIDSTATE;

		if (!checkInvalidLocomotions(creature))
			return INVALIDLOCOMOTION;

		if (!creature->isAiAgent())
			return GENERALERROR;

		ManagedReference<SceneObject*> targetObject = server->getZoneServer()->getObject(target);

		if (targetObject == nullptr || !targetObject->isTangibleObject() || targetObject == creature)
			return INVALIDTARGET;

		float targetRange = creature->getWorldPosition().distanceTo(targetObject->getWorldPosition())
				- creature->getTemplateRadius() - targetObject->getTemplateRadius();

		if (targetRange < 5.f)
			return TOOCLOSE;

		int result = doCombatAction(creature, target, arguments);

		if (result != SUCCESS)
			return result;

		constexpr uint32 speedBoostCRC = STRING_HASHCODE("bm_trample_speed_boost");
		ManagedReference<Buff*> speedBoost = new Buff(creature, speedBoostCRC, 3, BuffType::OTHER);
		Locker locker(speedBoost);
		creature->addBuff(speedBoost);

		return SUCCESS;
	}
};

#endif // BMTRAMPLECOMMAND_H_
