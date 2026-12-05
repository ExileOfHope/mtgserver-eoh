/*
 * MobileTest.cpp
 *
 *  Created on: Aug 10, 2013
 *      Author: TheAnswer
 */

#include "gtest/gtest.h"
#include "templates/LootItemTemplate.h"
#include "templates/SharedObjectTemplate.h"
#include "templates/tangible/SharedWeaponObjectTemplate.h"
#include "templates/tangible/LootSchematicTemplate.h"
#include "templates/intangible/DraftSchematicObjectTemplate.h"
#include "templates/creature/SharedCreatureObjectTemplate.h"
#include "templates/LootGroupTemplate.h"
#include "server/zone/managers/faction/FactionManager.h"
#include "server/zone/managers/creature/DnaManager.h"
#include "server/zone/managers/loot/LootGroupMap.h"
#include "server/zone/managers/loot/LootValues.h"
#include "server/zone/managers/creature/CreatureTemplateManager.h"
#include "server/zone/managers/loot/lootgroup/LootGroupCollectionEntry.h"
#include "conf/ConfigManager.h"
#include "templates/manager/DataArchiveStore.h"
#include "server/zone/managers/objectcontroller/command/CommandConfigManager.h"
#include "server/zone/managers/objectcontroller/command/CommandList.h"
#include "server/zone/managers/creature/SpawnAreaMap.h"
#include "templates/string/StringFile.h"
#include "server/zone/managers/combat/CombatManager.h"
#include "server/zone/managers/combat/CreatureAttackData.h"
#include "server/zone/objects/creature/commands/CombatQueueCommand.h"
#include "server/zone/objects/creature/buffs/BuffDurationEvent.h"
#include "server/zone/objects/player/PlayerObject.h"
#include "server/zone/objects/tangible/components/SynapticStimulationCollarMenuComponent.h"
#include "server/zone/objects/tangible/wearables/WearableObject.h"
#include "server/zone/objects/tangible/weapon/WeaponObject.h"
#include "server/zone/GroundZone.h"
#include "server/zone/ZoneServer.h"
#include "server/zone/ZoneProcessServer.h"

#include "templates/customization/AssetCustomizationManagerTemplate.h"
#include "templates/customization/BasicRangedIntCustomizationVariable.h"
#include "templates/params/PaletteColorCustomizationVariable.h"
#include "templates/appearance/PaletteTemplate.h"

class CollarCombatManagerTestAccess : public CombatManager {
public:
	using CombatManager::applyStates;
};

class LuaMobileTest : public ::testing::Test {
protected:
	LootGroupMap* lootGroupMap;
	TemplateManager* templateManager;
	CommandConfigManager* commandConfigManager;
	CommandList* list;
	Vector<String> mobNames;

public:

	LuaMobileTest() {
		// Perform creation setup here.
		ConfigManager::instance()->loadConfigData();
		DataArchiveStore::instance()->loadTres(ConfigManager::instance()->getTrePath(), ConfigManager::instance()->getTreFiles());
		lootGroupMap = LootGroupMap::instance();
		templateManager = TemplateManager::instance();
		commandConfigManager = new CommandConfigManager(nullptr);
		list = new CommandList();
	}

	~LuaMobileTest() {
		lootGroupMap = nullptr;
		templateManager = nullptr;
		delete commandConfigManager;
		delete list;
	}

	void SetUp() {
		// Perform setup of common constructs here.
		ASSERT_TRUE( templateManager != nullptr );
		if( templateManager->loadedTemplatesCount == 0 ) {
			templateManager->loadLuaTemplates();
		}
		lootGroupMap->initialize();

		commandConfigManager->registerSpecialCommands(list);
		commandConfigManager->loadSlashCommandsFile();

		Vector<String> files;
		files.add("string/en/mob/creature_names.stf");
		files.add("string/en/npc_name.stf");
		files.add("string/en/monster_name.stf");
		files.add("string/en/droid_name.stf");
		files.add("string/en/npc_spawner_n.stf");
		files.add("string/en/theme_park_name.stf");
		files.add("string/en/event_perk.stf");
		files.add("string/en/bestine.stf");
		files.add("string/en/theme_park/warren/warren_system_messages.stf");
		files.add("string/en/newbie_tutorial/system_messages.stf");
		files.add("string/en/chassis_npc.stf");

		int count = 0;

		for (int i = 0; i < files.size(); i++) {
			String file = files.get(i);
			UniqueReference<ObjectInputStream*> stream(templateManager->openTreFile(file));

			if (stream != nullptr) {
				if (stream->size() > 4) {
					StringFile stringFile;

					if (stringFile.load(stream)) {
						file = file.replaceFirst("string/en/","");
						file = file.replaceFirst(".stf","");

						const auto& hashTable = stringFile.getStringMap();
						auto iterator = hashTable.iterator();

						while (iterator.hasNext()) {
							String name;
							UnicodeString value;

							iterator.getNextKeyAndValue(name, value);

							String full = "@" + file + ":" + name;

							mobNames.add(full);
							count++;
						}
					}

				}
			}

		}

		ASSERT_TRUE( count > 0 ) << "Could not load creature names.";
	}

	void TearDown() {
		// Perform clean up of common constructs here.
	}

	void checkLootGroupEntryRecursive(String& entryName, Vector<String>* parentGroups) {
		if (entryName.isEmpty())
			return;

		//Check for infinite recursion
		for (int i = 0; i < parentGroups->size(); i++) {
			String parentName = parentGroups->get(i);

			EXPECT_FALSE( parentName == entryName ) << "Loot group " << std::string(parentName.toCharArray()) << " failed recursion check.";

			if (parentName == entryName)
				return;
		}

		if (lootGroupMap->lootGroupExists(entryName)) {

			const LootGroupTemplate* lootGroupTemplate = lootGroupMap->getLootGroupTemplate(entryName);

			for (int j = 0; j < lootGroupTemplate->size(); j++) {

				String entry = lootGroupTemplate->getLootGroupEntryAt(j);

				parentGroups->add(entryName);

				checkLootGroupEntryRecursive(entry, parentGroups);
			}

		} else {
			Reference<const LootItemTemplate*> itemTemplate = lootGroupMap->getLootItemTemplate( entryName );
			EXPECT_TRUE( itemTemplate != nullptr ) << "Item template " << std::string(entryName.toCharArray()) << " from " << std::string(parentGroups->get(parentGroups->size() - 1).toCharArray()) << " was not found in LootGroupMap";
		}
	}
};

