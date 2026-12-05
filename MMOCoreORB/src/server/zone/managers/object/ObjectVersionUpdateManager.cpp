/*
 * ObjectVersionUpdateManager.cpp
 *
 *  Created on: Oct 28, 2010
 *      Author: oru
 */

#include "ObjectVersionUpdateManager.h"
#include "system/util/SortedVector.h"
#include "server/zone/objects/structure/StructurePermissionList.h"
#include "server/zone/objects/player/variables/AbilityList.h"
#include "templates/manager/TemplateManager.h"
#include "templates/manager/TemplateCRCMap.h"
#include "templates/SharedTangibleObjectTemplate.h"
#include "templates/LootItemTemplate.h"
#include "templates/TemplateReference.h"
#include "templates/tangible/LootSchematicTemplate.h"
#include "server/zone/managers/loot/LootGroupMap.h"

#define INITIAL_DATABASE_VERSION 0

ObjectVersionUpdateManager::ObjectVersionUpdateManager() : Logger("ObjectVersionUpdateManager") {

}

int ObjectVersionUpdateManager::run() {
	int version = ObjectDatabaseManager::instance()->getCurrentVersion();
	int originalVersion = version;

	// Allow each case to fall into the next
	// This allows us to upgrade multiple versions at once in the rare case a database has not been kept up to date
	// Without having a giant chain of if checks and duplicate code
	switch(version) {
	case INITIAL_DATABASE_VERSION:
		updateResidences();
		version++;
		/* no break */
	case INITIAL_DATABASE_VERSION+1:
		updateCityTreasury();
		version++;
		/* no break */
	case INITIAL_DATABASE_VERSION+2:
		updateWeaponsDots();
		version++;
		/* no break */
	case INITIAL_DATABASE_VERSION+3:
		updateStructurePermissionLists();
		version++;
		/* no break */
	case INITIAL_DATABASE_VERSION+4:
		updateCityTreasuryToDouble();
		version++;
		/* no break */
	case INITIAL_DATABASE_VERSION+5:
		updateTangibleObjectsVersion6(); // Use Counts, Ability List, and PVP Ratings
		version++;
		/* no break */
	case INITIAL_DATABASE_VERSION+6:
		recentreMustafar();
		version++;
		/* no break */
	};

	if(version != originalVersion) {
		ObjectDatabaseManager::instance()->updateCurrentVersion(version);
		info("Updated database from version " + String::valueOf(originalVersion) + " to version " + String::valueOf(version), true);
		return 0;

	} else {
		info("Database on latest version : " + String::valueOf(version), true);
		return 1;
	}
}

ObjectOutputStream* ObjectVersionUpdateManager::addVariable(String variableName, ObjectInputStream* object, Stream* newVariableData){
	object->reset();

	uint16 oldVariableCount = object->readShort();
	//info("first variable count is " + String::valueOf(oldVariableCount),true);
	ObjectOutputStream* newData = new ObjectOutputStream(object->size());
	object->copy(newData, 0);

	newData->writeShort(0, oldVariableCount + 1);
	newData->setOffset(newData->size());


	uint32 _nameHashCode = variableName.hashCode();
	TypeInfo<uint32>::toBinaryStream(&_nameHashCode, newData);
	newData->writeInt(newVariableData->size());
	newData->writeStream(newVariableData);

	return newData;
}

int ObjectVersionUpdateManager::getVariableDataOffset(const uint32& variableHashCode, ObjectInputStream* stream) {
	uint16 dataSize = stream->readShort();
	int offset;

	for (int i = 0; i < dataSize; ++i) {
		uint32 namehashCode = stream->readInt();

		uint32 varSize = stream->readInt();

		offset = stream->getOffset();

		if (namehashCode != variableHashCode)
			stream->shiftOffset(varSize);
		else {
			stream->reset();
			return offset;
		}
	}

	offset = -1;

	stream->reset();

	return offset;
}

