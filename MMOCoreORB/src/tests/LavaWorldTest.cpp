// Lava and water as creatures, spawns and the outdoor activities meet them, on the configured archives' Mustafar and
// Naboo terrain.
#include <cmath>
#include <cstdio>
#include <cstdlib>
#include <string>

#include <sys/stat.h>

#include "gtest/gtest.h"
#include "conf/ConfigManager.h"
#include "server/zone/GroundZone.h"
#include "server/zone/ZoneProcessServer.h"
#include "server/zone/ZoneServer.h"
#include "server/zone/managers/collision/IntersectionResults.h"
#include "server/zone/managers/minigames/FishingManager.h"
#include "server/zone/managers/minigames/ForageManager.h"
#include "server/zone/managers/planet/PlanetManager.h"
#include "server/zone/managers/player/PlayerManager.h"
#include "server/zone/objects/creature/CreatureObject.h"
#include "server/zone/objects/creature/ai/AiAgent.h"
#include "server/zone/objects/creature/lava/LavaManager.h"
#include "templates/creature/SharedCreatureObjectTemplate.h"
#include "templates/manager/DataArchiveStore.h"
#include "terrain/ProceduralTerrainAppearance.h"
#include "terrain/manager/TerrainManager.h"

namespace {
struct Spot {
	float x, y, surface;
};

const Spot kLavaLake = {59.32f, -1776.7f, 100};  // lake 4, inside the 0 m lava sea's outline; mining droids stand here
const Spot kLavaRiver = {-862, -690, 47};        // ribbon 15
const Spot kDryLand = {3000, 3000, NAN};
const Spot kWaterLake = {2010, 2690, 28};        // Naboo, at Keren, inside a lower lake

class LavaWorldTest : public ::testing::Test {
protected:
	static Reference<ZoneServer*> zoneServer;
	static Reference<ZoneProcessServer*> processServer;
	static Reference<GroundZone*> mustafar;
	static Reference<GroundZone*> naboo;

	static Reference<GroundZone*> createZone(const String& name, uint64 objectID) {
		Reference<GroundZone*> zone = new GroundZone(processServer, name);
		zone->createContainerComponent();
		zone->_setObjectID(objectID);
		zone->initializePrivateData();
		return zone;
	}

	void SetUp() override {
		ASSERT_TRUE(ConfigManager::instance()->loadConfigData());
		ConfigManager::instance()->setProgressMonitors(false);
		const String& trePath = ConfigManager::instance()->getTrePath();
		struct stat treFolder;

		if (stat(trePath.toCharArray(), &treFolder) != 0 || !S_ISDIR(treFolder.st_mode))
			GTEST_SKIP() << "no TRE folder at " << trePath.toCharArray();

		if (mustafar != nullptr)
			return;

		DataArchiveStore::instance()->loadTres(trePath, ConfigManager::instance()->getTreFiles());
		zoneServer = new ZoneServer(ConfigManager::instance());
		processServer = new ZoneProcessServer(zoneServer);
		mustafar = createZone("mustafar", 1);
		naboo = createZone("naboo", 2);
	}

	static void TearDownTestSuite() {
		mustafar = nullptr;
		naboo = nullptr;
		processServer = nullptr;
		zoneServer = nullptr;
	}

	static TerrainManager* terrainOf(Zone* zone) {
		return zone->getPlanetManager()->getTerrainManager();
	}

	// A creature of swim height 1 m, its feet at height z.
	template<class T = CreatureObject>
	static Reference<T*> createCreature(Zone* zone, const Spot& spot, float z) {
		Reference<SharedCreatureObjectTemplate*> templateData = new SharedCreatureObjectTemplate();
		Vector<int> baseHAM;
		for (int i = 0; i < 9; ++i)
			baseHAM.add(1000);
		templateData->setBaseHAM(baseHAM);
		templateData->setSwimHeight(1);

		static AtomicLong nextObjectID(1000);
		Reference<T*> creature = new T();
		creature->setContainerComponent("ContainerComponent");
		creature->setGroundZoneComponent("GroundZoneComponent");
		creature->_setObjectID(nextObjectID.increment());
		creature->initializeContainerObjectsMap();

		Locker locker(creature);
		creature->loadTemplateData(templateData);
		creature->setZone(zone);
		creature->initializePosition(spot.x, z, spot.y);
		return creature;
	}

	static float standingHeight(Zone* zone, const Spot& spot, float z, IntersectionResults* floors = nullptr) {
		IntersectionResults none;
		return zone->getPlanetManager()->findClosestWorldFloor(spot.x, spot.y, z, 1, floors != nullptr ? floors : &none, nullptr);
	}