TEST_F(LuaMobileTest, LuaMobileTemplatesTest) {
	CreatureTemplateManager::DEBUG_MODE = 1;

	// Verify that all mobiles load
	ASSERT_EQ(CreatureTemplateManager::instance()->loadTemplates(), 0);

	// Verify loot group map loaded
	ASSERT_EQ(LootGroupMap::ERROR_CODE, 0);

	// Verify factions load
	FactionManager::instance()->loadData();
	ASSERT_FALSE(FactionManager::instance()->getFactionMap()->isEmpty());

	// Load Templates
	ASSERT_TRUE( TemplateManager::instance() != nullptr );
	if( TemplateManager::instance()->loadedTemplatesCount == 0 ){
		TemplateManager::instance()->loadLuaTemplates();
		ASSERT_EQ(TemplateManager::ERROR_CODE, 0);
	}
	// verify DNA manager loads
	DnaManager::instance()->loadSampleData();
	ASSERT_TRUE( DnaManager::instance() != nullptr);


	// Test Creature Templates
	HashTableIterator<uint32, Reference<CreatureTemplate*> > creatureIterator = CreatureTemplateManager::instance()->iterator();
	while (creatureIterator.hasNext()) {
		CreatureTemplate* creature = creatureIterator.next();
		std::string templateName( creature->getTemplateName().toCharArray() );
		//Verify non-empty objectName is a valid string
		String objName = creature->getObjectName();
		if (!objName.isEmpty()) {
			std::string name = objName.toCharArray();
			EXPECT_TRUE( mobNames.contains(objName) ) << "Mobile " << templateName << " has invalid objectName: "  << name;
		}

		// Check configured templates
		Vector<String> objTemps = creature->getTemplates();
		EXPECT_FALSE( objTemps.isEmpty() ) << "Mobile " << templateName << " does not have any templates configured";
		int objectType = 0;
		for( int j=0; j< objTemps.size(); j++ ){
			SharedObjectTemplate* templateData = templateManager->getTemplate(objTemps.get(j).hashCode());
			std::string objName = objTemps.get(j).toCharArray();
			EXPECT_TRUE( templateData != nullptr ) << "Mobile " << templateName << " has invalid template configured: " << objName;

			// Check Template Genetics math to find invalid mobs
			if (templateData != nullptr) {
				SharedCreatureObjectTemplate* creoData = dynamic_cast<SharedCreatureObjectTemplate*> (templateData);
				if (creoData != nullptr) {
				}
			}

			if (objectType == 0) {
				objectType = templateData->getGameObjectType();
			}
		}
		// Verify that control device template is valid
		String controlDeviceTemplate = creature->getControlDeviceTemplate();
		if (!controlDeviceTemplate.isEmpty()) {
			SharedObjectTemplate* controlDeviceTemplateData = templateManager->getTemplate(controlDeviceTemplate.hashCode());
			EXPECT_TRUE( controlDeviceTemplateData != nullptr ) << "Control device template " << controlDeviceTemplate.toCharArray() << " from " << templateName << " does not exist.";
			EXPECT_TRUE( controlDeviceTemplate.beginsWith("object/intangible/pet/") ) << "Control device template " << controlDeviceTemplate.toCharArray() << " from " << templateName << " is not a pet/droid control device template.";
		}

		// Verify that faction is valid
		String faction = creature->getFaction();
		if (!faction.isEmpty()) {
			EXPECT_TRUE( FactionManager::instance()->isFaction(faction) ) << "Faction, " << faction.toCharArray() << ", from mobile template " << templateName << " does not exist.";
		}

		// Verify level
		int level = creature->getLevel();
		EXPECT_TRUE( level > 0 ) << "Level is not a positive value on mobile: " << templateName;

		// Verify level
		int mobType = creature->getMobType();
		EXPECT_TRUE( mobType > 0 ) << "mobType is not a valid value on mobile: " << templateName;

		// Verify hit chance
		float hitChance = creature->getChanceHit();
		EXPECT_TRUE( hitChance > 0 ) << "ChanceHit is not a positive value on mobile: " << templateName;

		// Verify xp
		int xp = creature->getBaseXp();
		EXPECT_TRUE( xp >= 0 ) << "Xp has a negative value on mobile: " << templateName;

		// Verify damage
		int minDamage = creature->getDamageMin();
		int maxDamage = creature->getDamageMax();
		EXPECT_TRUE( minDamage > 0 ) << "Min damage is not a positive value on mobile: " << templateName;
		EXPECT_TRUE( maxDamage >= minDamage ) << "Max damage is lower than min damage on mobile: " << templateName;

		// Verify HAM
		int minHam = creature->getBaseHAM();
		int maxHam = creature->getBaseHAMmax();
		EXPECT_TRUE( minHam > 0 ) << "Base ham is not a positive value on mobile: " << templateName;
		EXPECT_TRUE( maxHam >= minHam ) << "Base ham max is lower than base ham on mobile: " << templateName;

		// Verify armor
		int armor = creature->getArmor();
		EXPECT_TRUE( armor >= 0 && armor <= 3 ) << "Armor is not a valid value on mobile: " << templateName;

		// Verify resists
		float kinetic = creature->getKinetic();
		EXPECT_TRUE( kinetic >= -1 && kinetic <= 200 ) << "Kinetic resist is not a valid value on mobile: " << templateName;
		float energy = creature->getEnergy();
		EXPECT_TRUE( energy >= -1 && energy <= 200 ) << "Energy resist is not a valid value on mobile: " << templateName;
		float electricity = creature->getElectricity();
		EXPECT_TRUE( electricity >= -1 && electricity <= 200 ) << "Electricity resist is not a valid value on mobile: " << templateName;
		float stun = creature->getStun();
		EXPECT_TRUE( stun >= -1 && stun <= 200 ) << "Stun resist is not a valid value on mobile: " << templateName;
		float blast = creature->getBlast();
		EXPECT_TRUE( blast >= -1 && blast <= 200 ) << "Blast resist is not a valid value on mobile: " << templateName;
		float heat = creature->getHeat();
		EXPECT_TRUE( heat >= -1 && heat <= 200 ) << "Heat resist is not a valid value on mobile: " << templateName;
		float cold = creature->getCold();
		EXPECT_TRUE( cold >= -1 && cold <= 200 ) << "Cold resist is not a valid value on mobile: " << templateName;
		float acid = creature->getAcid();
		EXPECT_TRUE( acid >= -1 && acid <= 200 ) << "Acid resist is not a valid value on mobile: " << templateName;
		float lightSaber = creature->getLightSaber();
		EXPECT_TRUE( lightSaber >= -1 && lightSaber <= 200 ) << "LightSaber resist is not a valid value on mobile: " << templateName;

		// Verify creature resources
		String meat = creature->getMeatType();
		float meatMax = creature->getMeatMax();
		if (!meat.isEmpty()) {
			String meatResources = "meat_domesticated,meat_wild,meat_herbivore,meat_carnivore,meat_reptilian,meat_avian,meat_insect";
			StringTokenizer tokenizer(meatResources);
			tokenizer.setDelimeter(",");
			bool match = false;
			String token;
			while (tokenizer.hasMoreTokens()) {
				tokenizer.getStringToken(token);
				if (meat == token)
					match = true;
			}
			EXPECT_TRUE( match ) << "Meat type on mobile " << templateName << " is not a valid meat resource";
			EXPECT_TRUE( meatMax > 0 ) << "Meat amount on mobile " << templateName << " is zero.";
		} else {
			EXPECT_TRUE( meatMax == 0 ) << "MeatAmount is not zero yet has no type defined on mobile " << templateName;
		}

		String hide = creature->getHideType();
		float hideMax = creature->getHideMax();
		if (!hide.isEmpty()) {
			String hideResources = "hide_bristley,hide_leathery,hide_scaley,hide_wooly";
			StringTokenizer tokenizer(hideResources);
			tokenizer.setDelimeter(",");
			bool match = false;
			String token;
			while (tokenizer.hasMoreTokens()) {
				tokenizer.getStringToken(token);
				if (hide == token)
					match = true;
			}
			EXPECT_TRUE( match ) << "Hide type on mobile " << templateName << " is not a valid hide resource";
			EXPECT_TRUE( hideMax > 0 ) << "Hide amount on mobile " << templateName << " is zero.";
		} else {
			EXPECT_TRUE( hideMax == 0 ) << "HideAmount is not zero yet has no type defined on mobile " << templateName;
		}

		String bone = creature->getBoneType();
		float boneMax = creature->getBoneMax();
		if (!bone.isEmpty()) {
			String boneResources = "bone_avian,bone_mammal,bone_horn";
			StringTokenizer tokenizer(boneResources);
			tokenizer.setDelimeter(",");
			bool match = false;
			String token;
			while (tokenizer.hasMoreTokens()) {
				tokenizer.getStringToken(token);
				if (bone == token)
					match = true;
			}
			EXPECT_TRUE( match ) << "Bone type on mobile " << templateName << " is not a valid bone resource";
			EXPECT_TRUE( boneMax > 0 ) << "Bone amount on mobile " << templateName << " is zero.";
		} else {
			EXPECT_TRUE( boneMax == 0 ) << "BoneAmount is not zero yet has no type defined on mobile " << templateName;
		}

		String milk = creature->getMilkType();
		float milkMax = creature->getMilk();
		if (!milk.isEmpty()) {
			String milkResources = "milk_domesticated,milk_wild";
			StringTokenizer tokenizer(milkResources);
			tokenizer.setDelimeter(",");
			bool match = false;
			String token;
			while (tokenizer.hasMoreTokens()) {
				tokenizer.getStringToken(token);
				if (milk == token)
					match = true;
			}
			EXPECT_TRUE( match ) << "Milk type on mobile " << templateName << " is not a valid milk resource";
			EXPECT_TRUE( milkMax > 0 ) << "Milk amount on mobile " << templateName << " is zero.";
		} else {
			EXPECT_TRUE( milkMax == 0 ) << "Milk is not zero yet has no type defined on mobile " << templateName;
		}

		// Verify taming chance
		float tamingChance = creature->getTame();
		EXPECT_TRUE( tamingChance >= 0 && tamingChance <= 1 ) << "Taming chance is not a valid value on mobile: " << templateName;

		// Verify diet on creatures
		if (boneMax > 0 || hideMax > 0 || meatMax > 0 || milkMax > 0 || tamingChance > 0) {
			uint32 diet = creature->getDiet();
			EXPECT_TRUE( diet != 0 ) << "Diet is NONE on creature type mobile " << templateName;
		}

		// Verify scale
		float scale = creature->getScale();
		EXPECT_TRUE( scale > 0 ) << "Scale is not a positive value on mobile: " << templateName;

		// Verify mobile template has palette variables if hue is set
		int hueCount = creature->getHueCount();

		if (hueCount > 0) {
			Vector<String> objTemps = creature->getTemplates();
			EXPECT_FALSE( objTemps.isEmpty() ) << "Mobile " << templateName << " has a hue set with no templates configured";

			for (int j = 0; j < objTemps.size(); j++) {
				bool hasPalette = false;
				SharedObjectTemplate* templateData = templateManager->getTemplate(objTemps.get(j).hashCode());

				if (templateData != nullptr) {
					String appearanceFilename = templateData->getAppearanceFilename();
					VectorMap<String, Reference<CustomizationVariable*> > variables;
					AssetCustomizationManagerTemplate::instance()->getCustomizationVariables(appearanceFilename.hashCode(), variables, false);

					for (int i = 0; i < variables.size(); ++i) {
						String varName = variables.elementAt(i).getKey();
						CustomizationVariable* customizationVariable = variables.elementAt(i).getValue().get();

						if (customizationVariable == nullptr)
							continue;

						PaletteColorCustomizationVariable* palette = dynamic_cast<PaletteColorCustomizationVariable*>(customizationVariable);

						if (palette == nullptr)
							continue;

						String paletteFileName = palette->getPaletteFileName();
						PaletteTemplate* paletteTemplate = TemplateManager::instance()->getPaletteTemplate(paletteFileName);

						if (paletteTemplate != nullptr)
							hasPalette = true;

						delete paletteTemplate;
					}
				}

				EXPECT_TRUE( hasPalette ) << "Mobile " << templateName << " has " << hueCount << " hues set with a template that has no palette variables";
			}
		}

		// Verify PACK mobs have a social group
		uint32 creatureBitmask = creature->getCreatureBitmask();
		String socialGroup = creature->getSocialGroup();
		if (creatureBitmask & ObjectFlag::PACK) {
			EXPECT_FALSE( socialGroup.isEmpty() ) << "Social group is empty on pack mobile: " << templateName;
		}

		// Verify loot group percentages
		auto groupCollection = creature->getLootGroups();
		if( groupCollection->count() > 0 ){
			for( int i = 0; i < groupCollection->count(); i++ ){
				auto collectionEntry = groupCollection->get(i);
				auto groups = collectionEntry->getLootGroups();
				if( groups->count() > 0){

					int totalChance = 0;
					for( int j = 0; j < groups->count(); j++ ){

						auto lootGroup = groups->get(j);
						totalChance += lootGroup->getLootChance();

						// Verify loot group is configured correctly
						const LootGroupTemplate* foundGroup = lootGroupMap->getLootGroupTemplate( lootGroup->getLootGroupName() );
						std::string groupName( lootGroup->getLootGroupName().toCharArray() );
						EXPECT_TRUE( foundGroup != nullptr ) << "Loot group " << groupName << " from " << templateName << " was not found in LootGroupMap";

					}

					EXPECT_EQ( 10000000, totalChance ) << "Loot groups total chance is incorrect " << templateName;
				}
			}
		}

		// Verify weapon groups exist
		String primaryWeap = creature->getPrimaryWeapon();
		uint32 primaryWeapHash = primaryWeap.hashCode();

		if (primaryWeapHash != String::hashCode("unarmed") && primaryWeapHash != String::hashCode("none") && primaryWeap.indexOf(".iff") == -1) {
			const Vector<String>& templates = CreatureTemplateManager::instance()->getWeapons(primaryWeap);
			EXPECT_TRUE( templates.size() > 0 ) << "Primary weapon group " << primaryWeap.toCharArray() << " from " << templateName << " was not found in weaponMap";
		}

		String secondaryWeap = creature->getSecondaryWeapon();
		uint32 secondaryWeapHash = secondaryWeap.hashCode();

		if (secondaryWeapHash != String::hashCode("unarmed") && secondaryWeapHash != String::hashCode("none") && secondaryWeap.indexOf(".iff") == -1) {
			const Vector<String>& templates = CreatureTemplateManager::instance()->getWeapons(secondaryWeap);
			EXPECT_TRUE( templates.size() > 0 ) << "Secondary weapon group " << secondaryWeap.toCharArray() << " from " << templateName << " was not found in weaponMap";
		}

		// Verify conversation template exist, and the mob has converse option bit
		uint32 convoTemplate = creature->getConversationTemplate();
		uint32 optionsBitmask = creature->getOptionsBitmask();
		if (convoTemplate != 0) {
			ConversationTemplate* convoTemp = CreatureTemplateManager::instance()->getConversationTemplate(convoTemplate);
			EXPECT_TRUE( convoTemp != nullptr ) << "Conversation template from " << templateName << " was not found.";

			// Disabling this test. Certain screenplays set the conversable bit after certain events occur and the template is assigned to the mobile.
			//EXPECT_TRUE( optionsBitmask & OptionBitmask::CONVERSE ) << templateName << " has a convo template but not the CONVERSE options bit.";
		}

		// Verify that mobs with converse option bit have a convo template
		if (optionsBitmask & OptionBitmask::CONVERSE) {
			EXPECT_TRUE( convoTemplate != 0 ) << templateName << " has the CONVERSE options bit but not a convo template.";
		}

		// Verify that outfits exist
		String outfit = creature->getOutfit();
		if (!outfit.isEmpty()) {
			MobileOutfitGroup* outfitGroup = CreatureTemplateManager::instance()->getMobileOutfitGroup(outfit);
			EXPECT_TRUE( outfitGroup != nullptr ) << "Outfit group " << outfit.toCharArray() << " from " << templateName << " was not found.";
		}

		// Verify attacks are valid commands
		auto cam = creature->getPrimaryAttacks();
		if (primaryWeapHash != String::hashCode("unarmed") && primaryWeapHash != String::hashCode("none") && primaryWeap.indexOf(".iff") == -1) {
			for (int i = 0; i < cam->size(); i++) {
				const auto& commandName = cam->getCommand(i);

				EXPECT_TRUE( commandName.isEmpty() || commandConfigManager->contains(commandName) ) << "Primary attack: " << commandName.toCharArray() << " is not a valid command in mobile template: " << templateName;
			}
		}

		// Very attackable npcs
		uint32 pvpBitmask = creature->getPvpBitmask();
		if ((pvpBitmask & ObjectFlag::ATTACKABLE) && objectType == 1025) {
			// Verify attackable npcs have attacks
			EXPECT_TRUE( cam->size() > 0 ) << "Attackable npc " << templateName << " does not have attacks.";
		}

		cam = creature->getSecondaryAttacks();
		if (secondaryWeapHash != String::hashCode("unarmed") && secondaryWeapHash != String::hashCode("none") && secondaryWeap.indexOf(".iff") == -1) {
			for (int i = 0; i < cam->size(); i++) {
				const auto& commandName = cam->getCommand(i);

				EXPECT_TRUE( commandName.isEmpty() || commandConfigManager->contains(commandName) ) << "Secondary attack: " << commandName.toCharArray() << " is not a valid command in mobile template: " << templateName;
			}
		}
	}

	// Test Lair Templates
	HashTableIterator<uint32, Reference<LairTemplate*> > lairIterator = CreatureTemplateManager::instance()->lairTemplateIterator();
	while (lairIterator.hasNext()) {
		LairTemplate* lair = lairIterator.next();
		std::string templateName( lair->getName().toCharArray() );

		// Verify that mobiles exist and that their weighting is positive
		const VectorMap<String, int>* mobiles = lair->getMobiles();
		for (int i = 0; i < mobiles->size(); i++) {
			int weighting = mobiles->elementAt(i).getValue();
			String mobile = mobiles->elementAt(i).getKey();
			std::string mobName = mobile.toCharArray();
			EXPECT_TRUE( CreatureTemplateManager::instance()->getTemplate(mobile) != nullptr ) << "Mobile " << mobName << " in lair template " << templateName << " does not exist";
			EXPECT_TRUE( weighting > 0 ) << "Mobile " << mobName << " in lair template " << templateName << " has a non positive weighting";
		}

		// Verify that boss mobiles exist and that their count is positive
		const VectorMap<String, int>* bossMobiles = lair->getBossMobiles();
		for (int i = 0; i < bossMobiles->size(); i++) {
			int count = bossMobiles->elementAt(i).getValue();
			String bossMob = bossMobiles->elementAt(i).getKey();
			std::string bossName = bossMob.toCharArray();
			EXPECT_TRUE( CreatureTemplateManager::instance()->getTemplate(bossMob) != nullptr ) << "Boss mobile " << bossName << " in lair template " << templateName << " does not exist";
			EXPECT_TRUE( count > 0 ) << "Boss mobile " << bossName << " in lair template " << templateName << " has a non positive spawn count";
		}

		// Verify spawn limit is positive
		int limit = lair->getSpawnLimit();
		EXPECT_TRUE( limit > 0 ) << "Spawn limit in lair template " << templateName << " is not positive";

		// Verify any configured buildings exist
		int buildingCount = 0;

		for(int i=0; i<=4; i++){
			const Vector<String>* buildings = lair->getBuildings( i );
			if( buildings == nullptr )
				continue;

			buildingCount += buildings->size();

			for( int j=0; j < buildings->size(); j++ ){
				String buildingTemplate = buildings->get(j);
				std::string buildingStr = buildingTemplate.toCharArray();
				SharedObjectTemplate* templateObject = templateManager->getTemplate(buildingTemplate.hashCode());
				EXPECT_TRUE( templateObject != nullptr && templateObject->isSharedTangibleObjectTemplate() ) << "Building template " << buildingStr << " in lair template " << templateName << " does not exist";
				if( lair->getBuildingType() == LairTemplate::LAIR ){
					EXPECT_TRUE( buildingTemplate.beginsWith( "object/tangible/lair/") ) << "Building template " << buildingStr << " in lair template " << templateName << " is not a child of object/tangible/lair/";
				}
				if( lair->getBuildingType() == LairTemplate::THEATER ){
					EXPECT_TRUE( buildingTemplate.beginsWith( "object/building/poi/") ) << "Building template " << buildingStr << " in lair template " << templateName << " is not a child of object/building/poi/";
				}
			}
		}

		// Verify mission buildings exist and are lairs
		String missionBuilding = lair->getMissionBuilding(10);
		if (!missionBuilding.isEmpty()) {
			std::string buildingStr = missionBuilding.toCharArray();
			SharedObjectTemplate* templateObject = templateManager->getTemplate(missionBuilding.hashCode());
			EXPECT_TRUE( templateObject != nullptr && templateObject->isSharedTangibleObjectTemplate() ) << "Mission building template " << buildingStr << " in lair template " << templateName << " does not exist";
			EXPECT_TRUE( missionBuilding.beginsWith( "object/tangible/lair/") ) << "Mission building template " << buildingStr << " in lair template " << templateName << " is not a child of object/tangible/lair/";
		}

		if( lair->getBuildingType() == LairTemplate::THEATER ){
			EXPECT_TRUE( buildingCount > 0 ) << "There are no buildings configured in theater type lair template " << templateName;
		}
		if( lair->getBuildingType() == LairTemplate::NONE ){
			EXPECT_TRUE( buildingCount == 0 ) << "There are buildings configured in 'none' type lair template " << templateName;
		}
		if( lair->getBuildingType() == LairTemplate::LAIR ){
			EXPECT_TRUE( buildingCount > 0 ) << "There are no buildings configured in lair type lair template " << templateName;
		}

	}

	// Test Spawn Groups
	HashTableIterator<uint32, Reference<SpawnGroup*> > spawnIterator = CreatureTemplateManager::instance()->spawnGroupIterator();
	while (spawnIterator.hasNext()) {
		SpawnGroup* group = spawnIterator.next();
		std::string templateName( group->getTemplateName().toCharArray() );

		Vector<String> lairTemplates;

		// Verify spawn list
		const auto& spawnList = group->getSpawnList();
		for (int i = 0; i < spawnList.size(); i++) {
			LairSpawn* spawn = spawnList.get(i);
			std::string lairName( spawn->getLairTemplateName().toCharArray() );

			// Verify lair template exists and isn't duplicated in the group
			String lairTemplateName = spawn->getLairTemplateName();
			Reference<LairTemplate*> lairTemplate = CreatureTemplateManager::instance()->getLairTemplate(lairTemplateName.hashCode());
			EXPECT_TRUE( lairTemplate != nullptr ) << "Lair template " << lairName << " in spawn group " << templateName << " does not exist.";
			//EXPECT_FALSE( lairTemplates.contains(lairTemplateName) ) << "Lair template " << lairName << " is duplicated in spawn group " << templateName;

			lairTemplates.add(lairTemplateName);

			// Verify spawn limit is at least -1
			float spawnLimit = spawn->getSpawnLimit();
			EXPECT_TRUE( spawnLimit >= -1 ) << "SpawnLimit for lairTemplate " << lairName << " in spawn group " << templateName << " is less than -1.";

			// Verify difficulties
			int minDiff = spawn->getMinDifficulty();
			int maxDiff = spawn->getMaxDifficulty();
			EXPECT_TRUE( minDiff > 0 ) << "MinDifficulty for lairTemplate " << lairName << " in spawn group " << templateName << " is not positive.";
			EXPECT_TRUE( maxDiff >= minDiff ) << "MaxDifficulty for lairTemplate " << lairName << " in spawn group " << templateName << " is less than min difficulty.";

			// Verify number to spawn is not negative
			int numberToSpawn = spawn->getNumberToSpawn();
			EXPECT_TRUE( numberToSpawn >= 0 ) << "NumberToSpawn for lairTemplate " << lairName << " in spawn group " << templateName << " is negative.";

			// Verify weighting is positive
			int weighting = spawn->getWeighting();
			EXPECT_TRUE( weighting > 0 ) << "Weighting for lairTemplate " << lairName << " in spawn group " << templateName << " is not positive.";

			// Verify size is at least 1
			float size = spawn->getSize();
			EXPECT_TRUE( size >= 1 ) << "Size for lairTemplate " << lairName << " in spawn group " << templateName << " is less than 1.";
		}
	}

	// Test Destroy Mission Spawn Groups
	HashTableIterator<uint32, Reference<SpawnGroup*> > missionIterator = CreatureTemplateManager::instance()->destroyMissionGroupIterator();
	while (missionIterator.hasNext()) {
		SpawnGroup* group = missionIterator.next();
		std::string templateName( group->getTemplateName().toCharArray() );

		Vector<String> lairTemplates;

		// Verify spawn list
		const auto& spawnList = group->getSpawnList();
		for (int i = 0; i < spawnList.size(); i++) {
			LairSpawn* spawn = spawnList.get(i);
			std::string lairName( spawn->getLairTemplateName().toCharArray() );

			// Verify lair template exists
			String lairTemplateName = spawn->getLairTemplateName();
			Reference<LairTemplate*> lairTemplate = CreatureTemplateManager::instance()->getLairTemplate(lairTemplateName.hashCode());
			EXPECT_TRUE( lairTemplate != nullptr ) << "Lair template " << lairName << " in destroy mission spawn group " << templateName << " does not exist.";
			EXPECT_FALSE( lairTemplates.contains(lairTemplateName) ) << "Lair template " << lairName << " is duplicated in destroy mission spawn group " << templateName;
			lairTemplates.add(lairTemplateName);

			if (lairTemplate != nullptr) {
				// Verify that lair template has a valid mission building or is of type LAIR
				String missionBuilding = lairTemplate->getMissionBuilding(10);
				if (!missionBuilding.isEmpty()) {
					std::string buildingStr = missionBuilding.toCharArray();
					SharedObjectTemplate* templateObject = templateManager->getTemplate(missionBuilding.hashCode());
					EXPECT_TRUE( templateObject != nullptr && templateObject->isSharedTangibleObjectTemplate() ) << "Mission building template " << buildingStr << " in lair template " << lairName << ", part of destroy mission group " << templateName << " does not exist";
					EXPECT_TRUE( missionBuilding.beginsWith( "object/tangible/lair/") ) << "Mission building template " << buildingStr << " in lair template " << lairName << ", part of destroy mission group " << templateName << " is not a child of object/tangible/lair/";
				} else {
					EXPECT_TRUE( lairTemplate->getBuildingType() == LairTemplate::LAIR ) << "Lair template " << lairName << ", part of destroy mission group " << templateName << " is not of type LAIR";
				}
			}

			// Verify difficulties
			int minDiff = spawn->getMinDifficulty();
			int maxDiff = spawn->getMaxDifficulty();
			EXPECT_TRUE( minDiff > 0 ) << "MinDifficulty for lairTemplate " << lairName << " in destroy mission spawn group " << templateName << " is not positive.";
			EXPECT_TRUE( maxDiff >= minDiff ) << "MaxDifficulty for lairTemplate " << lairName << " in destroy mission spawn group " << templateName << " is less than min difficulty.";

			// Verify size is at least 1
			float size = spawn->getSize();
			EXPECT_TRUE( size >= 1 ) << "Size for lairTemplate " << lairName << " in destroy mission spawn group " << templateName << " is less than 1.";
		}
	}
}