ObjectOutputStream* ObjectVersionUpdateManager::changeVariableData(const uint32& variableHashCode, ObjectInputStream* object, Stream* newVariableData) {
	int offset = getVariableDataOffset(variableHashCode, object);

	if (offset == -1)
		return nullptr;

	ObjectOutputStream* newData = new ObjectOutputStream(object->size());
	object->copy(newData);

	object->reset();
	newData->reset();
	object->shiftOffset(offset - 4);
	uint32 dataSize = object->readInt();

	newData->shiftOffset(offset); //we go data length

	if (dataSize > 0)
		newData->removeRange(offset, offset + dataSize);

	newData->writeInt(offset - 4, newVariableData->size());
	newData->insertStream(newVariableData, newVariableData->size(), offset);

	object->reset();
	//newData->reset();

	return newData;
}

void ObjectVersionUpdateManager::updateWeaponsDots() {
	ObjectDatabase* database = ObjectDatabaseManager::instance()->loadObjectDatabase("sceneobjects", true);

	ObjectDatabaseIterator iterator(database);
	ObjectInputStream objectData(2000);
	uint64 objectID = 0;

	info("update database weapon dots", true);

	int count = 0;
	uint32 classNameHashCode = STRING_HASHCODE("_className");
	try {

		while (iterator.getNextKeyAndValue(objectID, &objectData)) {
			String className;
			int oldType = 0;

			try {
				if (!Serializable::getVariable<String>(classNameHashCode, &className, &objectData) ||
						!Serializable::getVariable<int>(STRING_HASHCODE("WeaponObject.dotType"), &oldType, &objectData)) {

					objectData.clear();
					continue;
				}
			} catch (...) {
				objectData.clear();
				continue;
			}

			if (className == "WeaponObject") {
				Vector<int> dots;

				ObjectOutputStream newDotsValue;
				TypeInfo<Vector<int> >::toBinaryStream(&dots, &newDotsValue);

				//	info("we found a Player " + String::valueOf(objectID) + " with residence " + String::valueOf(residence),true);
				ObjectOutputStream* newData = changeVariableData(STRING_HASHCODE("WeaponObject.dotType"), &objectData, &newDotsValue);
				newData->reset();

				ObjectInputStream* inputStream = new ObjectInputStream(newData->getBuffer(), newData->size());
				delete newData;

				ObjectOutputStream* newNextData = changeVariableData(STRING_HASHCODE("WeaponObject.dotAttribute"), inputStream, &newDotsValue);
				newNextData->reset();

				delete inputStream;
				inputStream = new ObjectInputStream(newNextData->getBuffer(), newNextData->size());
				delete newNextData;

				newData = changeVariableData(STRING_HASHCODE("WeaponObject.dotStrength"), inputStream, &newDotsValue);
				newData->reset();

				delete inputStream;
				inputStream = new ObjectInputStream(newData->getBuffer(), newData->size());
				delete newData;

				newNextData = changeVariableData(STRING_HASHCODE("WeaponObject.dotDuration"), inputStream, &newDotsValue);
				newNextData->reset();

				delete inputStream;
				inputStream = new ObjectInputStream(newNextData->getBuffer(), newNextData->size());
				delete newNextData;

				newData = changeVariableData(STRING_HASHCODE("WeaponObject.dotPotency"), inputStream, &newDotsValue);
				newData->reset();

				delete inputStream;
				inputStream = new ObjectInputStream(newData->getBuffer(), newData->size());
				delete newData;

				newNextData = changeVariableData(STRING_HASHCODE("WeaponObject.dotUses"), inputStream, &newDotsValue);
				newNextData->reset();

				delete inputStream;

				database->putData(objectID, newNextData, nullptr);
			}

			objectData.clear();
		}
	} catch (Exception& e) {
		error(e.getMessage());
		e.printStackTrace();
	}

	info("done updating databse weapon dots\n", true);
}

