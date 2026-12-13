// The height of each step a creature takes outdoors, on the configured archives' Naboo terrain.
#include <cmath>
#include <vector>

#include <sys/stat.h>

#include "gtest/gtest.h"
#include "conf/ConfigManager.h"
#include "server/zone/CloseObjectsVector.h"
#include "server/zone/GroundZone.h"
#include "server/zone/ZoneProcessServer.h"
#include "server/zone/ZoneServer.h"
#include "server/zone/managers/collision/IntersectionResults.h"
#include "server/zone/managers/planet/PlanetManager.h"
#include "server/zone/objects/creature/ai/AiAgent.h"
#include "server/zone/objects/pathfinding/NavArea.h"
#include "templates/creature/SharedCreatureObjectTemplate.h"
#include "templates/manager/DataArchiveStore.h"
#include "templates/manager/TemplateManager.h"

namespace {
struct Place {
	float x, y, z;
};

// An object to stand on, with its turn about the vertical.
struct Standing {
	const char* name;
	Place place;
	float turnW, turnY;
};

// A hill 5 m high that starts under water, where creatures swim 1 m below the surface, and ends on dry land.
const Place kHillStart = {6023.5f, -6834, 0.39f}, kHillEnd = {6047.5f, -6814.5f, 1.62f};

// Street bridges in Keren. Their deck is 7 m above where the canal's water holds a creature.
const char* kBridge = "object/static/structure/naboo/street_bridge_s02.iff";
const float kDeckHeight = 29.4f, kCanalHeight = 22.5f;
const Place kBridgeStart = {1552.09f, 2722.41f, NAN}, kBridgeEnd = {1580.22f, 2714.31f, NAN};

// The front steps of Keren's commerce guild, 2.5 m from the street to the door, taken at a slant, with the street's ground running on beneath them.
const char* kGuild = "object/building/naboo/guild_commerce_naboo_style_01.iff";
const Place kStepsFoot = {1705, 2607, 12}, kStepsTop = {1711.9f, 2622, 14.5f};

const Standing kStandings[] = {{kBridge, {1540.6f, 2725.7f, 22.2f}, 0.99f, 0.14f}, {kBridge, {1557, 2721, 22.2f}, 0.99f, 0.14f},
	{kBridge, {1573.3f, 2716.3f, 22.2f}, 0.99f, 0.14f}, {kBridge, {1589.7f, 2711.6f, 22.2f}, 0.99f, 0.14f},
	{kGuild, {1738, 2614, 12}, 0.7071f, -0.7071f}};

class WalkingHeightTest : public ::testing::Test {
protected:
	static Reference<ZoneServer*> zoneServer;
	static Reference<ZoneProcessServer*> processServer;
	static Reference<GroundZone*> naboo;
	static std::vector<Reference<SceneObject*>> objects;

	static uint64 nextObjectID() {
		static AtomicLong last(5000);
		return last.increment();
	}

	void SetUp() override {
		ASSERT_TRUE(ConfigManager::instance()->loadConfigData());
		ConfigManager::instance()->setProgressMonitors(false);
		const String& trePath = ConfigManager::instance()->getTrePath();
		struct stat treFolder;

		if (stat(trePath.toCharArray(), &treFolder) != 0 || !S_ISDIR(treFolder.st_mode))
			GTEST_SKIP() << "no TRE folder at " << trePath.toCharArray();

		if (naboo != nullptr)
			return;

		DataArchiveStore::instance()->loadTres(trePath, ConfigManager::instance()->getTreFiles());

		if (TemplateManager::instance()->loadedTemplatesCount == 0)
			TemplateManager::instance()->loadLuaTemplates();

		zoneServer = new ZoneServer(ConfigManager::instance());
		processServer = new ZoneProcessServer(zoneServer);
		naboo = new GroundZone(processServer, "naboo");
		naboo->createContainerComponent();
		naboo->_setObjectID(nextObjectID());
		naboo->initializePrivateData();

		for (const Standing& standing : kStandings)
			objects.push_back(createObject(standing));
	}

