#ifndef SERVERSABERCOLORCOMMAND_H_
#define SERVERSABERCOLORCOMMAND_H_

#include "server/zone/objects/player/PlayerObject.h"
#include "server/zone/objects/scene/variables/CustomizationVariables.h"
#include "server/zone/objects/tangible/component/lightsaber/LightsaberCrystalComponent.h"
#include "server/zone/objects/tangible/weapon/WeaponObject.h"
#include "templates/customization/CustomizationIdManager.h"
#include "templates/manager/TemplateManager.h"

class ServerSaberColorCommand {
public:
	static int executeCommand(CreatureObject* creature, uint64 target, const UnicodeString& arguments) {
		PlayerObject* ghost = creature->getPlayerObject().get();
		if (ghost == nullptr || ghost->getAdminLevel() < 15) {
			creature->sendSystemMessage("Insufficient permission for saber color diagnostics.");
			return 0;
		}

		ManagedReference<WeaponObject*> weapon = creature->getWeapon();
		if (weapon == nullptr) {
			creature->sendSystemMessage("Equip the saber to inspect first.");
			return 0;
		}

		Locker weaponLock(weapon, creature);
		auto templateManager = TemplateManager::instance();
		auto weaponTemplate = weapon->getObjectTemplate();
		if (weaponTemplate == nullptr) {
			creature->sendSystemMessage("The equipped weapon has no loaded server template.");
			return 0;
		}

		StringBuffer result;
		result << "Saber color snapshot (equipped weapon)" << endl
			<< "Server: " << weaponTemplate->getFullTemplateString() << " CRC " << weapon->getServerObjectCRC() << endl
			<< "Client: " << templateManager->getTemplateFile(weapon->getClientObjectCRC()) << " CRC " << weapon->getClientObjectCRC() << endl
			<< "Jedi weapon: " << (weapon->isJediWeapon() ? "yes" : "no")
			<< "; stored blade color: " << weapon->getBladeColor() << endl;

		auto idManager = CustomizationIdManager::instance();
		const String bladeVariable = "/private/index_color_blade";
		int bladeId = idManager->getCustomizationId(bladeVariable);
		if (bladeId < 0 || bladeId > 127 || idManager->getCustomizationVariable(bladeId) != bladeVariable) {
			result << "Blade customization ID is missing or invalid." << endl;
		} else {
			String data;
			weapon->getCustomizationString(data);
			CustomizationVariables serialized;
			serialized.parseFromClientString(data);
			result << "Blade customization ID: " << bladeId << "; serialized value: ";
			if (serialized.contains(bladeId))
				result << serialized.getVariable(static_cast<uint8>(bladeId));
			else
				result << "(absent)";
			result << endl;
		}

		ManagedReference<SceneObject*> inventory = weapon->getSlottedObject("saber_inv");
		if (inventory == nullptr) {
			result << "Saber inventory: missing";
		} else {
			Locker inventoryLock(inventory, weapon);
			auto inventoryTemplate = inventory->getObjectTemplate();
			if (inventoryTemplate == nullptr) {
				result << "Saber inventory: no loaded server template";
			} else {
				result << "Inventory: " << inventoryTemplate->getFullTemplateString()
					<< "; template component: " << inventoryTemplate->getContainerComponent()
					<< "; slots: " << inventory->getContainerObjectsSize() << "/" << inventory->getContainerVolumeLimit() << endl;
				for (int i = 0; i < inventory->getContainerObjectsSize(); ++i) {
					ManagedReference<SceneObject*> object = inventory->getContainerObject(i);
					if (object == nullptr || !object->isLightsaberCrystalObject()) {
						result << "Slot " << i << ": not a lightsaber crystal" << endl;
						continue;
					}

					ManagedReference<LightsaberCrystalComponent*> crystal = object.castTo<LightsaberCrystalComponent*>();
					Locker crystalLock(crystal, inventory);
					auto crystalTemplate = crystal->getObjectTemplate();
					result << "Slot " << i << ": "
						<< (crystalTemplate != nullptr ? crystalTemplate->getFullTemplateString() : "(missing template)")
						<< "; color: " << crystal->getColor() << endl;
				}
			}
		}

		creature->sendSystemMessage(result.toString());
		return 1;
	}
};

#endif