void ObjectVersionUpdateManager::updateTangibleObjectsVersion6() {
	uint64 objectID = 0;

	// Check to see if our draftschematic DB is empty. We rely on this below and will segfault if it is an initial load.
	ObjectDatabase *schemdb = ObjectDatabaseManager::instance()->loadObjectDatabase("draftschematics", false);
	if(!schemdb) {
		info("Skipping updateTangibleObjectsVersion6()", true);

		return;
	}

	uint64 dummyKey;
	ObjectDatabaseIterator schemIterator(schemdb);

	if (!schemIterator.getNextKey(dummyKey))
		return;

	if(dummyKey == 0)
		return;

	ObjectDatabase* database = ObjectDatabaseManager::instance()->loadObjectDatabase("sceneobjects", true);

	ObjectDatabaseIterator iterator(database);


	SortedVector<uint32> templateKeys;
	templateKeys.setInsertPlan(SortedVector<uint32>::NO_DUPLICATE);

	ObjectInputStream objectData(2000);

	TemplateCRCMap& templateMap = TemplateManager::instance()->getTemplateCRCMap();


	info("Building tangible object template list for migration", true);

	HashTableIterator<uint32, TemplateReference<SharedObjectTemplate*> > iter = templateMap.iterator();

	while(iter.hasNext()) {
		TemplateReference<SharedObjectTemplate*> tmpl;
		uint32 key = 0;
		iter.getNextKeyAndValue(key, tmpl);

		if(tmpl->isSharedTangibleObjectTemplate()) {
			SharedTangibleObjectTemplate *tanotmp = tmpl.castTo<SharedTangibleObjectTemplate*>();
			LootSchematicTemplate *lootSchem = tmpl.castTo<LootSchematicTemplate*>();

			// Add all templates that still have a use Count > 1
			// Also add all loot schematic templates as well as factory crates
			if((tanotmp->getUseCount() > 0) ||
			   (lootSchem != nullptr && lootSchem->getTargetUseCount() > 1) ||
			    tmpl->getGameObjectType() == SceneObjectType::FACTORYCRATE) {
				templateKeys.put(key);
				info("Adding Tangible Template: " + tanotmp->getTemplateFileName(), true);
				continue;
			}


			const Vector<String>* attributes = tanotmp->getExperimentalAttributes();

			for(int i=0; i < attributes->size(); i++) {
				String attribute = attributes->get(i).toLowerCase();

				if (attribute == "usecount" || attribute == "quantity" || attribute == "charges" || attribute == "uses" || attribute == "charge") {
					templateKeys.put(key);
					info("Adding Tangible Template: " + tanotmp->getTemplateFileName(), true);
					continue;
				}
			}
		}
	}

	LootGroupMap* lootMap =  LootGroupMap::instance();
	lootMap->initialize();

	HashTable<String, Reference<LootItemTemplate*> > itemTemplates = lootMap->itemTemplates;
	HashTableIterator<String, Reference<LootItemTemplate*> > lootIter = itemTemplates.iterator();

	while (lootIter.hasNext()) {
		Reference<LootItemTemplate*> lootTmpl = lootIter.next();

		AttributesMap attributesMap = lootTmpl->getAttributesMapCopy();

		for (int i = 0; i < attributesMap.getSize(); ++i) {
			String attribute = attributesMap.getAttribute(i);

			// if a loot template contains any of the following subtitles then it will be generated in stacks
			// add the base template to the exclusion list
			if (attribute == "useCount" || attribute == "quantity" || attribute == "charges" || attribute == "uses" || attribute == "charge") {
				uint32 hash = lootTmpl->getDirectObjectTemplate().hashCode();

				SharedObjectTemplate *tmpl = templateMap.get(hash);

				if(tmpl == nullptr) {
					info("Null shared object template from loot template" + lootTmpl->getDirectObjectTemplate(), false);
					continue;
				}

				templateKeys.put(hash);
				info("Adding Tangible Template: " + tmpl->getTemplateFileName(), true);
			}
		}
	}

	info("Migrating tangible objects based on :" + String::valueOf(templateKeys.size()) + " templates.", true);

	ObjectOutputStream pvpRatingData;
	pvpRatingData.writeInt(1200);
	int dummyPVPRating;

	uint32 classNameHashCode = STRING_HASHCODE("_className");
	try {

		while (iterator.getNextKeyAndValue(objectID, &objectData)) {

			int useCount = 0;
			uint32 objCRC = 0;
			AbilityListMigrator abilityList;

			String className;

			try {
				if (!Serializable::getVariable<String>(STRING_HASHCODE("_className"), &className, &objectData)) {
					objectData.clear();
					continue;
				}
			} catch (...) {
				objectData.clear();
				continue;
			}

			try {
				if (className == "PlayerObject") {

					ObjectOutputStream *abilityListChanges = nullptr;
					if (Serializable::getVariable<AbilityListMigrator>(STRING_HASHCODE("PlayerObject.abilityList"), &abilityList, &objectData)) {
						Vector<String> *abilities = &(abilityList.names);
						int size = abilityList.names.size();

						for(int i=abilities->size()-1; i>=0; i--) {

							String ability = abilities->get(i);
							if(ability.beginsWith("language")) {
								abilities->remove(i);
							}
						}

						if(abilities->size() != size) {
							ObjectOutputStream data;
							uint32 updateCounter = 0;
							TypeInfo<uint32>::toBinaryStream(&updateCounter, &data);
							abilities->toBinaryStream(&data);
							abilityListChanges = changeVariableData(STRING_HASHCODE("PlayerObject.abilityList"), &objectData, &data);
							abilityListChanges->reset();
						}
					} else {
						info("PlayerObject.abilityList does not exist for " + String::valueOf(objectID), true);
					}

					//Update PVP rating for all PlayerObjects
					if(Serializable::getVariable<int>(STRING_HASHCODE("PlayerObject.pvpRating"), &dummyPVPRating, &objectData)) {
						ObjectInputStream* inputStream = &objectData;

						if(abilityListChanges != nullptr) {
							inputStream = new ObjectInputStream(abilityListChanges->getBuffer(), abilityListChanges->size());
							delete abilityListChanges;
						}

						ObjectOutputStream *pvpUpdate = changeVariableData(STRING_HASHCODE("PlayerObject.pvpRating"), inputStream, &pvpRatingData);
						pvpUpdate->reset();
						database->putData(objectID, pvpUpdate, nullptr);

					} else {
						if(abilityListChanges != nullptr) {
							database->putData(objectID, abilityListChanges, nullptr);
						}
						info("PlayerObject.pvpRating does not exist for " + String::valueOf(objectID), true);
					}
					objectData.clear();
					continue;
				}
			} catch(Exception& e) {
				info("Error updating PlayerObject", true);
				objectData.clear();
				continue;
			}

			try {
				if (!Serializable::getVariable<int>(STRING_HASHCODE("TangibleObject.useCount"), &useCount, &objectData) ||
						!Serializable::getVariable<uint32>(STRING_HASHCODE("SceneObject.serverObjectCRC"), &objCRC, &objectData)) {
					objectData.clear();
					continue;
				}
			} catch (Exception& e) {
				info(e.getMessage(), true);
				objectData.clear();
				continue;
			}

			if(useCount == 1) { // We're moving 1->0, we don't need to do anything else
				if(templateKeys.contains(objCRC)) {
					info("Skipping: [" + templateMap.get(objCRC)->getTemplateFileName() + "] useCount: " + String::valueOf(useCount));
				} else {
					// change useCount to 0
					info("Found tangible object to migrate: " + templateMap.get(objCRC)->getTemplateFileName());
					ObjectOutputStream data;
					data.writeInt(0);
					ObjectOutputStream* test = changeVariableData(STRING_HASHCODE("TangibleObject.useCount"), &objectData, &data);
					test->reset();
					database->putData(objectID, test, nullptr);

				}
			}

			objectData.clear();
		}
	} catch (Exception& e) {
		error(e.getMessage());
		e.printStackTrace();
		info("Tangible object migration FAILED", true);
		return;
	}

	info("Finished migrating tangible object use counts\n", true);
}