TEST_F(LuaMobileTest, MustafarDroidWeaponsTest) {
	const String basePath = "object/weapon/ranged/droid/";
	const char* names[] = {
		"droid_cww8", "droid_cww8_01", "droid_hk77_boss",
		"droid_union_sentry_01", "droid_union_sentry_02"
	};
	auto base = cast<SharedWeaponObjectTemplate*>(
		templateManager->getTemplate((basePath + "droid_probot_ranged.iff").hashCode()));
	ASSERT_NE(base, nullptr);

	for (const auto* name : names) {
		String serverPath = basePath + name + ".iff";
		String clientPath = basePath + "shared_" + name + ".iff";
		SCOPED_TRACE(name);
		auto weapon = cast<SharedWeaponObjectTemplate*>(templateManager->getTemplate(serverPath.hashCode()));
		ASSERT_NE(weapon, nullptr);
		UniqueReference<ObjectInputStream*> clientFile(templateManager->openTreFile(clientPath));
		ASSERT_NE(clientFile, nullptr);
		EXPECT_EQ(clientPath, weapon->getClientTemplateFileName());
		EXPECT_EQ(base->getAttackType(), weapon->getAttackType());
		EXPECT_EQ(base->getDamageType(), weapon->getDamageType());
		EXPECT_EQ(base->getMaxRange(), weapon->getMaxRange());
	}
}

TEST_F(LuaMobileTest, MustafarOutdoorWeaponsTest) {
	struct ExpectedWeapon {
		const char* creature;
		const char* group;
		const char* secondary;
	};
	const ExpectedWeapon entries[] = {
		{"crystal_flats_salvage_bandit_enforcer", "pirate_pistol", "pirate_pistol"},
		{"crystal_flats_salvage_bandit_king", "commando_ranged", "pirate_unarmed"},
		{"kenobi_enclave_scavenger", "imperial_pistol", "imperial_sword"},
		{"must_mining_droid_mark_01", "pirate_pistol_low_level", "pirate_carbine_low_level"},
		{"must_mining_droid_mark_02", "pirate_pistol_low_level", "pirate_carbine_low_level"},
		{"must_mining_droid_mark_03", "pirate_pistol_low_level", "pirate_carbine_low_level"},
		{"must_salvage_bandit_leader_01", "pirate_rifle", "pirate_unarmed"},
		{"mustafarian_miner", "pirate_pistol_low_level", "pirate_carbine_low_level"},
		{"mustafarian_salvage_leader", "pirate_carbine", "pirate_unarmed"},
		{"sansii", "jedi_dark", "jedi_dark_ranged"},
		{"striking_camp_miner", "rebel_carbine", "rebel_unarmed"},
		{"striking_camp_miner_chief", "commando_ranged", "rebel_unarmed"},
		{"ruins_aqualish", "pirate_pistol", "pirate_unarmed"},
		{"ruins_human", "pirate_pistol", "pirate_unarmed"},
		{"ruins_ithorian", "pirate_pistol", "pirate_unarmed"},
		{"ruins_rodian", "pirate_pistol", "pirate_unarmed"},
		{"ruins_weequay", "pirate_pistol", "pirate_unarmed"},
		{"must_salvage_bandit_01", "pirate_carbine", "none"},
		{"crystal_flats_salvage_bandit_thug", "pirate_carbine", "pirate_unarmed"}
	};
	auto creatureManager = CreatureTemplateManager::instance();
	if (creatureManager->getTemplate(entries[0].creature) == nullptr) {
		ASSERT_EQ(creatureManager->loadTemplates(), 0);
	}
	for (const auto& entry : entries) {
		SCOPED_TRACE(entry.creature);
		auto creature = creatureManager->getTemplate(entry.creature);
		ASSERT_NE(creature, nullptr);
		EXPECT_EQ(creature->getPrimaryWeapon(), String(entry.group));
		EXPECT_EQ(creature->getSecondaryWeapon(), String(entry.secondary));
		ASSERT_GT(creature->getPrimaryAttacks()->size(), 0);
		if (String(entry.creature) == "sansii") {
			EXPECT_EQ(creature->getPrimaryAttacks()->size(), 1);
			EXPECT_EQ(creature->getPrimaryAttacks()->getCommand(0), String("saber1hheadhit1"));
		}
	}
}

TEST_F(LuaMobileTest, MustafarCubeLootTemplatesTest) {
	const String basePath = "object/tangible/loot/mustafar/";
	auto checkTemplate = [&](const String& suffix) {
		String canonicalPath = basePath + "cube_loot/cube_loot_" + suffix + ".iff";
		String legacyPath = basePath + "cube/loot/cube_loot_" + suffix + ".iff";
		String clientPath = basePath + "cube_loot/shared_cube_loot_" + suffix + ".iff";
		SCOPED_TRACE(suffix.toCharArray());
		auto canonical = templateManager->getTemplate(canonicalPath.hashCode());
		auto legacy = templateManager->getTemplate(legacyPath.hashCode());
		ASSERT_NE(canonical, nullptr);
		ASSERT_NE(legacy, nullptr);
		EXPECT_TRUE(canonical->isSharedTangibleObjectTemplate());
		EXPECT_EQ(clientPath, canonical->getClientTemplateFileName());
		EXPECT_EQ(legacy->getClientTemplateFileName(), canonical->getClientTemplateFileName());
		UniqueReference<ObjectInputStream*> clientFile(templateManager->openTreFile(clientPath));
		EXPECT_NE(clientFile, nullptr);
	};

	const char lastLetters[] = {'c', 'y', 't', 'r'};
	for (int index = 0; index < 4; ++index) {
		for (char letter = 'a'; letter <= lastLetters[index]; ++letter) {
			char suffix[] = {static_cast<char>('0' + index), letter, '\0'};
			checkTemplate(suffix);
		}
	}
	for (const auto* suffix : {"imp1", "imp2", "imp3", "reb1", "reb2", "reb3"}) {
		checkTemplate(suffix);
	}
}

TEST_F(LuaMobileTest, MustafarRequiredCubeLootTest) {
	struct ExpectedLoot {
		const char* creature;
		const char* group;
		const char* item;
		const char* object;
	};
	const ExpectedLoot entries[] = {
		{"deathsting", "mustafar_deathsting_cube_group", "mustafar_deathsting_cube",
			"object/tangible/loot/mustafar/cube_loot/cube_loot_1f.iff"},
		{"cww8a_eradicator", "mustafar_eradicator_cube_group", "mustafar_eradicator_cube",
			"object/tangible/loot/mustafar/cube_loot/cube_loot_2b.iff"}
	};

	auto creatureManager = CreatureTemplateManager::instance();
	if (creatureManager->getTemplate("deathsting") == nullptr) {
		ASSERT_EQ(creatureManager->loadTemplates(), 0);
	}
	for (const auto& entry : entries) {
		SCOPED_TRACE(entry.creature);
		auto creature = creatureManager->getTemplate(entry.creature);
		ASSERT_NE(creature, nullptr);
		auto collections = creature->getLootGroups();
		ASSERT_EQ(collections->count(), 2);
		auto collection = collections->get(0);
		EXPECT_EQ(collection->getLootChance(), 10000000);
		auto groups = collection->getLootGroups();
		ASSERT_EQ(groups->count(), 1);
		EXPECT_EQ(groups->get(0)->getLootGroupName(), String(entry.group));
		EXPECT_EQ(groups->get(0)->getLootChance(), 10000000);

		auto group = lootGroupMap->getLootGroupTemplate(entry.group);
		ASSERT_NE(group, nullptr);
		EXPECT_EQ(group->getLootGroupEntryForRoll(0), String(entry.item));
		EXPECT_EQ(group->getLootGroupEntryForRoll(10000000), String(entry.item));
		auto item = lootGroupMap->getLootItemTemplate(entry.item);
		ASSERT_NE(item, nullptr);
		EXPECT_EQ(item->getDirectObjectTemplate(), String(entry.object));
		ASSERT_NE(templateManager->getTemplate(String(entry.object).hashCode()), nullptr);
	}
}

TEST_F(LuaMobileTest, MustafarDroidJunkLootTest) {
	const char* creatures[] = {
		"orf_ancient_security_drone", "orf_ancient_patrol_drone",
		"orf_ancient_sentinel_droid", "orf_ancient_guard_droid", "cww8a_eradicator", "ig106"
	};
	auto creatureManager = CreatureTemplateManager::instance();
	if (creatureManager->getTemplate(creatures[0]) == nullptr) {
		ASSERT_EQ(creatureManager->loadTemplates(), 0);
	}
	for (const auto* name : creatures) {
		SCOPED_TRACE(name);
		auto creature = creatureManager->getTemplate(name);
		ASSERT_NE(creature, nullptr);
		auto collections = creature->getLootGroups();
		int index = String(name) == "cww8a_eradicator" ? 1 : 0;
		ASSERT_EQ(collections->count(), index + 1);
		auto collection = collections->get(index);
		EXPECT_EQ(collection->getLootChance(), 10000000);
		auto groups = collection->getLootGroups();
		ASSERT_EQ(groups->count(), 1);
		EXPECT_EQ(groups->get(0)->getLootGroupName(), String("mustafar_droid_junk"));
		EXPECT_EQ(groups->get(0)->getLootChance(), 10000000);
	}

	auto group = lootGroupMap->getLootGroupTemplate("mustafar_droid_junk");
	ASSERT_NE(group, nullptr);
	ASSERT_EQ(group->size(), 4);
	for (int i = 0; i < 4; ++i) {
		EXPECT_EQ(group->getLootGroupIntEntryForRoll(i * 2500000 + 1), i);
		EXPECT_EQ(group->getLootGroupIntEntryForRoll((i + 1) * 2500000), i);
	}

	struct ExpectedItem {
		const char* name;
		const char* object;
	};
	const ExpectedItem items[] = {
		{"mustafar_droid_motivator", "small_motor_generic"},
		{"mustafar_droid_power_cell", "elect_power_unit_generic"},
		{"mustafar_droid_memory_unit", "software_module_generic"},
		{"mustafar_droid_swivel_joint", "shield_module_generic"}
	};
	for (const auto& entry : items) {
		SCOPED_TRACE(entry.name);
		bool found = false;
		for (int i = 0; i < group->size(); ++i)
			found |= group->getLootGroupEntryAt(i) == entry.name;
		EXPECT_TRUE(found);
		auto item = lootGroupMap->getLootItemTemplate(entry.name);
		ASSERT_NE(item, nullptr);
		String path = String("object/tangible/loot/npc_loot/") + entry.object + ".iff";
		EXPECT_EQ(item->getDirectObjectTemplate(), path);
		auto object = templateManager->getTemplate(path.hashCode());
		ASSERT_NE(object, nullptr);
		UniqueReference<ObjectInputStream*> clientFile(templateManager->openTreFile(object->getClientTemplateFileName()));
		EXPECT_NE(clientFile, nullptr);
	}
}

TEST_F(LuaMobileTest, MustafarInsectJunkLootTest) {
	const char* creatures[] = {
		"orf_beetle_hatchling", "orf_beetle_worker", "orf_beetle_soldier",
		"deathsting"
	};
	auto creatureManager = CreatureTemplateManager::instance();
	if (creatureManager->getTemplate(creatures[0]) == nullptr) {
		ASSERT_EQ(creatureManager->loadTemplates(), 0);
	}
	for (const auto* name : creatures) {
		SCOPED_TRACE(name);
		auto creature = creatureManager->getTemplate(name);
		ASSERT_NE(creature, nullptr);
		auto collections = creature->getLootGroups();
		int index = String(name) == "deathsting" ? 1 : 0;
		ASSERT_EQ(collections->count(), index + 1);
		auto collection = collections->get(index);
		EXPECT_EQ(collection->getLootChance(), index ? 10000000 : 5000000);
		auto groups = collection->getLootGroups();
		ASSERT_EQ(groups->count(), 1);
		EXPECT_EQ(groups->get(0)->getLootGroupName(), String("mustafar_insect_junk"));
		EXPECT_EQ(groups->get(0)->getLootChance(), 10000000);
	}

	auto group = lootGroupMap->getLootGroupTemplate("mustafar_insect_junk");
	ASSERT_NE(group, nullptr);
	ASSERT_EQ(group->size(), 3);
	EXPECT_EQ(group->getLootGroupIntEntryForRoll(1), 0);
	EXPECT_EQ(group->getLootGroupIntEntryForRoll(3333332), 0);
	EXPECT_EQ(group->getLootGroupIntEntryForRoll(3333335), 1);
	EXPECT_EQ(group->getLootGroupIntEntryForRoll(6666665), 1);
	EXPECT_EQ(group->getLootGroupIntEntryForRoll(6666669), 2);
	EXPECT_EQ(group->getLootGroupIntEntryForRoll(10000000), 2);

	struct ExpectedItem {
		const char* name;
		const char* object;
	};
	const ExpectedItem items[] = {
		{"mustafar_insect_antenna", "generic_antennae"},
		{"mustafar_insect_mandible", "mantis_arm"},
		{"mustafar_insect_eye", "generic_eye"}
	};
	for (const auto& entry : items) {
		SCOPED_TRACE(entry.name);
		bool found = false;
		for (int i = 0; i < group->size(); ++i)
			found |= group->getLootGroupEntryAt(i) == entry.name;
		EXPECT_TRUE(found);
		auto item = lootGroupMap->getLootItemTemplate(entry.name);
		ASSERT_NE(item, nullptr);
		String path = String("object/tangible/loot/creature_loot/generic/") + entry.object + ".iff";
		EXPECT_EQ(item->getDirectObjectTemplate(), path);
		auto object = templateManager->getTemplate(path.hashCode());
		ASSERT_NE(object, nullptr);
		UniqueReference<ObjectInputStream*> clientFile(templateManager->openTreFile(object->getClientTemplateFileName()));
		EXPECT_NE(clientFile, nullptr);
	}
}