	static void TearDownTestSuite() {
		objects.clear();
		naboo = nullptr;
		processServer = nullptr;
		zoneServer = nullptr;
	}

	static Reference<SceneObject*> createObject(const Standing& standing) {
		uint32 templateCRC = String(standing.name).hashCode();
		Reference<SceneObject*> object = new SceneObject();
		object->setContainerComponent("ContainerComponent");
		object->setGroundZoneComponent("GroundZoneComponent");
		object->_setObjectID(nextObjectID());
		object->setZoneProcessServer(processServer);
		object->setServerObjectCRC(templateCRC);
		object->initializeContainerObjectsMap();

		Locker locker(object);
		object->loadTemplateData(TemplateManager::instance()->getTemplate(templateCRC));
		object->initializePosition(standing.place.x, standing.place.z, standing.place.y);
		object->setDirection(standing.turnW, 0, standing.turnY, 0);
		object->initializeTransientMembers(); // Registers it as something to stand on
		return object;
	}

	// A creature that walks 2 m a step unless told otherwise, with the objects near it, inside a walking map or not.
	static Reference<AiAgent*> createWalker(const Place& place, bool insideMap, float speed = 5) {
		Reference<SharedCreatureObjectTemplate*> templateData = new SharedCreatureObjectTemplate();
		Vector<int> baseHAM;

		for (int i = 0; i < 9; ++i)
			baseHAM.add(1000);

		templateData->setBaseHAM(baseHAM);
		templateData->setSwimHeight(1);

		Reference<AiAgent*> walker = new AiAgent();
		walker->setContainerComponent("ContainerComponent");
		walker->setGroundZoneComponent("GroundZoneComponent");
		walker->_setObjectID(nextObjectID());
		walker->initializeContainerObjectsMap();

		Locker locker(walker);
		walker->loadTemplateData(templateData);
		walker->setWalkSpeed(speed, false);
		walker->setRunSpeed(speed, false);
		walker->setZone(naboo);
		walker->initializePosition(place.x, place.z, place.y);

		Reference<CloseObjectsVector*> near = new CloseObjectsVector();

		for (const auto& object : objects)
			near->put(object.get());

		walker->setCloseObjects(near);

		if (insideMap) {
			Reference<NavArea*> map = new NavArea();
			map->setContainerComponent("ContainerComponent");
			map->setGroundZoneComponent("GroundZoneComponent");
			map->_setObjectID(nextObjectID());
			map->initializePosition(place.x, 0, place.y);
			map->setRadius(500);
			map->deploy();
			walker->addActiveArea(map);
		}

		return walker;
	}

	// Where each step takes the creature. No map covers the route, so it is a straight line with a corner at each end.
	static std::vector<Place> walk(AiAgent* walker, const Place& target) {
		std::vector<Place> steps;
		Locker locker(walker);
		walker->setNextPosition(target.x, target.z, target.y);

		while (steps.size() < 100 && walker->findNextPosition(0.1f, true))
			steps.push_back({walker->getPositionX(), walker->getPositionY(), walker->getPositionZ()});

		return steps;
	}

	// The ground, or where the water holds a creature.
	static float standingHeight(const Place& place) {
		IntersectionResults none;
		return naboo->getPlanetManager()->findClosestWorldFloor(place.x, place.y, 0, 1, &none, nullptr);
	}

	static float floorNear(AiAgent* walker, const Place& place, float z) {
		return walker->getWorldZ(Vector3(place.x, place.y, z));
	}
};

Reference<ZoneServer*> WalkingHeightTest::zoneServer;
Reference<ZoneProcessServer*> WalkingHeightTest::processServer;
Reference<GroundZone*> WalkingHeightTest::naboo;
std::vector<Reference<SceneObject*>> WalkingHeightTest::objects;
}  // namespace