void ObjectVersionUpdateManager::updateStructurePermissionLists() {
	ObjectDatabase* database = ObjectDatabaseManager::instance()->loadObjectDatabase("playerstructures", true);

	ObjectDatabaseIterator iterator(database);

	ObjectInputStream objectData(2000);
	uint64 objectID = 0;
	int count = 0;

	info("Setting owner on structure permission lists",true);

	try {

		while (iterator.getNextKeyAndValue(objectID, &objectData)) {

			String className;

			try {
				if (!Serializable::getVariable<String>(STRING_HASHCODE("_className"), &className, &objectData)) {
					objectData.clear();
					continue;
				}
			} catch (...) {
				objectData.clear();
				continue;
			}

			if (className == "BuildingObject" || className == "InstallationObject" || className == "GarageInstallation" || className == "ShuttleInstallation") {
				uint64 ownerID = 0;
				String ownerName;
				count ++;
				printf("\r\tUpdating structure owners [%d] / [?]\t", count);

				if( Serializable::getVariable<uint64>(STRING_HASHCODE("StructureObject.ownerObjectID"), &ownerID, &objectData)) {
					StructurePermissionList permissionList;

					if ( Serializable::getVariable<StructurePermissionList>(STRING_HASHCODE("StructureObject.structurePermissionList"), &permissionList, &objectData)){
						ObjectOutputStream newOutputStream;
						permissionList.setOwner(ownerID);
						permissionList.toBinaryStream(&newOutputStream);

						ObjectOutputStream* test = changeVariableData(STRING_HASHCODE("StructureObject.structurePermissionList"), &objectData, &newOutputStream);
						test->reset();
						database->putData(objectID, test, nullptr);
					} else {
						info("ERROR unable to get structurePermissionList for structure " + String::valueOf(objectID),true);
					}

				} else {
					info("ERROR unable to get ownerObjectID for structure " + String::valueOf(objectID),true);
				}
			}
			objectData.clear();
		}
	} catch (Exception& e) {
		error(e.getMessage());
		e.printStackTrace();
	}
	info("Done updating owner on structure permission lists\n",true);

}