TEST_F(LuaMobileTest, MustafarCreatureJunkLootTest) {
	auto creatureManager = CreatureTemplateManager::instance();
	if (creatureManager->getTemplate("xandank") == nullptr) {
		ASSERT_EQ(creatureManager->loadTemplates(), 0);
	}

	auto cobak = creatureManager->getTemplate("xandank_cobak");
	ASSERT_NE(cobak, nullptr);
	auto xandank = creatureManager->getTemplate("xandank");
	ASSERT_NE(xandank, nullptr);
	EXPECT_EQ(cobak->getCustomName(), xandank->getCustomName());
	EXPECT_EQ(cobak->getLevel(), xandank->getLevel());
	EXPECT_EQ(cobak->getBaseHAM(), xandank->getBaseHAM());
	EXPECT_EQ(cobak->getScale(), xandank->getScale());
	ASSERT_EQ(cobak->getTemplates().size(), xandank->getTemplates().size());
	ASSERT_GT(cobak->getTemplates().size(), 0);
	EXPECT_EQ(cobak->getTemplates().get(0), xandank->getTemplates().get(0));
	EXPECT_EQ(cobak->getPrimaryAttacks()->size(), xandank->getPrimaryAttacks()->size());
	auto cobakLoot = cobak->getLootGroups();
	ASSERT_EQ(cobakLoot->count(), 2);
	for (int i = 0; i < 2; ++i) {
		auto collection = cobakLoot->get(i);
		EXPECT_EQ(collection->getLootChance(), 10000000);
		auto groups = collection->getLootGroups();
		ASSERT_EQ(groups->count(), 2);
		bool foundJaw = false;
		bool foundGeneric = false;
		for (int j = 0; j < groups->count(); ++j) {
			EXPECT_EQ(groups->get(j)->getLootChance(), 5000000);
			foundJaw |= groups->get(j)->getLootGroupName() == "mustafar_xandank_jaw_group";
			foundGeneric |= groups->get(j)->getLootGroupName() == "mustafar_creature_junk";
		}
		EXPECT_TRUE(foundJaw);
		EXPECT_TRUE(foundGeneric);
	}

	auto group = lootGroupMap->getLootGroupTemplate("mustafar_creature_junk");
	ASSERT_NE(group, nullptr);
	ASSERT_EQ(group->size(), 5);
	for (int i = 0; i < 5; ++i) {
		EXPECT_EQ(group->getLootGroupIntEntryForRoll(i * 2000000 + 1), i);
		EXPECT_EQ(group->getLootGroupIntEntryForRoll((i + 1) * 2000000), i);
	}

	struct ExpectedItem {
		const char* name;
		const char* object;
	};
	const ExpectedItem items[] = {
		{"mustafar_creature_brain", "object/tangible/loot/creature_loot/generic/generic_brain.iff"},
		{"mustafar_creature_bone", "object/tangible/loot/creature_loot/generic/humanoid_arm_bone.iff"},
		{"mustafar_creature_intestines", "object/tangible/loot/creature_loot/generic/generic_stomach.iff"},
		{"mustafar_creature_hide", "object/tangible/loot/creature_loot/generic/generic_hide.iff"},
		{"mustafar_creature_blood", "object/tangible/loot/npc_loot/serum_vial_generic.iff"}
	};
	for (const auto& entry : items) {
		SCOPED_TRACE(entry.name);
		bool found = false;
		for (int i = 0; i < group->size(); ++i)
			found |= group->getLootGroupEntryAt(i) == entry.name;
		EXPECT_TRUE(found);
		auto item = lootGroupMap->getLootItemTemplate(entry.name);
		ASSERT_NE(item, nullptr);
		String path(entry.object);
		EXPECT_EQ(item->getDirectObjectTemplate(), path);
		auto object = templateManager->getTemplate(path.hashCode());
		ASSERT_NE(object, nullptr);
		UniqueReference<ObjectInputStream*> clientFile(templateManager->openTreFile(object->getClientTemplateFileName()));
		EXPECT_NE(clientFile, nullptr);
	}
}

TEST_F(LuaMobileTest, MustafarSpecificJunkLootTest) {
	struct ExpectedMobile {
		const char* name;
		const char* specific;
		const char* generic;
	};
	const ExpectedMobile creatures[] = {
		{"blistmok", "blistmok_eye", "mustafar_creature_junk"},
		{"som_kenobi_blistmok", "blistmok_eye", "mustafar_creature_junk"},
		{"jundak", "jundak_talon", "mustafar_creature_junk"},
		{"ancient_jundak", "jundak_talon", "mustafar_creature_junk"},
		{"lava_flea", "lava_flea_leg", "mustafar_insect_junk"},
		{"orf_flea_hatchling", "lava_flea_leg", "mustafar_insect_junk"},
		{"orf_flea_juvenile", "lava_flea_leg", "mustafar_insect_junk"},
		{"orf_flea_starving", "lava_flea_leg", "mustafar_insect_junk"},
		{"tanray", "tanray_tooth", "mustafar_creature_junk"},
		{"tulrus", "tulrus_horn", "mustafar_creature_junk"},
		{"som_kenobi_reunite_tulrus", "tulrus_horn", "mustafar_creature_junk"},
		{"xandank", "xandank_jaw", "mustafar_creature_junk"}
	};
	auto creatureManager = CreatureTemplateManager::instance();
	if (creatureManager->getTemplate(creatures[0].name) == nullptr) {
		ASSERT_EQ(creatureManager->loadTemplates(), 0);
	}
	for (const auto& entry : creatures) {
		SCOPED_TRACE(entry.name);
		auto creature = creatureManager->getTemplate(entry.name);
		ASSERT_NE(creature, nullptr);
		auto collections = creature->getLootGroups();
		ASSERT_EQ(collections->count(), 1);
		auto collection = collections->get(0);
		EXPECT_EQ(collection->getLootChance(), 10000000);
		auto groups = collection->getLootGroups();
		ASSERT_EQ(groups->count(), 2);
		bool foundSpecific = false;
		bool foundGeneric = false;
		for (int i = 0; i < groups->count(); ++i) {
			EXPECT_EQ(groups->get(i)->getLootChance(), 5000000);
			foundSpecific |= groups->get(i)->getLootGroupName() == String("mustafar_") + entry.specific + "_group";
			foundGeneric |= groups->get(i)->getLootGroupName() == entry.generic;
		}
		EXPECT_TRUE(foundSpecific);
		EXPECT_TRUE(foundGeneric);
	}

	struct ExpectedItem {
		const char* name;
		const char* object;
		int size;
		const char* items[4];
	};
	const ExpectedItem items[] = {
		{"blistmok_eye", "generic_eye", 4, {"mustafar_blistmok_eye", "mustafar_part_blistmok_heart", "mustafar_cube_1y", "mustafar_cube_1f"}},
		{"jundak_talon", "generic_horn", 2, {"mustafar_jundak_talon", "mustafar_cube_1g"}},
		{"lava_flea_leg", "generic_antennae", 2, {"mustafar_lava_flea_leg", "mustafar_cube_1x"}},
		{"tanray_tooth", "carnivore_tooth", 2, {"mustafar_tanray_tooth", "mustafar_cube_1p"}},
		{"tulrus_horn", "generic_horn", 4, {"mustafar_tulrus_horn", "mustafar_part_tulrus_parts", "mustafar_cube_1g", "mustafar_cube_1p"}},
		{"xandank_jaw", "carnivore_tooth", 4, {"mustafar_xandank_jaw", "mustafar_part_xandank_jaw", "mustafar_cube_1o", "mustafar_cube_1x"}}
	};
	for (const auto& entry : items) {
		SCOPED_TRACE(entry.name);
		String name = String("mustafar_") + entry.name;
		auto group = lootGroupMap->getLootGroupTemplate(name + "_group");
		ASSERT_NE(group, nullptr);
		ASSERT_EQ(group->size(), entry.size);
		for (int i = 0; i < entry.size; ++i) {
			EXPECT_EQ(group->getLootGroupIntEntryForRoll(i * (10000000 / entry.size) + 1), i);
			EXPECT_EQ(group->getLootGroupIntEntryForRoll((i + 1) * (10000000 / entry.size)), i);
			auto branchItem = lootGroupMap->getLootItemTemplate(group->getLootGroupEntryAt(i));
			ASSERT_NE(branchItem, nullptr);
			auto branchObject = templateManager->getTemplate(branchItem->getDirectObjectTemplate().hashCode());
			ASSERT_NE(branchObject, nullptr);
			bool found = false;
			for (int j = 0; j < entry.size; ++j)
				found |= group->getLootGroupEntryAt(i) == entry.items[j];
			EXPECT_TRUE(found);
		}
		auto item = lootGroupMap->getLootItemTemplate(name);
		ASSERT_NE(item, nullptr);
		String path = String("object/tangible/loot/creature_loot/generic/") + entry.object + ".iff";
		EXPECT_EQ(item->getDirectObjectTemplate(), path);
		auto object = templateManager->getTemplate(path.hashCode());
		ASSERT_NE(object, nullptr);
		UniqueReference<ObjectInputStream*> clientFile(templateManager->openTreFile(object->getClientTemplateFileName()));
		EXPECT_NE(clientFile, nullptr);
	}
}

TEST_F(LuaMobileTest, MustafarNamedCreatureCubeLootTest) {
	struct ExpectedMobile {
		const char* name;
		const char* suffix;
		const char* generic;
	};
	const ExpectedMobile creatures[] = {
		{"ash_scale", "1y", "mustafar_creature_junk"},
		{"blistmok_shrieker", "1f", "mustafar_creature_junk"},
		{"blistmok_trampler", "1y", "mustafar_creature_junk"},
		{"cinderclaw", "1p", "mustafar_creature_junk"},
		{"jundak_devourer", "1g", "mustafar_creature_junk"},
		{"xandank_onyx_plated", "1o", "mustafar_creature_junk"},
		{"xandank_patriarch", "1x", "mustafar_creature_junk"},
		{"lava_flea_smoldering", "1x", "mustafar_insect_junk"},
		{"scorching_terror", "1o", "mustafar_insect_junk"},
		{"tremor_foot", "1g", "mustafar_creature_junk"},
		{"tulrus_magma_drenched", "1p", "mustafar_creature_junk"}
	};
	auto creatureManager = CreatureTemplateManager::instance();
	if (creatureManager->getTemplate(creatures[0].name) == nullptr) {
		ASSERT_EQ(creatureManager->loadTemplates(), 0);
	}
	for (const auto& entry : creatures) {
		SCOPED_TRACE(entry.name);
		auto creature = creatureManager->getTemplate(entry.name);
		ASSERT_NE(creature, nullptr);
		auto collections = creature->getLootGroups();
		ASSERT_EQ(collections->count(), 1);
		auto collection = collections->get(0);
		EXPECT_EQ(collection->getLootChance(), 10000000);
		auto groups = collection->getLootGroups();
		ASSERT_EQ(groups->count(), 2);
		String cube = String("mustafar_creature_cube_") + entry.suffix;
		bool foundCube = false;
		bool foundGeneric = false;
		for (int i = 0; i < groups->count(); ++i) {
			EXPECT_EQ(groups->get(i)->getLootChance(), 5000000);
			foundCube |= groups->get(i)->getLootGroupName() == cube;
			foundGeneric |= groups->get(i)->getLootGroupName() == entry.generic;
		}
		EXPECT_TRUE(foundCube);
		EXPECT_TRUE(foundGeneric);
		auto group = lootGroupMap->getLootGroupTemplate(cube);
		ASSERT_NE(group, nullptr);
		ASSERT_EQ(group->size(), 1);
		EXPECT_EQ(group->getLootGroupEntryAt(0), String("mustafar_cube_") + entry.suffix);
	}
}

TEST_F(LuaMobileTest, MustafarHumanoidLootTest) {
	struct ExpectedMobile {
		const char* name;
		const char* cubeGroup;
		int rolls;
		int lootChance;
	};
	const ExpectedMobile creatures[] = {
		{"coyn_trooper", "mustafar_coyn_cubes", 1, 10000000},
		{"coyn_shock", "mustafar_coyn_cubes", 1, 10000000},
		{"coyn_commando", "mustafar_coyn_cubes", 1, 10000000},
		{"storm_lord_guard", "mustafar_storm_cubes", 1, 10000000},
		{"storm_lord_minion", "mustafar_storm_cubes", 1, 10000000},
		{"storm_lord_touched", "mustafar_storm_cubes", 1, 10000000},
		{"blackguard", "mustafar_blackguard_cubes", 2, 10000000},
		{"blackguard_elite", "mustafar_blackguard_cubes", 2, 10000000},
		{"blackguard_wilder", "mustafar_blackguard_cubes", 2, 10000000},
		{"kenobi_enclave_scavenger", nullptr, 1, 10000000},
		{"mustafarian_miner", nullptr, 1, 10000000},
		{"som_mustafarian_phantom_bandit", nullptr, 1, 10000000},
		{"striking_camp_miner", nullptr, 1, 10000000},
		{"striking_camp_miner_chief", nullptr, 1, 10000000},
		{"crystal_flats_salvage_bandit_enforcer", "mustafar_mustafarian_bandit_cubes", 1, 10000000},
		{"must_salvage_bandit_leader_01", "mustafar_mustafarian_bandit_cubes", 1, 10000000},
		{"treasure_hunter_guard", "mustafar_treasure_cubes", 2, 10000000},
		{"treasure_hunter_merc", "mustafar_treasure_cubes", 2, 10000000},
		{"treasure_hunter_protector", "mustafar_treasure_cubes", 2, 10000000},
		{"ruins_aqualish", "mustafar_ruins_cubes", 1, 10000000},
		{"ruins_human", "mustafar_ruins_cubes", 1, 10000000},
		{"ruins_ithorian", "mustafar_ruins_cubes", 1, 10000000},
		{"ruins_rodian", "mustafar_ruins_cubes", 1, 10000000},
		{"ruins_weequay", "mustafar_ruins_cubes", 1, 10000000},
		{"must_salvage_bandit_01", nullptr, 1, 10000000},
		{"crystal_flats_salvage_bandit_thug", "mustafar_mustafarian_bandit_cubes", 1, 10000000}
	};
	auto creatureManager = CreatureTemplateManager::instance();
	if (creatureManager->getTemplate(creatures[0].name) == nullptr) {
		ASSERT_EQ(creatureManager->loadTemplates(), 0);
	}
	for (const auto& entry : creatures) {
		SCOPED_TRACE(entry.name);
		auto creature = creatureManager->getTemplate(entry.name);
		ASSERT_NE(creature, nullptr);
		auto collections = creature->getLootGroups();
		ASSERT_EQ(collections->count(), entry.rolls);
		for (int i = 0; i < entry.rolls; ++i) {
			auto collection = collections->get(i);
			EXPECT_EQ(collection->getLootChance(), entry.lootChance);
			auto groups = collection->getLootGroups();
			ASSERT_EQ(groups->count(), entry.cubeGroup == nullptr ? 1 : 2);
			bool foundNpc = false;
			bool foundCube = entry.cubeGroup == nullptr;
			for (int j = 0; j < groups->count(); ++j) {
				auto group = groups->get(j);
				if (group->getLootGroupName() == "mustafar_npc_junk") {
					foundNpc = true;
					EXPECT_EQ(group->getLootChance(), entry.cubeGroup == nullptr ? 10000000 : 5000000);
				} else if (entry.cubeGroup != nullptr && group->getLootGroupName() == entry.cubeGroup) {
					foundCube = true;
					EXPECT_EQ(group->getLootChance(), 5000000);
				}
			}
			EXPECT_TRUE(foundNpc);
			EXPECT_TRUE(foundCube);
		}
	}

	auto bandit = creatureManager->getTemplate("must_salvage_bandit_01");
	auto thug = creatureManager->getTemplate("crystal_flats_salvage_bandit_thug");
	ASSERT_NE(bandit, nullptr);
	ASSERT_NE(thug, nullptr);
	EXPECT_EQ(thug->getCustomName(), bandit->getCustomName());
	EXPECT_EQ(thug->getLevel(), bandit->getLevel());
	EXPECT_EQ(thug->getBaseHAM(), bandit->getBaseHAM());
	EXPECT_EQ(thug->getScale(), bandit->getScale());
	ASSERT_EQ(thug->getTemplates().size(), bandit->getTemplates().size());
	ASSERT_GT(thug->getTemplates().size(), 0);
	EXPECT_EQ(thug->getTemplates().get(0), bandit->getTemplates().get(0));

	auto treasure = lootGroupMap->getLootGroupTemplate("mustafar_treasure_cubes");
	ASSERT_NE(treasure, nullptr);
	ASSERT_EQ(treasure->size(), 2);
	EXPECT_EQ(treasure->getLootGroupEntryForRoll(1), String("mustafar_cube_1h"));
	EXPECT_EQ(treasure->getLootGroupEntryForRoll(6666666), String("mustafar_cube_1h"));
	EXPECT_EQ(treasure->getLootGroupEntryForRoll(6666668), String("mustafar_cube_1q"));
	EXPECT_EQ(treasure->getLootGroupEntryForRoll(10000000), String("mustafar_cube_1q"));

	const char* groups[] = {
		"mustafar_npc_junk", "mustafar_coyn_cubes",
		"mustafar_blackguard_cubes", "mustafar_storm_cubes"
	};
	const char* items[][4] = {
		{"mustafar_npc_mining_tool", "mustafar_npc_onyx_jewelry", "mustafar_npc_lava_tongs", "mustafar_npc_lava_rock"},
		{"mustafar_cube_1b", "mustafar_cube_1k", "mustafar_cube_1t", "mustafar_cube_2d"},
		{"mustafar_cube_1a", "mustafar_cube_1j", "mustafar_cube_1s", "mustafar_cube_1q"},
		{"mustafar_cube_1c", "mustafar_cube_1l", "mustafar_cube_1u", "mustafar_cube_2h"}
	};
	for (int groupIndex = 0; groupIndex < 4; ++groupIndex) {
		auto name = groups[groupIndex];
		SCOPED_TRACE(name);
		auto group = lootGroupMap->getLootGroupTemplate(name);
		ASSERT_NE(group, nullptr);
		ASSERT_EQ(group->size(), 4);
		for (int i = 0; i < 4; ++i) {
			EXPECT_EQ(group->getLootGroupIntEntryForRoll(i * 2500000 + 1), i);
			EXPECT_EQ(group->getLootGroupIntEntryForRoll((i + 1) * 2500000), i);
			auto item = lootGroupMap->getLootItemTemplate(group->getLootGroupEntryAt(i));
			ASSERT_NE(item, nullptr);
			auto object = templateManager->getTemplate(item->getDirectObjectTemplate().hashCode());
			ASSERT_NE(object, nullptr);
			UniqueReference<ObjectInputStream*> clientFile(templateManager->openTreFile(object->getClientTemplateFileName()));
			EXPECT_NE(clientFile, nullptr);
		}
		for (const auto* expected : items[groupIndex]) {
			bool found = false;
			for (int i = 0; i < group->size(); ++i)
				found |= group->getLootGroupEntryAt(i) == expected;
			EXPECT_TRUE(found) << expected;
		}
	}
	const char* npcObjects[] = {
		"installation_repair_device_generic", "jewelry_ear_s12", "clamp_generic", "rock_generic"
	};
	for (int i = 0; i < 4; ++i) {
		auto item = lootGroupMap->getLootItemTemplate(items[0][i]);
		ASSERT_NE(item, nullptr);
		EXPECT_EQ(item->getDirectObjectTemplate(),
			String("object/tangible/loot/npc_loot/") + npcObjects[i] + ".iff");
	}
	for (int groupIndex = 1; groupIndex < 4; ++groupIndex) {
		for (const auto* name : items[groupIndex]) {
			auto item = lootGroupMap->getLootItemTemplate(name);
			ASSERT_NE(item, nullptr);
			String suffix = String(name).subString(14);
			EXPECT_EQ(item->getDirectObjectTemplate(),
				String("object/tangible/loot/mustafar/cube_loot/cube_loot_") + suffix + ".iff");
		}
	}
}

