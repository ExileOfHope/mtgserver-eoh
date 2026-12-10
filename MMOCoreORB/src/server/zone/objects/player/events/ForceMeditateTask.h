/*
 				Copyright <SWGEmu>
		See file COPYING for copying conditions. */


#ifndef FORCEMEDITATETASK_H_
#define FORCEMEDITATETASK_H_

#include "engine/engine.h"
#include "server/zone/objects/creature/CreatureObject.h"
#include "server/zone/objects/creature/buffs/Buff.h"
#include "server/zone/objects/player/events/MeditativeDiscipline.h"
#include "templates/params/creature/CreatureAttribute.h"

class ForceMeditateTask: public Task {
	ManagedReference<CreatureObject*> player;
	String moodString;
	int meditativeTicks = 0;

public:
	ForceMeditateTask(CreatureObject* pl) {
		player = pl;
	}

	void setMoodString(const String& ms) {
		moodString = ms;
	}

	String getMoodString() {
		return moodString;
	}

	void run() {
		Locker playerLocker(player);

		try {
			Reference<ForceMeditateTask*> fmeditateTask = player->getPendingTask("forcemeditate").castTo<ForceMeditateTask*>();

			if (!player->isMeditating())
				return;

			if (player->hasSkill("force_trial_meditative_discipline") && meditativeDisciplineShouldApply(meditativeTicks))
				applyMeditativeBuff(meditativeBuffDef(pickMeditativeBuff(System::random(2))));

			if (fmeditateTask != nullptr)
				fmeditateTask->reschedule(5000);

		} catch (Exception& e) {
			player->error("unreported exception caught in ForceMeditateTask::activate");
		}
	}

	// One of the three Meditative Discipline visions: it clears the other two (Buff replacement handles its own CRC)
	// and plays its NGE particle.
	void applyMeditativeBuff(const MeditativeBuffDef& def) {
		clearOtherMeditativeBuffs(*player.get(), def.crc);

		ManagedReference<Buff*> buff = new Buff(player, def.crc, def.durationSeconds, BuffType::SKILL);

		Locker buffLocker(buff);

		for (const auto& mod : def.skillMods)
			buff->setSkillModifier(mod.first, mod.second);

		if (def.strength != 0)
			buff->setAttributeModifier(CreatureAttribute::STRENGTH, def.strength);

		player->addBuff(buff);
		player->playEffect(def.clientEffect, "");
		player->sendSystemMessage("Your meditation brings a " + def.name + ".");
	}

};

#endif /* FORCEMEDITATETASK_H_ */