void ObjectVersionUpdateManager::updateResidences(){
	ObjectDatabase* database = ObjectDatabaseManager::instance()->loadObjectDatabase("sceneobjects", true);

	ObjectDatabaseIterator iterator(database);

	ObjectInputStream objectData(2000);
	uint64 objectID = 0;
	info("---------------Setting residences---------------------",true);
	info("Setting residence values for all active player residences ", true);

	int count = 0;
	try {

		while (iterator.getNextKeyAndValue(objectID, &objectData)) {

			String className;
			uint64 residence = 0;

			try {
				if (!Serializable::getVariable<String>(STRING_HASHCODE("_className"), &className, &objectData) ||
						!Serializable::getVariable<uint64>(STRING_HASHCODE("PlayerObject.declaredResidence"), &residence, &objectData)) {

					objectData.clear();
					continue;
				}
			} catch (...) {
				objectData.clear();
				continue;
			}

			if (className == "PlayerObject") {
			//	info("we found a Player " + String::valueOf(objectID) + " with residence " + String::valueOf(residence),true);
				SortedVector<unsigned long long> structureList;
				uint64 residence = 0;
				count++;
				printf("\r\tUpdating player residence [%d] / [?]\t", count);
				if( Serializable::getVariable< SortedVector<unsigned long long> >(STRING_HASHCODE("PlayerObject.ownedStructures"), &structureList, &objectData) &&
						Serializable::getVariable<uint64>(STRING_HASHCODE("PlayerObject.declaredResidence"), &residence, &objectData)){

					for(int i = 0; i < structureList.size(); i++){
						bool isRes = (structureList.get(i) == residence);
						//info("Owned structure " + String::valueOf(structureList.get(i)) + " residence =  " + String::valueOf(isRes),true);
						setResidence(structureList.get(i),isRes);
					}
				} else {
					info("ERROR unable to get ownedStructures for player " + String::valueOf(objectID),true);
				}

			}

			objectData.clear();
		}
	} catch (Exception& e) {
		error(e.getMessage());
		e.printStackTrace();
	}
	info("\n",true);

}