	// SWIMMING, after a move, for a creature that had the opposite state before.
	static bool swimsAfterMoving(Zone* zone, const Spot& spot, float z, bool before) {
		Reference<CreatureObject*> creature = createCreature(zone, spot, z);
		// Made without its database and scripts, which this call does not use; its finalizer needs them, so it is kept.
		static PlayerManagerImplementation* playerManager = new PlayerManagerImplementation(DummyConstructorParameter::instance());
		IntersectionResults none;
		Locker locker(creature);

		if (before)
			creature->setState(CreatureState::SWIMMING, false);

		playerManager->updateSwimmingState(creature, z, &none, nullptr);
		return creature->hasState(CreatureState::SWIMMING);
	}
};

Reference<ZoneServer*> LavaWorldTest::zoneServer;
Reference<ZoneProcessServer*> LavaWorldTest::processServer;
Reference<GroundZone*> LavaWorldTest::mustafar;
Reference<GroundZone*> LavaWorldTest::naboo;
}  // namespace

TEST_F(LavaWorldTest, TheHighestSurfaceIsFound) {
	float height = 0;
	int type = -1;

	for (const Spot& spot : {kLavaLake, kLavaRiver}) {
		ASSERT_TRUE(terrainOf(mustafar)->getWaterHeightAndType(spot.x, spot.y, height, type));
		EXPECT_NEAR(spot.surface, height, 0.01);
		EXPECT_EQ(kLavaWaterType, type);
	}

	EXPECT_FALSE(terrainOf(mustafar)->getWaterHeight(kDryLand.x, kDryLand.y, height));
	ASSERT_TRUE(terrainOf(naboo)->getWaterHeightAndType(kWaterLake.x, kWaterLake.y, height, type));
	EXPECT_NEAR(kWaterLake.surface, height, 0.01);
	EXPECT_EQ(0, type);
}

TEST_F(LavaWorldTest, TheGroundUnderARiverIsTheTerrain) {
	TerrainManager* terrain = terrainOf(mustafar);
	float ground = terrain->getProceduralTerrainAppearance()->getHeight(kLavaRiver.x, kLavaRiver.y);
	EXPECT_LT(ground, kLavaRiver.surface - 4);
	EXPECT_FLOAT_EQ(ground, terrain->getUnCachedHeight(kLavaRiver.x, kLavaRiver.y));
}

TEST_F(LavaWorldTest, LavaHoldsACreatureNearItsSurface) {
	for (const Spot& spot : {kLavaLake, kLavaRiver}) {
		EXPECT_NEAR(spot.surface - 0.2f, standingHeight(mustafar, spot, spot.surface), 0.01);
		EXPECT_NEAR(spot.surface - 0.2f, standingHeight(mustafar, spot, mustafar->getHeight(spot.x, spot.y)), 0.01);
	}

	EXPECT_FLOAT_EQ(mustafar->getHeight(kDryLand.x, kDryLand.y), standingHeight(mustafar, kDryLand, 100));
}

TEST_F(LavaWorldTest, ABridgeOverLavaHoldsACreatureItself) {
	IntersectionResults bridge;
	bridge.put(IntersectionResult(16384.f - (kLavaRiver.surface + 3), nullptr));
	EXPECT_NEAR(kLavaRiver.surface + 3, standingHeight(mustafar, kLavaRiver, kLavaRiver.surface + 3, &bridge), 0.01);
	EXPECT_NEAR(kLavaRiver.surface - 0.2f, standingHeight(mustafar, kLavaRiver, mustafar->getHeight(kLavaRiver.x, kLavaRiver.y), &bridge), 0.01);
}

TEST_F(LavaWorldTest, WaterKeepsTheFullSwimHeight) {
	EXPECT_NEAR(kWaterLake.surface - 1, standingHeight(naboo, kWaterLake, kWaterLake.surface), 0.01);
}

TEST_F(LavaWorldTest, NobodySwimsInLava) {
	for (const Spot& spot : {kLavaLake, kLavaRiver})
		EXPECT_FALSE(swimsAfterMoving(mustafar, spot, spot.surface - 0.2f, true)) << spot.x;

	EXPECT_TRUE(swimsAfterMoving(naboo, kWaterLake, kWaterLake.surface - 1, false));
}

TEST_F(LavaWorldTest, PetsDoNotSwimInLava) {
	for (const Spot& spot : {kLavaLake, kLavaRiver}) {
		Reference<AiAgent*> pet = createCreature<AiAgent>(mustafar, spot, spot.surface - 1);
		Locker locker(pet);
		pet->setState(CreatureState::SWIMMING, false);
		pet->updatePetSwimmingState();
		EXPECT_FALSE(pet->hasState(CreatureState::SWIMMING)) << spot.x;
	}

	Reference<AiAgent*> swimmer = createCreature<AiAgent>(naboo, kWaterLake, kWaterLake.surface - 1);
	Locker locker(swimmer);
	swimmer->updatePetSwimmingState();
	EXPECT_TRUE(swimmer->hasState(CreatureState::SWIMMING));
}

TEST_F(LavaWorldTest, InLavaInLakesAndRiversOnly) {
	for (const Spot& spot : {kLavaLake, kLavaRiver})
		EXPECT_TRUE(LavaManager::isInLava(createCreature(mustafar, spot, spot.surface - 0.2f))) << spot.x;

	EXPECT_FALSE(LavaManager::isInLava(createCreature(mustafar, kDryLand, mustafar->getHeight(kDryLand.x, kDryLand.y))));
	EXPECT_FALSE(LavaManager::isInLava(createCreature(naboo, kWaterLake, kWaterLake.surface - 1)));
}