TEST_F(LuaMobileTest, MustafarOutdoorBossLootTest) {
	struct ExpectedMobile {
		const char* name;
		const char* first;
		const char* second;
		int rolls;
		int chance;
	};
	const ExpectedMobile creatures[] = {
		{"voakar_duset", "mustafar_voakar_duset_cubes", "mustafar_npc_junk", 1, 10000000},
		{"sansii", "mustafar_sansii_cubes", "mustafar_sansii_reward", 2, 10000000},
		{"col_narl", "mustafar_narl_cubes", nullptr, 2, 5000000},
		{"lislot_bloodscar", "mustafar_lislot_cubes", nullptr, 2, 5000000},
		{"ruins_leader", "mustafar_ruins_leader_cubes", nullptr, 1, 10000000}
	};
	auto creatureManager = CreatureTemplateManager::instance();
	if (creatureManager->getTemplate(creatures[0].name) == nullptr) {
		ASSERT_EQ(creatureManager->loadTemplates(), 0);
	}
	for (const auto& entry : creatures) {
		SCOPED_TRACE(entry.name);
		auto creature = creatureManager->getTemplate(entry.name);
		ASSERT_NE(creature, nullptr);
		auto collections = creature->getLootGroups();
		ASSERT_EQ(collections->count(), entry.rolls);
		for (int i = 0; i < entry.rolls; ++i) {
			auto collection = collections->get(i);
			EXPECT_EQ(collection->getLootChance(), entry.chance);
			auto groups = collection->getLootGroups();
			ASSERT_EQ(groups->count(), entry.second == nullptr ? 1 : 2);
			bool foundFirst = false;
			bool foundSecond = entry.second == nullptr;
			for (int j = 0; j < groups->count(); ++j) {
				EXPECT_EQ(groups->get(j)->getLootChance(), entry.second == nullptr ? 10000000 : 5000000);
				foundFirst |= groups->get(j)->getLootGroupName() == entry.first;
				if (entry.second != nullptr)
					foundSecond |= groups->get(j)->getLootGroupName() == entry.second;
			}
			EXPECT_TRUE(foundFirst);
			EXPECT_TRUE(foundSecond);
		}
	}

	auto storm = creatureManager->getTemplate("storm_lord");
	ASSERT_NE(storm, nullptr);
	auto collections = storm->getLootGroups();
	ASSERT_EQ(collections->count(), 3);
	for (int i = 0; i < collections->count(); ++i) {
		auto collection = collections->get(i);
		EXPECT_NEAR(collection->getLootChance(), 8333333, 1);
		auto groups = collection->getLootGroups();
		ASSERT_EQ(groups->count(), 1);
		EXPECT_EQ(groups->get(0)->getLootGroupName(), String("mustafar_storm_lord_roll"));
		EXPECT_EQ(groups->get(0)->getLootChance(), 10000000);
	}

	auto group = lootGroupMap->getLootGroupTemplate("mustafar_storm_lord_roll");
	ASSERT_NE(group, nullptr);
	ASSERT_EQ(group->size(), 4);
	int cumulative = 0;
	for (int i = 0; i < group->size(); ++i) {
		auto name = group->getLootGroupEntryAt(i);
		int weight = name.beginsWith("mustafar_cube_") ? 3000000 : 2000000;
		EXPECT_EQ(group->getLootGroupIntEntryForRoll(cumulative + 1), i);
		cumulative += weight;
		EXPECT_EQ(group->getLootGroupIntEntryForRoll(cumulative), i);
	}
	EXPECT_EQ(cumulative, 10000000);
}

TEST_F(LuaMobileTest, MustafarInteriorRewardsTest) {
	auto creatureManager = CreatureTemplateManager::instance();
	if (creatureManager->getTemplate("sherkar") == nullptr) {
		ASSERT_EQ(creatureManager->loadTemplates(), 0);
	}
	struct ExpectedMobile {
		const char* name;
		const char* group;
		int chance;
	};
	const ExpectedMobile factory[] = {
		{"working_devistator", "mustafar_devistator_cube", 10000000},
		{"working_doom_bringer", "mustafar_doom_rewards", 10000000},
		{"working_super_repair_droid", "mustafar_engineer_rewards", 10000000}
	};
	for (const auto& entry : factory) {
		SCOPED_TRACE(entry.name);
		auto mobile = creatureManager->getTemplate(entry.name);
		ASSERT_NE(mobile, nullptr);
		auto collections = mobile->getLootGroups();
		ASSERT_EQ(collections->count(), 1);
		auto collection = collections->get(0);
		EXPECT_EQ(collection->getLootChance(), entry.chance);
		ASSERT_EQ(collection->getLootGroups()->count(), 1);
		EXPECT_EQ(collection->getLootGroups()->get(0)->getLootGroupName(), String(entry.group));
		EXPECT_EQ(collection->getLootGroups()->get(0)->getLootChance(), 10000000);
	}
	const ExpectedMobile ancient[] = {
		{"orf_ancient_tulrus", "mustafar_ancient_tulrus_cube", 10000000},
		{"orf_ancient_xandank", "mustafar_ancient_xandank_cube", 10000000}
	};
	for (const auto& entry : ancient) {
		SCOPED_TRACE(entry.name);
		auto mobile = creatureManager->getTemplate(entry.name);
		ASSERT_NE(mobile, nullptr);
		auto collections = mobile->getLootGroups();
		ASSERT_EQ(collections->count(), 1);
		auto collection = collections->get(0);
		EXPECT_EQ(collection->getLootChance(), 10000000);
		auto groups = collection->getLootGroups();
		ASSERT_EQ(groups->count(), 2);
		bool foundCube = false;
		bool foundGeneric = false;
		for (int i = 0; i < groups->count(); ++i) {
			EXPECT_EQ(groups->get(i)->getLootChance(), 5000000);
			foundCube |= groups->get(i)->getLootGroupName() == entry.group;
			foundGeneric |= groups->get(i)->getLootGroupName() == "mustafar_creature_junk";
		}
		EXPECT_TRUE(foundCube);
		EXPECT_TRUE(foundGeneric);
	}
	auto creature = creatureManager->getTemplate("sherkar");
	ASSERT_NE(creature, nullptr);
	auto collections = creature->getLootGroups();
	ASSERT_EQ(collections->count(), 2);
	for (int i = 0; i < 2; ++i) {
		auto collection = collections->get(i);
		EXPECT_EQ(collection->getLootChance(), 10000000);
		auto groups = collection->getLootGroups();
		ASSERT_EQ(groups->count(), 1);
		EXPECT_EQ(groups->get(0)->getLootGroupName(), String("mustafar_sherkar_rewards"));
		EXPECT_EQ(groups->get(0)->getLootChance(), 10000000);
	}

	struct ExpectedGroup {
		const char* name;
		int count;
		const char* items[11];
	};
	const ExpectedGroup rewards[] = {
		{"mustafar_sherkar_rewards", 11, {
			"mustafar_malevolent_flamethrower",
			"mustafar_malevolent_bowcaster", "mustafar_malevolent_pistol",
			"mustafar_malevolent_knuckler", "mustafar_malevolent_sword",
			"mustafar_malevolent_heavy_sword", "mustafar_malevolent_lance",
			"mustafar_stimulation_collar", "mustafar_cube_3n", "mustafar_cube_3o",
			"mustafar_old_republic_saber_readout"
		}},
		{"mustafar_doom_rewards", 5, {
			"mustafar_doom_scatter", "mustafar_doom_dp23", "mustafar_doom_sword",
			"mustafar_doom_psg_schematic", "mustafar_cube_3c"
		}},
		{"mustafar_engineer_rewards", 3, {
			"mustafar_engineer_pistol", "mustafar_engineer_sword", "mustafar_cube_3d"
		}},
		{"mustafar_devistator_cube", 3, {
			"mustafar_devastator_lava_cannon", "mustafar_devastator_acid_launcher", "mustafar_cube_3j"
		}},
		{"mustafar_ancient_tulrus_cube", 1, {"mustafar_cube_2p"}},
		{"mustafar_ancient_xandank_cube", 1, {"mustafar_cube_2q"}},
		{"mustafar_trial_foreman_rewards", 7, {
			"mustafar_foreman_carbine", "mustafar_foreman_polearm",
			"mustafar_foreman_armorsmith_ring", "mustafar_foreman_weaponsmith_ring",
			"mustafar_foreman_cooling_spray", "mustafar_foreman_sprint_stim", "mustafar_cube_3b"
		}}
	};
	for (const auto& entry : rewards) {
		SCOPED_TRACE(entry.name);
		auto group = lootGroupMap->getLootGroupTemplate(entry.name);
		ASSERT_NE(group, nullptr);
		ASSERT_EQ(group->size(), entry.count);
		int cumulative = 0;
		for (int i = 0; i < entry.count; ++i) {
			int weight = 10000000 / entry.count;
			if (group->getLootGroupEntryAt(i) == entry.items[entry.count - 1])
				weight += 10000000 % entry.count;
			EXPECT_EQ(group->getLootGroupIntEntryForRoll(cumulative + 1), i);
			cumulative += weight;
			EXPECT_EQ(group->getLootGroupIntEntryForRoll(cumulative), i);
			bool found = false;
			for (int j = 0; j < entry.count; ++j)
				found |= group->getLootGroupEntryAt(i) == entry.items[j];
			EXPECT_TRUE(found);
			auto item = lootGroupMap->getLootItemTemplate(group->getLootGroupEntryAt(i));
			ASSERT_NE(item, nullptr);
			auto object = templateManager->getTemplate(item->getDirectObjectTemplate().hashCode());
			ASSERT_NE(object, nullptr);
			UniqueReference<ObjectInputStream*> clientFile(templateManager->openTreFile(object->getClientTemplateFileName()));
			EXPECT_NE(clientFile, nullptr);
		}
		EXPECT_EQ(cumulative, 10000000);
	}
	struct ExpectedObject {
		const char* name;
		const char* path;
	};
	const ExpectedObject objects[] = {
		{"mustafar_malevolent_bowcaster", "object/weapon/ranged/carbine/ep3/mustafar_malevolent_bowcaster.iff"},
		{"mustafar_stimulation_collar", "object/tangible/loot/generic/usable/mustafar_synaptic_stimulation_collar.iff"},
		{"mustafar_old_republic_saber_readout", "object/tangible/loot/loot/schematic/mustafar_old_republic_saber_schematic.iff"},
		{"mustafar_malevolent_flamethrower", "object/weapon/ranged/heavy/som_republic_flamer_generic.iff"},
		{"mustafar_devastator_lava_cannon", "object/weapon/ranged/heavy/som_lava_cannon_generic.iff"},
		{"mustafar_devastator_acid_launcher", "object/weapon/ranged/heavy/heavy_acid_beam_static.iff"},
		{"mustafar_doom_dp23", "object/weapon/ranged/rifle/mustafar_doom_dp23.iff"},
		{"mustafar_doom_psg_schematic", "object/tangible/loot/loot/schematic/mustafar_old_republic_psg_schematic.iff"},
		{"mustafar_engineer_pistol", "object/weapon/ranged/pistol/mustafar_engineer_pistol.iff"},
		{"mustafar_engineer_sword", "object/weapon/melee/2h_sword/som_2h_sword_tulrus_generic.iff"}
	};
	for (const auto& entry : objects) {
		SCOPED_TRACE(entry.name);
		auto item = lootGroupMap->getLootItemTemplate(entry.name);
		ASSERT_NE(item, nullptr);
		EXPECT_EQ(item->getDirectObjectTemplate(), String(entry.path));
	}
	auto psgItem = lootGroupMap->getLootItemTemplate("mustafar_doom_psg_schematic");
	ASSERT_NE(psgItem, nullptr);
	auto psg = dynamic_cast<LootSchematicTemplate*>(templateManager->getTemplate(psgItem->getDirectObjectTemplate().hashCode()));
	ASSERT_NE(psg, nullptr);
	EXPECT_EQ(psg->getTargetDraftSchematic(), String("object/draft_schematic/armor/shield_generator_personal_old_republic.iff"));
	EXPECT_EQ(psg->getTargetUseCount(), 25);
	EXPECT_TRUE(psg->getRequiredSkill().isEmpty());
	auto saberItem = lootGroupMap->getLootItemTemplate("mustafar_old_republic_saber_readout");
	ASSERT_NE(saberItem, nullptr);
	auto saber = dynamic_cast<LootSchematicTemplate*>(templateManager->getTemplate(saberItem->getDirectObjectTemplate().hashCode()));
	ASSERT_NE(saber, nullptr);
	EXPECT_EQ(saber->getTargetDraftSchematic(), String("object/draft_schematic/weapon/lightsaber_two_handed_gen4_must.iff"));
	EXPECT_EQ(saber->getTargetUseCount(), 1);
	EXPECT_EQ(saber->getRequiredSkill(), String("force_discipline_light_saber_novice"));
	auto saberRecipe = dynamic_cast<DraftSchematicObjectTemplate*>(templateManager->getTemplate(saber->getTargetDraftSchematic().hashCode()));
	ASSERT_NE(saberRecipe, nullptr);
	EXPECT_EQ(saberRecipe->getAssemblySkill(), String("jedi_saber_assembly"));
	auto craftedSaber = templateManager->getTemplate(saberRecipe->getTanoCRC());
	ASSERT_NE(craftedSaber, nullptr);
	UniqueReference<ObjectInputStream*> saberClient(templateManager->openTreFile(craftedSaber->getClientTemplateFileName()));
	EXPECT_NE(saberClient, nullptr);
	ASSERT_GT(saberRecipe->getResourceTypes()->size(), 0);
	ASSERT_EQ(saberRecipe->getResourceTypes()->size(), saberRecipe->getResourceQuantities()->size());
	for (int i = 0; i < saberRecipe->getResourceTypes()->size(); ++i) {
		EXPECT_GT(saberRecipe->getResourceQuantities()->get(i), 0);
		const auto& resource = saberRecipe->getResourceTypes()->get(i);
		if (resource.beginsWith("object/")) {
			UniqueReference<ObjectInputStream*> ingredientClient(templateManager->openTreFile(resource));
			EXPECT_NE(ingredientClient, nullptr) << resource.toCharArray();
		}
	}

	struct ExpectedWeapon {
		const char* item;
		const char* base;
		const char* client;
	};
	const ExpectedWeapon weapons[] = {
		{"mustafar_malevolent_flamethrower", "object/weapon/ranged/rifle/rifle_flame_thrower.iff",
			"object/weapon/ranged/heavy/shared_som_republic_flamer_generic.iff"},
		{"mustafar_devastator_lava_cannon", "object/weapon/ranged/rifle/rifle_flame_thrower.iff",
			"object/weapon/ranged/heavy/shared_som_lava_cannon_generic.iff"},
		{"mustafar_devastator_acid_launcher", "object/weapon/ranged/rifle/rifle_acid_beam.iff",
			"object/weapon/ranged/heavy/shared_heavy_acid_beam_static.iff"}
	};
	for (const auto& entry : weapons) {
		SCOPED_TRACE(entry.item);
		auto item = lootGroupMap->getLootItemTemplate(entry.item);
		ASSERT_NE(item, nullptr);
		auto weapon = dynamic_cast<SharedWeaponObjectTemplate*>(templateManager->getTemplate(item->getDirectObjectTemplate().hashCode()));
		auto base = dynamic_cast<SharedWeaponObjectTemplate*>(templateManager->getTemplate(String(entry.base).hashCode()));
		ASSERT_NE(weapon, nullptr);
		ASSERT_NE(base, nullptr);
		EXPECT_EQ(weapon->getClientTemplateFileName(), String(entry.client));
		EXPECT_EQ(weapon->getAttackType(), base->getAttackType());
		EXPECT_EQ(weapon->getDamageType(), base->getDamageType());
		EXPECT_EQ(weapon->getWeaponType(), base->getWeaponType());
		EXPECT_EQ(weapon->getWeaponEffect(), base->getWeaponEffect());
		EXPECT_EQ(weapon->getWeaponEffectIndex(), base->getWeaponEffectIndex());
		EXPECT_EQ(weapon->getMinDamage(), base->getMinDamage());
		EXPECT_EQ(weapon->getMaxDamage(), base->getMaxDamage());
		EXPECT_FLOAT_EQ(weapon->getAttackSpeed(), base->getAttackSpeed());
		EXPECT_EQ(weapon->getUseCount(), base->getUseCount());
		Reference<WeaponObject*> instance = new WeaponObject();
		instance->loadTemplateData(weapon);
		EXPECT_TRUE(instance->isSpecialHeavyWeapon());
		EXPECT_FALSE(instance->isHeavyWeapon());
		EXPECT_EQ(instance->getUseCount(), 0);
		EXPECT_EQ(instance->isHeavyAcidRifle(), String(entry.item) == "mustafar_devastator_acid_launcher");
		EXPECT_EQ(instance->isFlameThrower(), String(entry.item) != "mustafar_devastator_acid_launcher");
		ASSERT_EQ(weapon->getCertificationsRequired()->size(), base->getCertificationsRequired()->size());
		for (int i = 0; i < base->getCertificationsRequired()->size(); ++i)
			EXPECT_EQ(weapon->getCertificationsRequired()->get(i), base->getCertificationsRequired()->get(i));
	}
}