void ObjectVersionUpdateManager::setResidence(uint64 buildingID, bool isResidence){
	ObjectDatabase* database = ObjectDatabaseManager::instance()->loadObjectDatabase("playerstructures", true);
	ObjectInputStream objectData(2000);

	bool res  = isResidence;
	String className;

	ObjectOutputStream newResidenceValue;
	TypeInfo<bool>::toBinaryStream(&res, &newResidenceValue );

	if(!database->getData(buildingID,&objectData)){


		if ( Serializable::getVariable<String>(STRING_HASHCODE("_className"), &className, &objectData)){

			if(className == "BuildingObject"){
				if ( !Serializable::getVariable<bool>(STRING_HASHCODE("BuildingObject.isOwnerResidence"), &isResidence, &objectData)){
					//info("setResidence() adding the variable",true);
					ObjectOutputStream* newVariableData = addVariable("BuildingObject.isOwnerResidence", &objectData, &newResidenceValue);
					database->putData(buildingID, newVariableData, nullptr);

				} else {
					//info("setResidence() has variable and value = " + String::valueOf(isResidence) +  " ... changing it",true);
					ObjectOutputStream* test = changeVariableData(STRING_HASHCODE("BuildingObject.isOwnerResidence"), &objectData, &newResidenceValue);
					test->reset();
					database->putData(buildingID, test, nullptr);
				}

			}
		} else {

			info("ERROR couldn't get object " + String::valueOf(buildingID),true);

		}
	}
}

void ObjectVersionUpdateManager::updateCityTreasury(){

	info("---------------Modifying City Treasury---------------------",true);
	info("Converting treasury to float for all cities ", true);
	ObjectDatabase* database = ObjectDatabaseManager::instance()->loadObjectDatabase("cityregions", true);
	ObjectInputStream objectData(2000);

	String className;
	ObjectDatabaseIterator iterator(database);

	uint64 objectID = 0;
	int count = 0;
	try {
		while (iterator.getNextKeyAndValue(objectID, &objectData)) {

			String className;
			try {

				if (!Serializable::getVariable<String>(STRING_HASHCODE("_className"), &className, &objectData)) {

					objectData.clear();
					continue;
				}
			} catch (...) {
				objectData.clear();
				continue;
			}
			int funds;
			float floatFunds = 5;

			if (className == "CityRegion") {
				count++;
				printf("\r\tUpdating city treasury [%d] / [?]\t", count);
				if ( Serializable::getVariable<int>(STRING_HASHCODE("CityRegion.cityTreasury"), &funds, &objectData)){

					floatFunds = funds;
					ObjectOutputStream newFunds;
					TypeInfo<float>::toBinaryStream(&floatFunds, &newFunds );
					ObjectOutputStream* test = changeVariableData(STRING_HASHCODE("CityRegion.cityTreasury"), &objectData, &newFunds);
					test->reset();
					database->putData(objectID, test, nullptr);


				} else {
					info("Error... city " + String::valueOf(objectID) + " doesn't have cityTreasury variable",true);
				}
			}

			objectData.clear();


		}

	} catch (Exception& e) {
		error(e.getMessage());
		e.printStackTrace();
	}

}

void ObjectVersionUpdateManager::updateCityTreasuryToDouble(){

	info("---------------Modifying City Treasury---------------------",true);
	info("Converting treasury to double for all cities ", true);
	ObjectDatabase* database = ObjectDatabaseManager::instance()->loadObjectDatabase("cityregions", true);
	ObjectInputStream objectData(2000);

	String className;
	ObjectDatabaseIterator iterator(database);

	uint64 objectID = 0;
	int count = 0;
	try {
		while (iterator.getNextKeyAndValue(objectID, &objectData)) {

			String className;
			try {

				if (!Serializable::getVariable<String>(STRING_HASHCODE("_className"), &className, &objectData)) {

					objectData.clear();
					continue;
				}
			} catch (...) {
				objectData.clear();
				continue;
			}
			float funds;
			double floatFunds = 5;

			if (className == "CityRegion") {
				count++;
				printf("\r\tUpdating city treasury [%d] / [?]\t", count);
				if ( Serializable::getVariable<float>(STRING_HASHCODE("CityRegion.cityTreasury"), &funds, &objectData)){

					floatFunds = funds;
					ObjectOutputStream newFunds;
					TypeInfo<double>::toBinaryStream(&floatFunds, &newFunds );
					ObjectOutputStream* test = changeVariableData(STRING_HASHCODE("CityRegion.cityTreasury"), &objectData, &newFunds);
					test->reset();
					database->putData(objectID, test, nullptr);


				} else {
					info("Error... city " + String::valueOf(objectID) + " doesn't have cityTreasury variable",true);
				}
			}

			objectData.clear();
		}

	} catch (Exception& e) {
		error(e.getMessage());
		e.printStackTrace();
	}

}