TEST_F(WalkingHeightTest, EachStepIsOnTheGroundAtItsOwnSpot) {
	for (bool insideMap : {false, true}) {
		Reference<AiAgent*> walker = createWalker(kHillStart, insideMap);
		ASSERT_EQ(insideMap, walker->isInNavMesh());
		std::vector<Place> steps = walk(walker, kHillEnd);
		float highest = 0;
		ASSERT_GT(steps.size(), 12) << "inside a map: " << insideMap;
		ASSERT_EQ(insideMap, walker->isInNavMesh()) << "after the walk";

		for (const Place& step : steps) {
			EXPECT_NEAR(standingHeight(step), step.z, 0.01) << step.x << ", " << step.y << ", inside a map: " << insideMap;
			highest = std::max(highest, step.z);
		}

		EXPECT_GT(highest, 4.5f) << "the hill was not crossed, inside a map: " << insideMap;
		EXPECT_NEAR(kHillEnd.x, steps.back().x, 0.5) << "did not arrive, inside a map: " << insideMap;
	}
}

TEST_F(WalkingHeightTest, ABridgeCarriesWhoeverIsOnIt) {
	for (bool insideMap : {false, true}) {
		Reference<AiAgent*> walker = createWalker(kBridgeStart, insideMap);
		Place start = kBridgeStart, end = kBridgeEnd;
		start.z = floorNear(walker, start, kDeckHeight);
		end.z = floorNear(walker, end, kDeckHeight);
		ASSERT_NEAR(kDeckHeight, start.z, 1) << "no bridge here";
		ASSERT_NEAR(kDeckHeight, end.z, 1) << "no bridge here";
		walker->initializePosition(start.x, start.z, start.y);

		std::vector<Place> steps = walk(walker, end);
		ASSERT_GT(steps.size(), 12);

		for (const Place& step : steps)
			EXPECT_NEAR(kDeckHeight, step.z, 1) << step.x << ", " << step.y << ", inside a map: " << insideMap;
	}
}

TEST_F(WalkingHeightTest, UnderABridgeTheGroundCarries) {
	for (bool insideMap : {false, true}) {
		Reference<AiAgent*> walker = createWalker(kBridgeStart, insideMap);
		Place start = kBridgeStart, end = kBridgeEnd;
		start.z = floorNear(walker, start, kCanalHeight);
		end.z = floorNear(walker, end, kCanalHeight);
		walker->initializePosition(start.x, start.z, start.y);

		std::vector<Place> steps = walk(walker, end);
		ASSERT_GT(steps.size(), 12);

		for (const Place& step : steps)
			EXPECT_NEAR(kCanalHeight, step.z, 0.5) << step.x << ", " << step.y << ", inside a map: " << insideMap;
	}
}

// Inside a map a path has a point wherever the slope changes, so each of its legs rises evenly, as here.
TEST_F(WalkingHeightTest, StepsCarryWhoeverClimbsThem) {
	for (float speed : {1.5f, 5.f}) {
		for (bool up : {true, false}) {
			const Place &start = up ? kStepsFoot : kStepsTop, &end = up ? kStepsTop : kStepsFoot;
			Reference<AiAgent*> walker = createWalker(start, true, speed);
			std::vector<Place> steps = walk(walker, end);
			ASSERT_GT(steps.size(), 6) << "speed " << speed << ", up: " << up;

			for (const Place& step : steps)
				EXPECT_NEAR(floorNear(walker, step, 16), step.z, 0.01) << step.x << ", speed " << speed << ", up: " << up;

			EXPECT_NEAR(end.x, steps.back().x, 0.5) << "did not arrive, speed " << speed << ", up: " << up;
			EXPECT_NEAR(end.z, steps.back().z, 0.1) << "speed " << speed << ", up: " << up;
		}
	}
}