// Camps and structures ask isInWater; spawns ask isSpawningPermittedAt.
TEST_F(LavaWorldTest, NoCampsOrSpawnsOnLava) {
	for (const Spot& spot : {kLavaLake, kLavaRiver}) {
		EXPECT_TRUE(mustafar->getPlanetManager()->isInWater(spot.x, spot.y)) << spot.x;
		EXPECT_TRUE(createCreature(mustafar, spot, spot.surface - 0.2f)->isInWater()) << spot.x;
		EXPECT_FALSE(mustafar->getPlanetManager()->isSpawningPermittedAt(spot.x, spot.y, 0)) << spot.x;
	}

	EXPECT_FALSE(mustafar->getPlanetManager()->isInWater(kDryLand.x, kDryLand.y));
	EXPECT_TRUE(naboo->getPlanetManager()->isInWater(kWaterLake.x, kWaterLake.y));
}

TEST_F(LavaWorldTest, NoFishingInLava) {
	Reference<FishingManager*> fishing = new FishingManager();

	for (const Spot& spot : {kLavaLake, kLavaRiver}) {
		Reference<CreatureObject*> player = createCreature(mustafar, spot, spot.surface - 0.2f);
		Vector3 bobber, marker(spot.x, spot.y, spot.surface);
		EXPECT_EQ(+FishingManager::NOWATER, fishing->checkLocation(player, 5, bobber)) << spot.x;
		EXPECT_TRUE(fishing->checkUpdateMarker(player, marker)) << spot.x;
	}

	Reference<CreatureObject*> player = createCreature(naboo, kWaterLake, kWaterLake.surface - 1);
	Vector3 bobber, marker(kWaterLake.x, kWaterLake.y, kWaterLake.surface);
	EXPECT_EQ(+FishingManager::STARTFISHING, fishing->checkLocation(player, 5, bobber));
	EXPECT_NEAR(kWaterLake.surface, bobber.getZ(), 0.01);
	EXPECT_FALSE(fishing->checkUpdateMarker(player, marker));
}

TEST_F(LavaWorldTest, NoShellfishInLava) {
	Reference<ForageManager*> forage = new ForageManager();

	for (const Spot& spot : {kLavaLake, kLavaRiver}) {
		Reference<CreatureObject*> player = createCreature(mustafar, spot, spot.surface - 0.2f);
		forage->startForaging(player, ForageManager::SHELLFISH);
		EXPECT_EQ(nullptr, player->getPendingTask("foraging").get()) << spot.x;
	}

	// Wading, not swimming: the state is not set.
	Reference<CreatureObject*> player = createCreature(naboo, kWaterLake, kWaterLake.surface - 1);
	forage->startForaging(player, ForageManager::SHELLFISH);
	Reference<Task*> task = player->getPendingTask("foraging");
	EXPECT_NE(nullptr, task.get());

	if (task != nullptr) {
		task->cancel();
		Locker locker(player);
		player->removePendingTask("foraging");
	}
}

// For comparing with the client: reads "x y" lines from LAVA_POINTS and writes "x y ground water type stands" lines to
// LAVA_POINTS_OUT. Without water there, water and type are "- -". LAVA_POINTS_ZONE: mustafar (default) or naboo.
TEST_F(LavaWorldTest, WritesPointsForTheClientComparison) {
	const char* points = std::getenv("LAVA_POINTS");
	const char* results = std::getenv("LAVA_POINTS_OUT");
	const char* zoneName = std::getenv("LAVA_POINTS_ZONE");
	const char* swimHeightText = std::getenv("LAVA_POINTS_SWIM_HEIGHT");

	if (points == nullptr || results == nullptr)
		GTEST_SKIP() << "set LAVA_POINTS and LAVA_POINTS_OUT";

	Zone* zone = zoneName != nullptr && std::string(zoneName) == "naboo" ? naboo : mustafar;
	const float swimHeight = swimHeightText != nullptr ? std::atof(swimHeightText) : 1.f;
	FILE* in = std::fopen(points, "r");
	ASSERT_NE(nullptr, in) << points;
	FILE* out = std::fopen(results, "w");
	ASSERT_NE(nullptr, out) << results;

	float x = 0, y = 0;
	int written = 0;
	while (std::fscanf(in, "%f %f", &x, &y) == 2) {
		TerrainManager* terrain = terrainOf(zone);
		IntersectionResults none;
		float ground = terrain->getUnCachedHeight(x, y), water = 0;
		int type = 0;
		bool found = terrain->getWaterHeightAndType(x, y, water, type);
		float stands = zone->getPlanetManager()->findClosestWorldFloor(x, y, ground, swimHeight, &none, nullptr);

		if (found)
			std::fprintf(out, "%.6f %.6f %.6f %.6f %d %.6f\n", x, y, ground, water, type, stands);
		else
			std::fprintf(out, "%.6f %.6f %.6f - - %.6f\n", x, y, ground, stands);

		++written;
	}

	EXPECT_TRUE(std::feof(in)) << "not two numbers after " << written << " points";
	EXPECT_GT(written, 0);
	std::fclose(in);
	std::fclose(out);
}