TEST_F(LuaMobileTest, MustafarDynamicBossRewardsTest) {
	auto creatures = CreatureTemplateManager::instance();
	if (creatures->getTemplate("som_dark_jedi_boss") == nullptr) {
		ASSERT_EQ(creatures->loadTemplates(), 0);
	}
	struct Boss {
		const char* name;
		const char* group;
		int chance;
	};
	for (const auto& boss : {
			Boss{"som_link_lava_beetle_foreman", "mustafar_trial_foreman_rewards", 8750000},
			Boss{"som_dark_jedi_boss", "mustafar_sinistros_reward", 10000000}}) {
		SCOPED_TRACE(boss.name);
		auto mobile = creatures->getTemplate(boss.name);
		ASSERT_NE(mobile, nullptr);
		auto collections = mobile->getLootGroups();
		ASSERT_EQ(collections->count(), 1);
		auto collection = collections->get(0);
		EXPECT_EQ(collection->getLootChance(), boss.chance);
		auto groups = collection->getLootGroups();
		ASSERT_EQ(groups->count(), 1);
		EXPECT_EQ(groups->get(0)->getLootGroupName(), String(boss.group));
		EXPECT_EQ(groups->get(0)->getLootChance(), 10000000);
	}
	const char* rewards[][2] = {
		{"mustafar_foreman_carbine", "object/weapon/ranged/carbine/mustafar_foreman_carbine.iff"},
		{"mustafar_foreman_polearm", "object/weapon/melee/polearm/som_lance_obsidian_generic.iff"},
		{"mustafar_foreman_armorsmith_ring", "object/tangible/wearables/ring/ring_s01.iff"},
		{"mustafar_foreman_weaponsmith_ring", "object/tangible/wearables/ring/ring_s02.iff"},
		{"mustafar_foreman_cooling_spray", "object/tangible/loot/generic/usable/large_dispersal_unit_generic_lt_4.iff"},
		{"mustafar_foreman_sprint_stim", "object/tangible/loot/generic/usable/stim_a_generic_lt_4.iff"},
		{"mustafar_cube_3b", "object/tangible/loot/mustafar/cube_loot/cube_loot_3b.iff"},
		{"mustafar_item_tow_schematic_vehicle_02_01", "object/tangible/deed/vehicle_deed/landspeeder_lava_skiff_deed.iff"}
	};
	for (const auto& reward : rewards) {
		SCOPED_TRACE(reward[0]);
		auto item = lootGroupMap->getLootItemTemplate(reward[0]);
		ASSERT_NE(item, nullptr);
		EXPECT_EQ(item->getDirectObjectTemplate(), String(reward[1]));
		auto object = templateManager->getTemplate(item->getDirectObjectTemplate().hashCode());
		ASSERT_NE(object, nullptr);
		UniqueReference<ObjectInputStream*> client(templateManager->openTreFile(object->getClientTemplateFileName()));
		EXPECT_NE(client, nullptr);
	}
}

TEST_F(LuaMobileTest, MustafarForemanRingSkillModsTest) {
	struct Ring {
		const char* alias;
		const char* path;
		const char* skill;
	};
	const Ring rings[] = {
		{"mustafar_foreman_armorsmith_ring", "object/tangible/wearables/ring/ring_s01.iff", "armor_assembly"},
		{"mustafar_foreman_weaponsmith_ring", "object/tangible/wearables/ring/ring_s02.iff", "weapon_assembly"}
	};
	for (const auto& entry : rings) {
		SCOPED_TRACE(entry.alias);
		auto item = lootGroupMap->getLootItemTemplate(entry.alias);
		ASSERT_NE(item, nullptr);
		EXPECT_EQ(item->getDirectObjectTemplate(), String(entry.path));
		auto mods = item->getSkillMods();
		ASSERT_EQ(mods->size(), 1);
		EXPECT_EQ(mods->get(String(entry.skill)), 10);
		auto ringTemplate = dynamic_cast<SharedTangibleObjectTemplate*>(templateManager->getTemplate(String(entry.path).hashCode()));
		ASSERT_NE(ringTemplate, nullptr);
		EXPECT_EQ(ringTemplate->getSkillMods()->size(), 0);
		Reference<WearableObject*> ring = new WearableObject();
		Locker locker(ring);
		ring->loadTemplateData(ringTemplate);
		for (int i = 0; i < mods->size(); ++i)
			ring->addSkillMod(SkillModManager::WEARABLE, mods->elementAt(i).getKey(), mods->elementAt(i).getValue(), false);
		EXPECT_EQ(ring->getWearableSkillMods()->get(String(entry.skill)), 10);
		Reference<CreatureObject*> player = new CreatureObject();
		Locker playerLocker(player, ring);
		player->initializeContainerObjectsMap();
		ring->_setObjectID(1);
		player->getSlottedObjects()->put("ring", ring.get());
		ring->applySkillModsTo(player);
		EXPECT_EQ(player->getSkillMod(entry.skill), 10);
		Reference<WearableObject*> other = new WearableObject();
		Locker otherLocker(other, player);
		other->loadTemplateData(ringTemplate);
		other->_setObjectID(2);
		other->addSkillMod(SkillModManager::WEARABLE, entry.skill, 20, false);
		player->getSlottedObjects()->put("other", other.get());
		other->applySkillModsTo(player);
		EXPECT_EQ(player->getSkillModOfType(entry.skill, SkillModManager::WEARABLE), 30);
		EXPECT_EQ(player->getSkillMod(entry.skill), 25);
		player->getSlottedObjects()->drop("ring");
		ring->removeSkillModsFrom(player);
		EXPECT_EQ(player->getSkillMod(entry.skill), 20);
		player->getSlottedObjects()->drop("other");
		other->removeSkillModsFrom(player);
		EXPECT_EQ(player->getSkillMod(entry.skill), 0);
	}
}

TEST_F(LuaMobileTest, MustafarNamedRobesAndSandalsTest) {
	struct Robe {
		const char* alias;
		const char* path;
		int colour;
		VectorMap<String, int> mods;
	};
	Robe robes[] = {
		{"mustafar_item_jedi_robe_04_01", "object/tangible/wearables/robe/mustafar_cloak_of_the_kursk.iff", 4, {}},
		{"mustafar_item_jedi_robe_04_02", "object/tangible/wearables/robe/mustafar_robes_of_the_storm_caller.iff", 3, {}}
	};
	for (auto& robe : robes) {
		robe.mods.put("jedi_force_power_max", 250);
		robe.mods.put("jedi_force_power_regen", 10);
	}
	robes[0].mods.put("saber_block", 1);
	robes[1].mods.put("onehandlightsaber_accuracy", 2);
	robes[1].mods.put("twohandlightsaber_accuracy", 2);
	robes[1].mods.put("polearmlightsaber_accuracy", 2);

	auto generic = dynamic_cast<SharedTangibleObjectTemplate*>(templateManager->getTemplate(String("object/tangible/wearables/robe/robe_s05.iff").hashCode()));
	ASSERT_NE(generic, nullptr);
	EXPECT_EQ(generic->getSkillMods()->size(), 0);
	EXPECT_EQ(generic->getEquipHealthBonus(), 0);
	EXPECT_EQ(generic->getEquipActionBonus(), 0);

	for (auto& robe : robes) {
		SCOPED_TRACE(robe.alias);
		auto item = lootGroupMap->getLootItemTemplate(robe.alias);
		ASSERT_NE(item, nullptr);
		EXPECT_EQ(item->getDirectObjectTemplate(), String(robe.path));
		ASSERT_EQ(item->getCustomizationStringNames()->size(), 1);
		EXPECT_EQ(item->getCustomizationStringNames()->get(0), String("/private/index_color_1"));
		ASSERT_EQ(item->getCustomizationValues()->size(), 1);
		ASSERT_EQ(item->getCustomizationValues()->get(0).size(), 1);
		EXPECT_EQ(item->getCustomizationValues()->get(0).get(0), robe.colour);

		auto reward = dynamic_cast<SharedTangibleObjectTemplate*>(templateManager->getTemplate(String(robe.path).hashCode()));
		ASSERT_NE(reward, nullptr);
		EXPECT_EQ(reward->getClientTemplateFileName(), generic->getClientTemplateFileName());
		EXPECT_EQ(reward->getGameObjectType(), static_cast<uint32>(SceneObjectType::CLOAK));
		ASSERT_NE(reward->getPlayerRaces(), nullptr);
		ASSERT_EQ(reward->getPlayerRaces()->size(), generic->getPlayerRaces()->size());
		for (int i = 0; i < generic->getPlayerRaces()->size(); ++i)
			EXPECT_EQ(reward->getPlayerRaces()->get(i), generic->getPlayerRaces()->get(i));
		ASSERT_EQ(reward->getSkillMods()->size(), robe.mods.size());
		for (int i = 0; i < robe.mods.size(); ++i)
			EXPECT_EQ(reward->getSkillMods()->get(robe.mods.elementAt(i).getKey()), robe.mods.elementAt(i).getValue());
		EXPECT_EQ(reward->getEquipHealthBonus(), 400);
		EXPECT_EQ(reward->getEquipActionBonus(), 100);
		ASSERT_EQ(reward->getCertificationsRequired().size(), 1);
		EXPECT_EQ(reward->getCertificationsRequired().get(0), String("force_title_jedi_rank_02"));
		EXPECT_TRUE(reward->isJediRobe());
		EXPECT_EQ(reward->getAttributeListComponent(), String("JediRobeAttributeListComponent"));
	}

	auto sandals = lootGroupMap->getLootItemTemplate("mustafar_item_tow_shoes_03_01");
	ASSERT_NE(sandals, nullptr);
	EXPECT_EQ(sandals->getDirectObjectTemplate(), String("object/tangible/wearables/shoes/shoes_s07.iff"));
	auto mods = sandals->getSkillMods();
	ASSERT_EQ(mods->size(), 1);
	EXPECT_EQ(mods->get(String("slope_move")), 15);
	auto shoeTemplate = templateManager->getTemplate(sandals->getDirectObjectTemplate().hashCode());
	ASSERT_NE(shoeTemplate, nullptr);
	Reference<WearableObject*> shoes = new WearableObject();
	Locker locker(shoes);
	shoes->loadTemplateData(shoeTemplate);
	shoes->_setObjectID(1);
	shoes->addSkillMod(SkillModManager::WEARABLE, "slope_move", mods->get(String("slope_move")), false);
	Reference<CreatureObject*> player = new CreatureObject();
	Locker playerLocker(player, shoes);
	player->initializeContainerObjectsMap();
	player->getSlottedObjects()->put("shoes", shoes.get());
	shoes->applySkillModsTo(player);
	EXPECT_EQ(player->getSkillMod("slope_move"), 15);
	player->getSlottedObjects()->drop("shoes");
	shoes->removeSkillModsFrom(player);
	EXPECT_EQ(player->getSkillMod("slope_move"), 0);
}

