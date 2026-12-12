#include "gtest/gtest.h"

#include "conf/ConfigManager.h"
#include "server/zone/objects/creature/VehicleObject.h"
#include "server/zone/objects/manufactureschematic/craftingvalues/CraftingValues.h"
#include "server/zone/objects/tangible/deed/vehicle/VehicleDeed.h"
#include "server/zone/packets/scene/AttributeListMessage.h"
#include "templates/creature/VehicleObjectTemplate.h"
#include "templates/manager/DataArchiveStore.h"
#include "templates/manager/TemplateCRCMap.h"
#include "templates/manager/TemplateManager.h"

namespace server {
namespace zone {
namespace objects {
namespace creature {
namespace test {

class VehicleTest : public ::testing::Test {
protected:
	Reference<VehicleObjectTemplate*> vehicleTemplate;

	void SetUp() {
		ASSERT_TRUE(ConfigManager::instance()->loadConfigData());

		vehicleTemplate = new VehicleObjectTemplate();
		Vector<int> baseHAM;
		for (int i = 0; i < 9; ++i)
			baseHAM.add(100);
		vehicleTemplate->setBaseHAM(baseHAM);

		// What a vehicle's shared template holds
		Lua lua;
		lua.init();
		ASSERT_TRUE(lua.runString("vehicle = { speed = {21.91, 9}, acceleration = {9.91, 2.91}, slopeModPercent = 0.5, slopeModAngle = 26 }"));
		LuaObject data = lua.getGlobalObject("vehicle");
		vehicleTemplate->readObject(&data);
		data.pop();
	}

	Reference<VehicleObject*> makeVehicle() {
		Reference<VehicleObject*> vehicle = new VehicleObject();
		Locker locker(vehicle);
		vehicle->loadTemplateData(vehicleTemplate);
		return vehicle;
	}

	static int hitPointsOf(VehicleDeed* deed) {
		return deed->getHitPoints();
	}
};

TEST_F(VehicleTest, DeedWithoutHitPointsKeepsTheDefault) {
	Reference<VehicleDeed*> deed = new VehicleDeed();
	Locker locker(deed);
	CraftingValues values; // a loot item with craftingValues = {}
	deed->updateCraftingValues(&values, true);
	EXPECT_EQ(hitPointsOf(deed), (int) VehicleObject::DEFAULTHITPOINTS);
}

TEST_F(VehicleTest, DeedKeepsItsCraftedHitPoints) {
	Reference<VehicleDeed*> deed = new VehicleDeed();
	Locker locker(deed);
	CraftingValues values;
	values.addExperimentalAttribute("hit_points", "", 1000, 3000, 0, false, 0);
	values.setCurrentValue("hit_points", 2400);
	deed->updateCraftingValues(&values, true);
	EXPECT_EQ(hitPointsOf(deed), 2400);
}

TEST_F(VehicleTest, SpawnRepairsAVehicleMadeWithoutHitPoints) {
	auto vehicle = makeVehicle();
	Locker locker(vehicle);
	vehicle->setMaxCondition(-999999, false);
	vehicle->setConditionDamage(-999999, false);
	vehicle->setDisabled(true);

	vehicle->prepareForSpawn();

	EXPECT_EQ(vehicle->getMaxCondition(), (int) VehicleObject::DEFAULTHITPOINTS);
	EXPECT_EQ(vehicle->getConditionDamage(), 0);
	EXPECT_FALSE(vehicle->isDisabled());
}

TEST_F(VehicleTest, SpawnKeepsRealDamage) {
	auto vehicle = makeVehicle();
	Locker locker(vehicle);
	vehicle->setMaxCondition(2000, false);
	vehicle->setConditionDamage(2000, false);
	vehicle->setDisabled(true);

	vehicle->prepareForSpawn();

	EXPECT_EQ(vehicle->getMaxCondition(), 2000);
	EXPECT_EQ(vehicle->getConditionDamage(), 2000);
	EXPECT_TRUE(vehicle->isDisabled());
}

TEST_F(VehicleTest, SpawnTakesTheSpeedsFromTheTemplate) {
	auto vehicle = makeVehicle();
	Locker locker(vehicle);
	ASSERT_FLOAT_EQ(vehicle->getRunSpeed(), 21.91f);
	vehicle->setRunSpeed(17.f, false); // saved before the templates changed
	vehicle->setWalkSpeed(5.f, false);

	vehicle->prepareForSpawn();

	EXPECT_FLOAT_EQ(vehicle->getRunSpeed(), 21.91f);
	EXPECT_FLOAT_EQ(vehicle->getWalkSpeed(), 9.f);
	EXPECT_FLOAT_EQ(vehicle->getRunAcceleration(), 9.91f);
}

// Core3 keeps only the values a shared template sets itself. One that sets the run speed but not the walk speed leaves a
// list that is too short, and loading the creature fails.
TEST_F(VehicleTest, EveryCreatureTemplateLoadsItsMovementValues) {
	DataArchiveStore::instance()->loadTres(ConfigManager::instance()->getTrePath(), ConfigManager::instance()->getTreFiles());
	auto templateManager = TemplateManager::instance();

	if (templateManager->loadedTemplatesCount == 0)
		templateManager->loadLuaTemplates();

	int creatures = 0, vehicles = 0;
	auto iterator = templateManager->getTemplateCRCMap().iterator();

	while (iterator.hasNext()) {
		uint32 crc = 0;
		TemplateReference<SharedObjectTemplate*> entry;
		iterator.getNextKeyAndValue(crc, entry);
		auto creature = dynamic_cast<SharedCreatureObjectTemplate*>(entry.get());

		if (creature == nullptr)
			continue;

		++creatures;
		EXPECT_NE(creature->getSpeed().size(), 1) << entry->getFullTemplateString().toCharArray();
		EXPECT_NE(creature->getAcceleration().size(), 1) << entry->getFullTemplateString().toCharArray();
		EXPECT_NE(creature->getTurnRate().size(), 1) << entry->getFullTemplateString().toCharArray();

		if (creature->isVehicleObjectTemplate() && creature->getSpeed().size() > 1) {
			++vehicles;
			Reference<VehicleObject*> vehicle = new VehicleObject();
			Locker locker(vehicle);
			EXPECT_NO_THROW(vehicle->loadTemplateData(creature)) << entry->getFullTemplateString().toCharArray();
			EXPECT_FLOAT_EQ(vehicle->getRunSpeed(), creature->getSpeed().get(0));
		}
	}

	EXPECT_GT(creatures, 4000);
	EXPECT_GT(vehicles, 50);
}

}
}
}
}
}