bool ObjectVersionUpdateManager::shiftCoordinates(ObjectDatabase* database, uint64 objectID, ObjectInputStream* objectData, float dx, float dy) {
	Coordinate coordinates;

	if (!Serializable::getVariable<Coordinate>(STRING_HASHCODE("TreeEntry.coordinates"), &coordinates, objectData))
		return false;

	Coordinate shifted;
	shifted.initializePosition(coordinates.getPreviousPositionX() + dx, coordinates.getPreviousPositionZ(), coordinates.getPreviousPositionY() + dy);
	shifted.setPosition(coordinates.getPositionX() + dx, coordinates.getPositionZ(), coordinates.getPositionY() + dy);

	ObjectOutputStream newCoordinates;
	shifted.toBinaryStream(&newCoordinates);

	ObjectOutputStream* newData = changeVariableData(STRING_HASHCODE("TreeEntry.coordinates"), objectData, &newCoordinates);

	if (newData == nullptr)
		return false;

	newData->reset();
	// putData queues the stream itself until the local transaction commits, so it must stay alive.
	database->putData(objectID, newData, nullptr);

	return true;
}

// Mustafar's terrain was re-centred on the world origin so the Pre-CU client's planetary map lines up
// (Pre-CU Balance/Mustafar/build_mustafar_recentred_terrain.py). Every outdoor world position moves by
// (x + 2880, y - 2976). Snapshot objects are deleted so they reload from the shifted snapshot, Mustafar
// nav areas are rebuilt, and persisted world objects, logged-out characters and waypoints are shifted.
void ObjectVersionUpdateManager::recentreMustafar() {
	const float dx = 2880.f;
	const float dy = -2976.f;
	const uint64 firstSnapshotID = 700000000;
	const uint64 lastSnapshotID = 700004584;
	const String zoneName = "mustafar";
	const uint32 planetCRC = zoneName.hashCode();

	info("Re-centring Mustafar persisted objects on the world origin", true);

	ObjectDatabaseManager* dbManager = ObjectDatabaseManager::instance();
	ObjectInputStream objectData(2000);
	uint64 objectID = 0;

	// Snapshot objects: collect the Mustafar range, refuse to delete if any root in it is on another zone.
	ObjectDatabase* clientObjects = dbManager->loadObjectDatabase("clientobjects", true);
	Vector<uint64> snapshotIDs;
	bool foreignRoot = false;

	{
		ObjectDatabaseIterator iterator(clientObjects);

		while (iterator.getNextKeyAndValue(objectID, &objectData)) {
			if (objectID >= firstSnapshotID && objectID <= lastSnapshotID) {
				uint64 parentID = 0;
				String objectZone;

				Serializable::getVariable<uint64>(STRING_HASHCODE("TreeEntry.parent"), &parentID, &objectData);
				Serializable::getVariable<String>(STRING_HASHCODE("SceneObject.zone"), &objectZone, &objectData);

				if (parentID == 0 && objectZone != zoneName) {
					error() << "Snapshot range object " << objectID << " is on zone '" << objectZone << "'";
					foreignRoot = true;
				}

				snapshotIDs.add(objectID);
			}

			objectData.clear();
		}
	}

	if (foreignRoot) {
		error("Mustafar snapshot objects were not deleted because the ID range is shared with another zone");
	} else {
		for (int i = 0; i < snapshotIDs.size(); ++i)
			clientObjects->deleteData(snapshotIDs.get(i), nullptr);

		info(true) << "Deleted " << snapshotIDs.size() << " Mustafar snapshot objects; they reload from the re-centred snapshot";
	}

	// Nav areas: Mustafar meshes were built for the old terrain position. City meshes rebuild at boot.
	ObjectDatabase* navAreas = dbManager->loadObjectDatabase("navareas", true, 0xFFFF, false);
	Vector<uint64> navAreaIDs;

	{
		ObjectDatabaseIterator iterator(navAreas);

		while (iterator.getNextKeyAndValue(objectID, &objectData)) {
			String objectZone;

			if (Serializable::getVariable<String>(STRING_HASHCODE("SceneObject.zone"), &objectZone, &objectData) && objectZone == zoneName)
				navAreaIDs.add(objectID);

			objectData.clear();
		}
	}

	for (int i = 0; i < navAreaIDs.size(); ++i)
		navAreas->deleteData(navAreaIDs.get(i), nullptr);

	info(true) << "Deleted " << navAreaIDs.size() << " Mustafar nav areas";

	// Persisted objects: world roots on Mustafar, logged-out characters saved outdoors on Mustafar, and waypoints.
	const char* databaseNames[] = { "sceneobjects", "playerstructures", "clientobjects" };

	for (const char* databaseName : databaseNames) {
		ObjectDatabase* database = dbManager->loadObjectDatabase(databaseName, true);
		VectorMap<uint64, int> toShift; // object ID -> 0 world root, 1 character, 2 waypoint
		toShift.setNoDuplicateInsertPlan();

		{
			ObjectDatabaseIterator iterator(database);

			while (iterator.getNextKeyAndValue(objectID, &objectData)) {
				uint32 waypointPlanet = 0;
				String objectZone, savedTerrain;
				uint64 parentID = 0;

				if (Serializable::getVariable<uint32>(STRING_HASHCODE("WaypointObject.planetCRC"), &waypointPlanet, &objectData)) {
					if (waypointPlanet == planetCRC)
						toShift.put(objectID, 2);
				} else if (Serializable::getVariable<String>(STRING_HASHCODE("PlayerObject.savedTerrainName"), &savedTerrain, &objectData)) {
					uint64 savedParentID = 0;
					Serializable::getVariable<uint64>(STRING_HASHCODE("PlayerObject.savedParentID"), &savedParentID, &objectData);

					// The character is the PlayerObject's parent; indoor positions are cell-relative.
					if (savedTerrain == zoneName && savedParentID == 0 && Serializable::getVariable<uint64>(STRING_HASHCODE("TreeEntry.parent"), &parentID, &objectData) && parentID != 0)
						toShift.put(parentID, 1);
				} else if (Serializable::getVariable<String>(STRING_HASHCODE("SceneObject.zone"), &objectZone, &objectData) && objectZone == zoneName) {
					String className;
					Serializable::getVariable<String>(STRING_HASHCODE("_className"), &className, &objectData);
					Serializable::getVariable<uint64>(STRING_HASHCODE("TreeEntry.parent"), &parentID, &objectData);

					// Characters are handled through their PlayerObject, which knows whether they were indoors.
					if (parentID == 0 && className != "CreatureObject" && !(objectID >= firstSnapshotID && objectID <= lastSnapshotID))
						toShift.put(objectID, 0);
				}

				objectData.clear();
			}
		}

		int counts[3] = { 0, 0, 0 };

		for (int i = 0; i < toShift.size(); ++i) {
			uint64 id = toShift.elementAt(i).getKey();

			// Characters live in sceneobjects even when their PlayerObject is found elsewhere.
			ObjectDatabase* targetDatabase = toShift.elementAt(i).getValue() == 1 ? dbManager->loadObjectDatabase("sceneobjects", true) : database;

			if (targetDatabase->getData(id, &objectData) == 0 && shiftCoordinates(targetDatabase, id, &objectData, dx, dy))
				++counts[toShift.elementAt(i).getValue()];
			else
				error() << "Could not shift Mustafar object " << id << " in " << databaseName;

			objectData.clear();
		}

		info(true) << databaseName << ": shifted " << counts[0] << " world objects, " << counts[1] << " characters, " << counts[2] << " waypoints";
	}

	info("Done re-centring Mustafar", true);
}