TEST_F(LuaMobileTest, MustafarTrialWeaponProfilesTest) {
	struct Reward {
		const char* alias;
		const char* path;
		const char* sourcePath;
		const char* donorPath;
	};
	const Reward rewards[] = {
		{"mustafar_foreman_carbine", "object/weapon/ranged/carbine/mustafar_foreman_carbine.iff",
			"object/weapon/ranged/carbine/som_carbine_republic_sfor_generic.iff",
			"object/weapon/ranged/carbine/carbine_cdef.iff"},
		{"mustafar_doom_dp23", "object/weapon/ranged/rifle/mustafar_doom_dp23.iff",
			"object/weapon/ranged/rifle/som_rifle_dp23_generic.iff",
			"object/weapon/ranged/rifle/rifle_dlt20a.iff"},
		{"mustafar_engineer_pistol", "object/weapon/ranged/pistol/mustafar_engineer_pistol.iff",
			"object/weapon/ranged/pistol/pistol_kyd21_generic.iff",
			"object/weapon/ranged/pistol/pistol_de_10.iff"}
	};
	auto expectModifiers = [](const Vector<String>* actual, const Vector<String>* expected) {
		ASSERT_EQ(actual->size(), expected->size());
		for (int i = 0; i < expected->size(); ++i)
			EXPECT_EQ(actual->get(i), expected->get(i));
	};
	for (const auto& reward : rewards) {
		SCOPED_TRACE(reward.alias);
		auto item = lootGroupMap->getLootItemTemplate(reward.alias);
		ASSERT_NE(item, nullptr);
		EXPECT_EQ(item->getDirectObjectTemplate(), String(reward.path));
		auto profile = dynamic_cast<SharedWeaponObjectTemplate*>(templateManager->getTemplate(String(reward.path).hashCode()));
		auto source = dynamic_cast<SharedWeaponObjectTemplate*>(templateManager->getTemplate(String(reward.sourcePath).hashCode()));
		auto donor = dynamic_cast<SharedWeaponObjectTemplate*>(templateManager->getTemplate(String(reward.donorPath).hashCode()));
		ASSERT_NE(profile, nullptr);
		ASSERT_NE(source, nullptr);
		ASSERT_NE(donor, nullptr);
		EXPECT_EQ(profile->getClientTemplateFileName(), source->getClientTemplateFileName());
		ASSERT_NE(profile->getPlayerRaces(), nullptr);
		ASSERT_NE(source->getPlayerRaces(), nullptr);
		ASSERT_EQ(profile->getPlayerRaces()->size(), source->getPlayerRaces()->size());
		for (int i = 0; i < source->getPlayerRaces()->size(); ++i)
			EXPECT_EQ(profile->getPlayerRaces()->get(i), source->getPlayerRaces()->get(i));
		EXPECT_EQ(profile->getAttackType(), donor->getAttackType());
		EXPECT_EQ(profile->getDamageType(), donor->getDamageType());
		EXPECT_EQ(profile->getArmorPiercing(), donor->getArmorPiercing());
		EXPECT_EQ(profile->getXpType(), donor->getXpType());
		expectModifiers(profile->getCertificationsRequired(), donor->getCertificationsRequired());
		expectModifiers(profile->getCreatureAccuracyModifiers(), donor->getCreatureAccuracyModifiers());
		expectModifiers(profile->getSpeedModifiers(), donor->getSpeedModifiers());
		EXPECT_EQ(profile->getMinDamage(), donor->getMinDamage());
		EXPECT_EQ(profile->getMaxDamage(), donor->getMaxDamage());
		EXPECT_FLOAT_EQ(profile->getAttackSpeed(), donor->getAttackSpeed());
		UniqueReference<ObjectInputStream*> clientFile(templateManager->openTreFile(profile->getClientTemplateFileName()));
		EXPECT_NE(clientFile, nullptr);
		Reference<WeaponObject*> weapon = new WeaponObject();
		Locker locker(weapon);
		weapon->loadTemplateData(profile);
		EXPECT_EQ(weapon->getGameObjectType(), donor->getGameObjectType());
		Reference<WeaponObject*> donorWeapon = new WeaponObject();
		Locker donorLocker(donorWeapon, weapon);
		donorWeapon->loadTemplateData(donor);
		EXPECT_EQ(weapon->getWeaponBitmask(), donorWeapon->getWeaponBitmask());
		EXPECT_EQ(weapon->getUseCount(), 0);
	}
}

TEST_F(LuaMobileTest, MustafarFinaleChoiceRewardMappingsTest) {
	const char* rewards[][3] = {
		{"mustafar_finale_retaliation_shard", "object/tangible/loot/generic/usable/jedi_relic_01_generic.iff", "mustafar_finale_retaliation_reward"},
		{"mustafar_finale_lair_crystal", "object/tangible/loot/mustafar/lava_crystal_click.iff", "mustafar_finale_lair_crystal_reward"}
	};
	for (const auto& reward : rewards) {
		SCOPED_TRACE(reward[0]);
		auto item = lootGroupMap->getLootItemTemplate(reward[0]);
		ASSERT_NE(item, nullptr);
		EXPECT_EQ(item->getDirectObjectTemplate(), String(reward[1]));
		auto object = templateManager->getTemplate(item->getDirectObjectTemplate().hashCode());
		ASSERT_NE(object, nullptr);
		UniqueReference<ObjectInputStream*> client(templateManager->openTreFile(object->getClientTemplateFileName()));
		EXPECT_NE(client, nullptr);
		auto group = lootGroupMap->getLootGroupTemplate(reward[2]);
		ASSERT_NE(group, nullptr);
		ASSERT_EQ(group->size(), 1);
		EXPECT_EQ(group->getLootGroupEntryAt(0), String(reward[0]));
		EXPECT_EQ(group->getLootGroupIntEntryForRoll(1), 0);
		EXPECT_EQ(group->getLootGroupIntEntryForRoll(10000000), 0);
	}
}

TEST_F(LuaMobileTest, MustafarMalevolentWeaponProfilesTest) {
	struct Reward {
		const char* suffix;
		const char* source;
		const char* analogue;
	};
	const Reward rewards[] = {
		{"bowcaster", "ranged/carbine/ep3/carbine_wookiee_bowcaster_generic", "ranged/carbine/carbine_laser"},
		{"pistol", "ranged/pistol/pistol_renegade_generic", "ranged/pistol/pistol_de_10"},
		{"knuckler", "melee/special/blacksun_razor_generic", "melee/special/vibroknuckler"},
		{"sword", "melee/sword/som_sword_obsidian_generic", "melee/sword/sword_blade_ryyk"},
		{"heavy_sword", "melee/2h_sword/som_2h_sword_massassi", "melee/2h_sword/2h_sword_scythe"},
		{"lance", "melee/polearm/lance_kashyyk_generic", "melee/polearm/polearm_vibro_axe"}
	};
	Lua lua;
	lua.init();
	auto expectModifiers = [](const Vector<String>* actual, const Vector<String>* expected) {
		ASSERT_EQ(actual->size(), expected->size());
		for (int i = 0; i < expected->size(); ++i)
			EXPECT_EQ(actual->get(i), expected->get(i));
	};
	for (const auto& reward : rewards) {
		SCOPED_TRACE(reward.suffix);
		auto item = lootGroupMap->getLootItemTemplate("mustafar_malevolent_" + String(reward.suffix));
		ASSERT_NE(item, nullptr);
		const String analoguePath = "object/weapon/" + String(reward.analogue) + ".iff";
		auto profile = dynamic_cast<SharedWeaponObjectTemplate*>(templateManager->getTemplate(item->getDirectObjectTemplate().hashCode()));
		auto analogue = dynamic_cast<SharedWeaponObjectTemplate*>(templateManager->getTemplate(analoguePath.hashCode()));
		auto source = dynamic_cast<SharedWeaponObjectTemplate*>(templateManager->getTemplate(("object/weapon/" + String(reward.source) + ".iff").hashCode()));
		ASSERT_NE(profile, nullptr);
		ASSERT_NE(analogue, nullptr);
		ASSERT_NE(source, nullptr);
		EXPECT_NE(item->getDirectObjectTemplate(), "object/weapon/" + String(reward.source) + ".iff");
		EXPECT_EQ(profile->getClientTemplateFileName(), source->getClientTemplateFileName());
		EXPECT_EQ(profile->getAttackType(), analogue->getAttackType());
		EXPECT_EQ(profile->getDamageType(), analogue->getDamageType());
		EXPECT_EQ(profile->getArmorPiercing(), analogue->getArmorPiercing());
		EXPECT_EQ(profile->getXpType(), analogue->getXpType());
		expectModifiers(profile->getCreatureAccuracyModifiers(), analogue->getCreatureAccuracyModifiers());
		expectModifiers(profile->getSpeedModifiers(), analogue->getSpeedModifiers());
		expectModifiers(profile->getDamageModifiers(), analogue->getDamageModifiers());
		expectModifiers(profile->getCertificationsRequired(), analogue->getCertificationsRequired());
		EXPECT_EQ(profile->getWeaponEffect(), source->getWeaponEffect());
		EXPECT_EQ(profile->getWeaponEffectIndex(), source->getWeaponEffectIndex());
		EXPECT_EQ(profile->getMinDamage(), analogue->getMinDamage());
		EXPECT_EQ(profile->getMaxDamage(), analogue->getMaxDamage());
		EXPECT_FLOAT_EQ(profile->getAttackSpeed(), analogue->getAttackSpeed());

		ASSERT_TRUE(lua.runString("baseline = {directObjectTemplate = \"" + analoguePath +
			"\", minimumLevel = 0, maximumLevel = -1, craftingValues = {}}"));
		LuaObject baselineData = lua.getGlobalObject("baseline");
		LootItemTemplate baseline("malevolent_analogue");
		baseline.readObject(&baselineData);
		auto expectedAttributes = baseline.getAttributesMapCopy();
		auto actualAttributes = item->getAttributesMapCopy();
		ASSERT_EQ(actualAttributes.getSize(), expectedAttributes.getSize());
		for (int i = 0; i < expectedAttributes.getSize(); ++i) {
			const String& attribute = expectedAttributes.getAttribute(i);
			EXPECT_FLOAT_EQ(actualAttributes.getMinValue(attribute), expectedAttributes.getMinValue(attribute));
			EXPECT_FLOAT_EQ(actualAttributes.getMaxValue(attribute), expectedAttributes.getMaxValue(attribute));
		}
		Reference<WeaponObject*> weapon = new WeaponObject();
		Locker locker(weapon);
		weapon->loadTemplateData(profile);
		EXPECT_EQ(weapon->getGameObjectType(), analogue->getGameObjectType());
		EXPECT_EQ(weapon->getUseCount(), 0);
		for (int level : {1, 90}) {
			LootValues values(item, level, 1.f);
			weapon->updateCraftingValues(&values, true);
			EXPECT_GT(weapon->getMinDamage(), 0);
			EXPECT_GE(weapon->getMaxDamage(), weapon->getMinDamage());
			EXPECT_LT(weapon->getMaxDamage(), 1000);
			EXPECT_GT(weapon->getAttackSpeed(), 0.f);
			EXPECT_GT(weapon->getHealthAttackCost(), 0);
			EXPECT_GT(weapon->getActionAttackCost(), 0);
			EXPECT_GT(weapon->getMindAttackCost(), 0);
		}
	}
}

TEST_F(LuaMobileTest, MustafarSynapticStimulationCollarTest) {
	auto item = lootGroupMap->getLootItemTemplate("mustafar_stimulation_collar");
	ASSERT_NE(item, nullptr);
	auto collarTemplate = templateManager->getTemplate(item->getDirectObjectTemplate().hashCode());
	auto generic = templateManager->getTemplate(String("object/tangible/loot/generic/usable/slave_collar_generic.iff").hashCode());
	ASSERT_NE(collarTemplate, nullptr);
	ASSERT_NE(generic, nullptr);
	EXPECT_EQ(collarTemplate->getClientTemplateFileName(), generic->getClientTemplateFileName());
	EXPECT_NE(collarTemplate->getObjectMenuComponent(), generic->getObjectMenuComponent());

	Reference<CreatureObject*> player = new CreatureObject();
	Reference<PlayerObject*> ghost = new PlayerObject();
	Reference<TangibleObject*> collar = new TangibleObject();
	Locker playerLocker(player);
	Locker collarLocker(collar, player);
	player->setContainerComponent("ContainerComponent");
	player->initializeContainerObjectsMap();
	ghost->initializeContainerObjectsMap();
	player->getSlottedObjects()->put("ghost", ghost.get());
	player->setPosture(CreaturePosture::UPRIGHT, false, false);
	collar->loadTemplateData(collarTemplate);
	collar->initializeContainerObjectsMap();
	collar->createObjectMenuComponent();
	auto component = dynamic_cast<SynapticStimulationCollarMenuComponent*>(collar->getObjectMenuComponent());
	ASSERT_NE(component, nullptr);
	const uint32 buffCRC = STRING_HASHCODE("towMafosaMezImmune");

	EXPECT_NE(component->handleObjectMenuSelect(collar, player, 20), 0);
	EXPECT_FALSE(player->hasBuff(buffCRC));
	collar->setParent(player);
	player->setPosture(CreaturePosture::KNOCKEDDOWN, false, false);
	EXPECT_NE(component->handleObjectMenuSelect(collar, player, 20), 0);
	EXPECT_FALSE(player->hasBuff(buffCRC));
	EXPECT_TRUE(ghost->getScreenPlayData("synaptic_stimulation_collar", "next_use").isEmpty());
	player->setPosture(CreaturePosture::UPRIGHT, false, false);

	const uint64 before = Time().getMiliTime();
	ASSERT_EQ(component->handleObjectMenuSelect(collar, player, 20), 0);
	const uint64 after = Time().getMiliTime();
	Reference<Buff*> buff = player->getBuff(buffCRC);
	ASSERT_NE(buff, nullptr);
	EXPECT_FLOAT_EQ(buff->getBuffDuration(), 20.f);
	EXPECT_EQ(player->getSkillMod("private_knockdown_immunity"), 1);
	EXPECT_EQ(collar->getUseCount(), 0);
	auto knockdown = dynamic_cast<CombatQueueCommand*>(list->getSlashCommand("knockdownattack"));
	ASSERT_NE(knockdown, nullptr);
	ASSERT_GT(knockdown->getStateEffects()->size(), 0);
	ASSERT_EQ(knockdown->getStateEffect(CommandEffect::KNOCKDOWN).getEffectType(), CommandEffect::KNOCKDOWN);
	Reference<CreatureObject*> attacker = new CreatureObject();
	Locker attackerLocker(attacker, player);
	player->updateKnockdownRecovery();
	player->setPosture(CreaturePosture::CROUCHED, false, false);
	CreatureAttackData knockdownData("", knockdown, player->getObjectID());
	DefenderHitList hitList;
	CollarCombatManagerTestAccess combatManager;
	combatManager.applyStates(attacker, player, &hitList, knockdownData);
	EXPECT_EQ(player->getPosture(), CreaturePosture::CROUCHED);
	player->setPosture(CreaturePosture::UPRIGHT, false, false);
	const String stored = ghost->getScreenPlayData("synaptic_stimulation_collar", "next_use");
	const uint64 ready = Long::unsignedvalueOf(stored);
	EXPECT_GE(ready, before + 1800000);
	EXPECT_LE(ready, after + 1800000);
	ObjectOutputStream serialized;
	ghost->writeObject(&serialized);
	ObjectInputStream record(serialized.getBuffer(), serialized.size());
	VectorMap<String, String> savedData;
	ASSERT_TRUE(Serializable::getVariable(STRING_HASHCODE("PlayerObject.screenPlayData"), &savedData, &record));
	EXPECT_EQ(savedData.get("synaptic_stimulation_collar_next_use"), stored);
	EXPECT_NE(component->handleObjectMenuSelect(collar, player, 20), 0);
	EXPECT_EQ(player->getBuff(buffCRC), buff.get());

	Reference<BuffDurationEvent*> expiry = new BuffDurationEvent(player, buff);
	expiry->run();
	EXPECT_FALSE(player->hasBuff(buffCRC));
	EXPECT_EQ(player->getSkillMod("private_knockdown_immunity"), 0);
	EXPECT_NE(component->handleObjectMenuSelect(collar, player, 20), 0);
	EXPECT_EQ(ghost->getScreenPlayData("synaptic_stimulation_collar", "next_use"), stored);

	// A fresh creature has no transient cooldowns, but the character's persisted reuse still applies.
	Reference<CreatureObject*> reloaded = new CreatureObject();
	Reference<PlayerObject*> reloadedGhost = new PlayerObject();
	reloadedGhost->initializeContainerObjectsMap();
	reloadedGhost->setScreenPlayData("synaptic_stimulation_collar", "next_use", savedData.get("synaptic_stimulation_collar_next_use"));
	Locker reloadedLocker(reloaded, player);
	reloaded->setContainerComponent("ContainerComponent");
	reloaded->initializeContainerObjectsMap();
	reloaded->getSlottedObjects()->put("ghost", reloadedGhost.get());
	reloaded->setPosture(CreaturePosture::UPRIGHT, false, false);
	Reference<TangibleObject*> secondCollar = new TangibleObject();
	Locker secondLocker(secondCollar, reloaded);
	secondCollar->loadTemplateData(collarTemplate);
	secondCollar->initializeContainerObjectsMap();
	secondCollar->setParent(reloaded);
	EXPECT_NE(component->handleObjectMenuSelect(secondCollar, reloaded, 20), 0);
	EXPECT_FALSE(reloaded->hasBuff(buffCRC));

	ghost->setScreenPlayData("synaptic_stimulation_collar", "next_use", "invalid");
	EXPECT_NE(component->handleObjectMenuSelect(collar, player, 20), 0);
	EXPECT_FALSE(player->hasBuff(buffCRC));
	ghost->setScreenPlayData("synaptic_stimulation_collar", "next_use", String::valueOf(Time().getMiliTime() - 1));
	ASSERT_EQ(component->handleObjectMenuSelect(collar, player, 20), 0);
	EXPECT_TRUE(player->hasBuff(buffCRC));
	player->removeBuff(buffCRC);
	collar->setParent(nullptr);
	secondCollar->setParent(nullptr);
	player->getSlottedObjects()->drop("ghost");
	reloaded->getSlottedObjects()->drop("ghost");
}

