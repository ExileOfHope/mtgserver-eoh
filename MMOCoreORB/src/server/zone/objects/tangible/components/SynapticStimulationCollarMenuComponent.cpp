#include "SynapticStimulationCollarMenuComponent.h"
#include "server/zone/objects/creature/CreatureObject.h"
#include "server/zone/objects/creature/buffs/Buff.h"
#include "server/zone/objects/player/PlayerObject.h"
#include "server/zone/packets/object/ObjectMenuResponse.h"
#include <cerrno>
#include <cstdlib>

void SynapticStimulationCollarMenuComponent::fillObjectMenuResponse(SceneObject* sceneObject, ObjectMenuResponse* menuResponse, CreatureObject* player) const {
	TangibleObjectMenuComponent::fillObjectMenuResponse(sceneObject, menuResponse, player);
	if (sceneObject->isASubChildOf(player))
		menuResponse->addRadialMenuItem(20, 3, "Activate Knockdown Immunity");
}

int SynapticStimulationCollarMenuComponent::handleObjectMenuSelect(SceneObject* sceneObject, CreatureObject* player, byte selectedID) const {
	if (selectedID != 20)
		return TangibleObjectMenuComponent::handleObjectMenuSelect(sceneObject, player, selectedID);

	if (!sceneObject->isASubChildOf(player)) {
		player->sendSystemMessage("You must carry the Synaptic Stimulation Collar to activate it.");
		return 1;
	}
	if (player->isDead() || player->isIncapacitated() || player->isKnockedDown()) {
		player->sendSystemMessage("You cannot activate the Synaptic Stimulation Collar while incapacitated or knocked down.");
		return 1;
	}
	ManagedReference<PlayerObject*> ghost = player->getPlayerObject();
	if (ghost == nullptr) {
		error("Synaptic Stimulation Collar activation requires a PlayerObject.");
		player->sendSystemMessage("The Synaptic Stimulation Collar could not be activated.");
		return 1;
	}

	Locker ghostLocker(ghost, player);
	const uint32 buffCRC = STRING_HASHCODE("towMafosaMezImmune");
	const uint64 now = Time().getMiliTime();
	const String storedReuse = ghost->getScreenPlayData("synaptic_stimulation_collar", "next_use");
	if (!storedReuse.isEmpty()) {
		char* end = nullptr;
		errno = 0;
		const uint64 nextUse = std::strtoull(storedReuse.toCharArray(), &end, 10);
		if (errno == ERANGE || end == storedReuse.toCharArray() || *end != '\0' || storedReuse.charAt(0) == '-') {
			error("Invalid persisted Synaptic Stimulation Collar reuse time for player " + String::valueOf(player->getObjectID()));
			player->sendSystemMessage("The collar's reuse timer could not be read. Please contact an administrator.");
			return 1;
		}
		if (nextUse > now) {
			player->sendSystemMessage("The Synaptic Stimulation Collar is recharging. Try again in " +
				String::valueOf((nextUse - now + 999) / 1000) + " seconds.");
			return 1;
		}
	}
	if (player->hasBuff(buffCRC)) {
		player->sendSystemMessage("Synaptic Stimulation Collar immunity is already active.");
		return 1;
	}

	Reference<Buff*> buff = new Buff(player, buffCRC, 20, BuffType::OTHER);
	Locker buffLocker(buff);
	buff->setSkillModifier("private_knockdown_immunity", 1);
	StringIdChatParameter start("The Synaptic Stimulation Collar protects you from knockdown for 20 seconds.");
	StringIdChatParameter end("Your Synaptic Stimulation Collar knockdown immunity has expired.");
	buff->setStartMessage(start);
	buff->setEndMessage(end);
	player->addBuff(buff);

	// Creature cooldown timers are transient; the character's screenplay data survives relogging.
	ghost->setScreenPlayData("synaptic_stimulation_collar", "next_use", String::valueOf(now + 1800000));
	return 0;
}