TEST_F(LuaMobileTest, MustafarWeaponSplashCommandsTest) {
	const char* sourceWeapons[] = {
		"object/weapon/ranged/heavy/som_lava_cannon_generic.iff",
		"object/weapon/ranged/heavy/heavy_acid_beam_static.iff"
	};
	for (const auto* path : sourceWeapons) {
		SCOPED_TRACE(path);
		auto weaponTemplate = templateManager->getTemplate(String(path).hashCode());
		ASSERT_NE(weaponTemplate, nullptr);
		Reference<WeaponObject*> weapon = new WeaponObject();
		weapon->loadTemplateData(weaponTemplate);
		const char* singles[] = {"attack", "flamesingle1", "fireacidsingle1"};
		for (const auto* name : singles) {
			SCOPED_TRACE(name);
			auto command = dynamic_cast<CombatQueueCommand*>(list->getSlashCommand(name));
			ASSERT_NE(command, nullptr);
			CreatureAttackData original("", command, 0);
			CreatureAttackData splash(original);
			ASSERT_TRUE(splash.applyWeaponSplash(weapon));
			EXPECT_TRUE(splash.isSplashDamage());
			EXPECT_EQ(splash.getAreaRange(), 10);
			EXPECT_FALSE(original.isSplashDamage());
			EXPECT_EQ(splash.getDamageMultiplier(), original.getDamageMultiplier());
			EXPECT_EQ(splash.getDotEffects(), original.getDotEffects());
			EXPECT_FALSE(command->isAreaAction());
			EXPECT_FALSE(command->isConeAction());
			EXPECT_FALSE(splash.applyWeaponSplash(weapon));
		}
		const char* excluded[] = {"flamecone1", "fireacidcone1", "fireheavyweapon", "forcelightningsingle1"};
		for (const auto* name : excluded) {
			SCOPED_TRACE(name);
			auto command = dynamic_cast<CombatQueueCommand*>(list->getSlashCommand(name));
			ASSERT_NE(command, nullptr);
			CreatureAttackData data("", command, 0);
			const bool originalSplash = data.isSplashDamage();
			const int originalRadius = data.getAreaRange();
			EXPECT_FALSE(data.applyWeaponSplash(weapon));
			EXPECT_EQ(data.isSplashDamage(), originalSplash);
			EXPECT_EQ(data.getAreaRange(), originalRadius);
		}
		auto command = dynamic_cast<CombatQueueCommand*>(list->getSlashCommand("attack"));
		ASSERT_NE(command, nullptr);
		CreatureAttackData stateData("", command, 0);
		stateData.setVariable("poolsToDamage", "0");
		EXPECT_FALSE(stateData.applyWeaponSplash(weapon));
		CreatureAttackData noDamageData("", command, 0);
		noDamageData.setVariable("damageMultiplier", "0");
		EXPECT_FALSE(noDamageData.applyWeaponSplash(weapon));
	}
	auto command = dynamic_cast<CombatQueueCommand*>(list->getSlashCommand("attack"));
	ASSERT_NE(command, nullptr);
	const char* ordinaryWeapons[] = {
		"object/weapon/ranged/rifle/rifle_acid_beam.iff",
		"object/weapon/ranged/rifle/rifle_flame_thrower.iff",
		"object/weapon/ranged/heavy/heavy_acid_beam.iff",
		"object/weapon/ranged/heavy/som_republic_flamer_generic.iff"
	};
	for (const auto* path : ordinaryWeapons) {
		SCOPED_TRACE(path);
		auto weaponTemplate = templateManager->getTemplate(String(path).hashCode());
		ASSERT_NE(weaponTemplate, nullptr);
		Reference<WeaponObject*> weapon = new WeaponObject();
		weapon->loadTemplateData(weaponTemplate);
		CreatureAttackData data("", command, 0);
		EXPECT_FALSE(data.applyWeaponSplash(weapon));
	}
}

TEST_F(LuaMobileTest, MustafarWeaponSplashTargetsTest) {
	Reference<ZoneServer*> zoneServer = new ZoneServer(ConfigManager::instance());
	Reference<ZoneProcessServer*> processServer = new ZoneProcessServer(zoneServer);
	Reference<GroundZone*> zone = new GroundZone(processServer, "splash_test_zone");
	auto command = dynamic_cast<CombatQueueCommand*>(list->getSlashCommand("attack"));
	ASSERT_NE(command, nullptr);
	const char* paths[] = {
		"object/weapon/ranged/heavy/som_lava_cannon_generic.iff",
		"object/weapon/ranged/heavy/heavy_acid_beam_static.iff"
	};
	for (const auto* path : paths) {
		SCOPED_TRACE(path);
		auto weaponTemplate = templateManager->getTemplate(String(path).hashCode());
		ASSERT_NE(weaponTemplate, nullptr);
		Reference<WeaponObject*> weapon = new WeaponObject();
		weapon->loadTemplateData(weaponTemplate);
		CreatureAttackData data("", command, 0);
		ASSERT_TRUE(data.applyWeaponSplash(weapon));

		Reference<CreatureObject*> attacker = new CreatureObject();
		attacker->setGameObjectType(SceneObjectType::CREATURE);
		Reference<TangibleObject*> primary = new TangibleObject();
		Reference<CloseObjectsVector*> objects = new CloseObjectsVector();
		Reference<TangibleObject*> targets[5];
		SceneObject* participants[] = {attacker, primary};
		for (int i = 0; i < 2; ++i) {
			participants[i]->_setObjectID(i + 1);
			participants[i]->setContainerComponent("ContainerComponent");
			participants[i]->initializeContainerObjectsMap();
			participants[i]->setZone(zone);
			participants[i]->setCloseObjects(objects);
			objects->put(participants[i]);
		}
		attacker->initializePosition(0, 0, 0);
		primary->initializePosition(weapon->getMaxRange(), 0, 0);
		const float offsets[] = {9.99f, 10.0f, 10.01f, -float(weapon->getMaxRange()) + 1.0f, 5.0f};
		for (int i = 0; i < 5; ++i) {
			targets[i] = new TangibleObject();
			Locker targetLocker(targets[i]);
			targets[i]->_setObjectID(i + 3);
			targets[i]->setContainerComponent("ContainerComponent");
			targets[i]->initializeContainerObjectsMap();
			targets[i]->setZone(zone);
			targets[i]->setCloseObjects(objects);
			targets[i]->setPvpStatusBitmask(i == 4 ? 0 : ObjectFlag::ATTACKABLE, false);
			targets[i]->setInNoCombatArea(false);
			targets[i]->initializePosition(weapon->getMaxRange() + offsets[i], 0, 0);
			objects->put(targets[i].get());
		}
		Locker locker(attacker);
		auto defenders = CombatManager::instance()->getAreaTargets(attacker, weapon, primary, data);
		EXPECT_EQ(defenders->size(), 2);
		EXPECT_TRUE(defenders->contains(targets[0]));
		EXPECT_TRUE(defenders->contains(targets[1]));
		EXPECT_FALSE(defenders->contains(targets[2]));
		EXPECT_FALSE(defenders->contains(targets[3]));
		EXPECT_FALSE(defenders->contains(targets[4]));
		EXPECT_FALSE(defenders->contains(primary));
		EXPECT_FALSE(defenders->contains(attacker.get()));
		attacker->removeDefenders();
		objects->removeAll();
		for (auto* participant : participants) {
			participant->setCloseObjects(nullptr);
			participant->setZone(nullptr);
		}
		for (auto& target : targets) {
			target->setCloseObjects(nullptr);
			target->setZone(nullptr);
		}
	}
}

TEST_F(LuaMobileTest, LuaLootGroupsTest) {

	// Verify loot group map loaded
	ASSERT_EQ(LootGroupMap::ERROR_CODE, 0);

	// Test Loot Items
	HashTableIterator<String, Reference<LootItemTemplate*> > itemIter = lootGroupMap->itemTemplates.iterator();
	while (itemIter.hasNext()) {

		LootItemTemplate* lootItemTemplate = itemIter.next();
		String itemTemplateName( lootItemTemplate->getTemplateName().toCharArray() );

		// Make sure that no loot items have the same name as a loot group
		EXPECT_FALSE( lootGroupMap->lootGroupExists(itemTemplateName) ) << "Loot item " << std::string(itemTemplateName.toCharArray()) << " has the same name as a loot group.";

		// Verify that directObjectTemplate is valid
		String directObjectTemplate = lootItemTemplate->getDirectObjectTemplate();
		SharedObjectTemplate* templateObject = templateManager->getTemplate(directObjectTemplate.hashCode());
		EXPECT_TRUE( templateObject != nullptr && templateObject->isSharedTangibleObjectTemplate() ) << "directObjectTemplate is invalid in loot item " << std::string(itemTemplateName.toCharArray());
	}

	// Test Loot Groups
	HashTableIterator<String, Reference<LootGroupTemplate*> > iter = lootGroupMap->groupTemplates.iterator();
	while (iter.hasNext()) {

		LootGroupTemplate* lootGroupTemplate = iter.next();
		String groupTemplateName( lootGroupTemplate->getTemplateName().toCharArray() );

		// Verify that group is not empty
		EXPECT_TRUE( lootGroupTemplate->getLootGroupEntryForRoll(-1).length() > 0 ) << "No entries in loot group: " << std::string(groupTemplateName.toCharArray());

		// Check loot group to make sure their chances total correctly
		EXPECT_GT( lootGroupTemplate->getLootGroupEntryForRoll(10000000).length(), 0 ) << "Item total chance is less than 10000000: " << std::string(groupTemplateName.toCharArray());
		EXPECT_EQ( lootGroupTemplate->getLootGroupEntryForRoll(10000001).length(), 0 ) << "Item total chance is greater than 10000000: " << std::string(groupTemplateName.toCharArray());

		// Check that all loot group entries are valid
		for( int i = 0; i < lootGroupTemplate->size(); i++ ){

			Vector<String> parentGroups;
			parentGroups.add(groupTemplateName);

			String entryName = lootGroupTemplate->getLootGroupEntryAt(i);

			checkLootGroupEntryRecursive(entryName, &parentGroups);
		}

	}

}

TEST_F(LuaMobileTest, LuaSpawnManagerTest) {
	Vector<String> zoneNames;
	zoneNames.add("corellia");
	zoneNames.add("dantooine");
	zoneNames.add("dathomir");
	zoneNames.add("endor");
	zoneNames.add("lok");
	zoneNames.add("naboo");
	zoneNames.add("rori");
	zoneNames.add("talus");
	zoneNames.add("tatooine");
	zoneNames.add("yavin4");

	zoneNames.add("kashyyyk");
	zoneNames.add("kashyyyk_hunting");
	zoneNames.add("kashyyyk_rryatt_trail");
	zoneNames.add("kashyyyk_south_dungeons");
	zoneNames.add("kashyyyk_north_dungeons");
	zoneNames.add("kashyyyk_pob_dungeons");
	zoneNames.add("kashyyyk_dead_forest");
	zoneNames.add("mustafar");
	zoneNames.add("tanaab");
	zoneNames.add("chandrila");
	zoneNames.add("hoth");
	zoneNames.add("mandalore");
	zoneNames.add("kaas");

	Lua* lua = new Lua();
	lua->init();

	for (int i = 0; i < zoneNames.size(); i++) {
		// Verify regions
		lua->runFile("scripts/managers/planet/" + zoneNames.get(i) + "_regions.lua");

		LuaObject regions = lua->getGlobalObject(zoneNames.get(i) + "_regions");

		ASSERT_TRUE( regions.isValidTable() ) << "Regions table in " << zoneNames.get(i).toCharArray() << " spawn manager is invalid.";

		for (int j = 1; j <= regions.getTableSize(); ++j) {
			lua_rawgeti(regions.getLuaState(), -1, j);
			LuaObject region(regions.getLuaState());

			ASSERT_TRUE( region.isValidTable() ) << "Invalid region table #" << String::valueOf(j).toCharArray() << " in " << zoneNames.get(i).toCharArray() << "_regions.";

			String area = region.getStringAt(1);
			int tier = region.getIntAt(5);

			if (tier & Region::WORLDSPAWNAREA) {
				EXPECT_TRUE( tier & Region::SPAWNAREA ) << "World spawn area " << std::string(area.toCharArray()) << " on planet " << std::string(zoneNames.get(i).toCharArray()) << " is not a spawn area.";
			}

			if (tier & Region::SPAWNAREA) {
				LuaObject spawnGroups = region.getObjectAt(6);

				ASSERT_TRUE( spawnGroups.isValidTable() ) << "Invalid spawnGroups table in spawn area " << std::string(area.toCharArray()) << " in " << zoneNames.get(i).toCharArray() << "_regions.";

				for (int k = 1; k <= spawnGroups.getTableSize(); k++) {
					String group = spawnGroups.getStringAt(k);

					EXPECT_TRUE( CreatureTemplateManager::instance()->getSpawnGroup(group.hashCode()) != nullptr ) << "Spawn group " << std::string(group.toCharArray()) << " for spawn area " << std::string(area.toCharArray()) << " on planet " << std::string(zoneNames.get(i).toCharArray()) << " does not exist.";
				}

				spawnGroups.pop();
			}

			region.pop();
		}

		regions.pop();
	}

	delete lua;
}
