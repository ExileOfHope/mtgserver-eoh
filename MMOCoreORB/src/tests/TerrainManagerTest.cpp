/*
 * TerrainManagerTest.cpp
 *
 *  Created on: Feb 22, 2014
 *      Author: swgemu
 */

#include <algorithm>
#include <cmath>
#include <cstring>
#include <functional>
#include <string>
#include <vector>

#include "conf/ConfigManager.h"
#include "pathfinding/RecastNavMeshBuilder.h"
#include "templates/SharedObjectTemplate.h"
#include "templates/manager/DataArchiveStore.h"
#include "templates/manager/TemplateManager.h"
#include "terrain/DrawnGround.h"
#include "terrain/manager/TerrainManager.h"
#include "terrain/TerrainMaps.h"
#include "gtest/gtest.h"
#include "gmock/gmock.h"

using ::testing::_;
using ::testing::Return;

namespace terrain {
namespace manager {
namespace tests {

class TerrainManagerTest : public ::testing::Test, public Logger {
public:
	MockTerrainManager* terrainManager;

	TerrainManagerTest() : Logger("TerrainManagerTest"), terrainManager(nullptr) {
		// Perform creation setup here.
	}

	~TerrainManagerTest() {
		// Clean up.
	}

	void SetUp() {
		// Perform setup of common constructs here.
		terrainManager = new MockTerrainManager();
	}

	void TearDown() {
		// Perform clean up of common constructs here.
		delete terrainManager;
	}
};

TEST_F(TerrainManagerTest, GetHighestHeightShouldReturnTheHeighestPointInTheArea) {
	EXPECT_CALL(*terrainManager, getHeight(_, _)).Times(100).WillOnce(Return(1.0)).WillOnce(Return(-2.0)).WillOnce(Return(4.0)).WillRepeatedly(Return(-3.0));

	EXPECT_EQ(4.0, terrainManager->getHighestHeight(10, 10, 20, 20));
}

TEST_F(TerrainManagerTest, GetLowestHeightShouldReturnTheLowestPointInTheArea) {
	EXPECT_CALL(*terrainManager, getHeight(_, _)).Times(100).WillOnce(Return(1.0)).WillOnce(Return(-2.0)).WillOnce(Return(4.0)).WillRepeatedly(Return(-3.0));

	EXPECT_EQ(-3.0, terrainManager->getLowestHeight(10, 10, 20, 20));
}

TEST_F(TerrainManagerTest, GetHighestHeightDifferenceShouldReturnTheHeightDifference) {
	EXPECT_CALL(*terrainManager, getHeight(_, _)).Times(200).WillOnce(Return(1.0)).WillOnce(Return(-2.0)).WillOnce(Return(4.0)).WillRepeatedly(Return(-3.0));

	EXPECT_EQ(7.0, terrainManager->getHighestHeightDifference(10, 10, 20, 20));
}

}
}
}

namespace {
std::string iffChunk(const std::string& tag, const std::string& contents) {
	uint32 size = contents.size();
	std::string result = tag;
	for (int i = 3; i >= 0; --i)
		result += static_cast<char>((size >> (8 * i)) & 0xff);
	return result + contents;
}

// The baked-map form (0001): a DATA chunk of dataBytes zero bytes and empty water and seed maps.
bool readBakedMaps(int dataBytes) {
	std::string data = iffChunk("FORM", "0001" + iffChunk("DATA", std::string(dataBytes, '\0')) + iffChunk("WMAP", "") + iffChunk("SMAP", ""));
	IffStream stream;
	if (!stream.parseChunks(reinterpret_cast<uint8*>(&data[0]), data.size(), "maps.trn"))
		return false;
	TerrainMaps maps;
	maps.readObject(&stream);
	return true;
}
}  // namespace

// Most terrains carry 16 bytes of baked-map header; otoh_gunga.trn carries 12. Read what the chunk holds.
TEST(TerrainMapsTest, ReadsOnlyWhatTheBakedDataHolds) {
	EXPECT_NO_THROW(EXPECT_TRUE(readBakedMaps(16)));
	EXPECT_NO_THROW(EXPECT_TRUE(readBakedMaps(12)));
}

namespace {
float poleHeight(float x, float y) {
	return x * x + 3 * y * y + x * y;
}

float drawnHeight(float x, float y, float spacing) {
	return DrawnGround::height(x, y, spacing, poleHeight);
}
}  // namespace

// One point in each of the eight triangles of the tile from (0, 0) to (4, 4).
TEST(DrawnGroundTest, EachTriangleIsFlat) {
	EXPECT_FLOAT_EQ(43, drawnHeight(3.5f, 2.5f, 2));
	EXPECT_FLOAT_EQ(55, drawnHeight(2.5f, 3.5f, 2));
	EXPECT_FLOAT_EQ(47, drawnHeight(1.5f, 3.5f, 2));
	EXPECT_FLOAT_EQ(23, drawnHeight(0.5f, 2.5f, 2));
	EXPECT_FLOAT_EQ(11, drawnHeight(0.5f, 1.5f, 2));
	EXPECT_FLOAT_EQ(7, drawnHeight(1.5f, 0.5f, 2));
	EXPECT_FLOAT_EQ(11, drawnHeight(2.5f, 0.5f, 2));
	EXPECT_FLOAT_EQ(27, drawnHeight(3.5f, 1.5f, 2));
}

TEST(DrawnGroundTest, TrianglesMeetAlongTheirEdges) {
	EXPECT_FLOAT_EQ(50, drawnHeight(3, 3, 2));
	EXPECT_FLOAT_EQ(34, drawnHeight(1, 3, 2));
	EXPECT_FLOAT_EQ(40, drawnHeight(2, 3, 2));
}

TEST(DrawnGroundTest, PolesHaveTheFormulasHeight) {
	for (int x = -8; x <= 8; x += 2)
		for (int y = -8; y <= 8; y += 2)
			EXPECT_FLOAT_EQ(poleHeight(x, y), drawnHeight(x, y, 2)) << x << ", " << y;
}

TEST(DrawnGroundTest, TilesStartAtZeroOnBothSides) {
	EXPECT_FLOAT_EQ(26, drawnHeight(-1.25f, -2.5f, 2));
	EXPECT_FLOAT_EQ(10.5f, drawnHeight(-0.25f, 1.75f, 2));
}

TEST(DrawnGroundTest, OtherSpacings) {
	EXPECT_FLOAT_EQ(10.75f, drawnHeight(1.75f, 1.25f, 1));
	EXPECT_FLOAT_EQ(1, drawnHeight(-0.5f, 0.25f, 1));
	EXPECT_FLOAT_EQ(568, drawnHeight(13, 9, 8));
	EXPECT_FLOAT_EQ(680, drawnHeight(-3, -14, 8));
}

TEST(DrawnGroundTest, WithoutPolesTheGroundIsTheFormula) {
	EXPECT_FLOAT_EQ(poleHeight(3.3f, 1.7f), drawnHeight(3.3f, 1.7f, 0));
}

namespace {
// Naboo's ground from the configured archives, through the cache.
class DrawnGroundWorldTest : public ::testing::Test {
protected:
	TerrainManager terrain;

	void SetUp() override {
		ConfigManager::instance()->loadConfigData();
		DataArchiveStore::instance()->loadTres(ConfigManager::instance()->getTrePath(), ConfigManager::instance()->getTreFiles());

		if (!terrain.initialize("terrain/naboo.trn"))
			GTEST_SKIP() << "terrain/naboo.trn is not in the archives";
	}
};

const float kSlopeX = 6035.5264f, kSlopeY = -6824.0357f;  // the formula is 0.83 m below the drawn ground here
}  // namespace

TEST_F(DrawnGroundWorldTest, TheCacheKeepsThePosition) {
	const float points[][2] = {{kSlopeX, kSlopeY}, {4544.3095f, -1289.5067f}, {-0.07f, 0.04f}, {0.03f, -0.06f},
		{8191.37f, 8191.83f}, {-8191.37f, -8191.83f}, {8191.37f, 12.34f}};

	for (int pass = 0; pass < 2; ++pass)
		for (const auto& point : points)
			EXPECT_FLOAT_EQ(terrain.getUnCachedHeight(point[0], point[1]), terrain.getHeight(point[0], point[1])) << point[0] << ", " << point[1];
}

TEST_F(DrawnGroundWorldTest, OneTriangleNeedsThreeCachedHeights) {
	// All inside the triangle (6034, -6826), (6036, -6826), (6036, -6824).
	for (int i = 1; i < 20; ++i)
		terrain.getHeight(6035.5f + i * 0.02f, -6825.5f + i * 0.01f);

	EXPECT_EQ(3, terrain.getCachedValuesCount());
	EXPECT_EQ(3, terrain.getCacheMissCount());
}

// The game levels the ground under a building to its formula's height there, not to the ground it draws.
TEST_F(DrawnGroundWorldTest, FlattenedGroundTakesTheFormulasLevel) {
	const float level = terrain.getFormulaHeight(kSlopeX, kSlopeY);
	ASSERT_GT(std::fabs(level - terrain.getUnCachedHeight(kSlopeX, kSlopeY)), 0.5f);

	terrain.addTerrainModification(kSlopeX, kSlopeY, "terrain/poi_medium.lay", 1);

	EXPECT_NEAR(level, terrain.getHeight(kSlopeX, kSlopeY), 0.01);
	EXPECT_NEAR(level, terrain.getHeight(kSlopeX + 3, kSlopeY - 3), 0.01);
}

TEST_F(DrawnGroundWorldTest, FlatteningLeavesNoOldHeightInTheCache) {
	std::vector<float> before;
	const auto forEachPoint = [](const std::function<void(float, float)>& visit) {
		for (float x = kSlopeX - 100; x < kSlopeX + 100; x += 1.7f)
			for (float y = kSlopeY - 100; y < kSlopeY + 100; y += 1.7f)
				visit(x, y);
	};
	int changed = 0, stale = 0;
	size_t i = 0;

	forEachPoint([&](float x, float y) { before.push_back(terrain.getHeight(x, y)); });
	terrain.addTerrainModification(kSlopeX, kSlopeY, "terrain/poi_medium.lay", 1);
	forEachPoint([&](float x, float y) {
		float height = terrain.getHeight(x, y);
		changed += std::fabs(height - before[i++]) > 0.01f;
		stale += std::fabs(height - terrain.getUnCachedHeight(x, y)) > 0.001f;
	});
	EXPECT_GT(changed, 100);
	EXPECT_EQ(0, stale) << "after flattening";

	terrain.removeTerrainModification(1);
	i = stale = 0;
	forEachPoint([&](float x, float y) { stale += std::fabs(terrain.getHeight(x, y) - before[i++]) > 0.001f; });
	EXPECT_EQ(0, stale) << "after the building is gone";
}

TEST_F(DrawnGroundWorldTest, OnlyObjectsThatFlattenAreMovedToThatLevel) {
	auto templates = TemplateManager::instance();

	if (templates->loadedTemplatesCount == 0)
		templates->loadLuaTemplates();

	const auto placed = [&](const String& path) {
		auto building = templates->getTemplate(path.hashCode());
		EXPECT_TRUE(building != nullptr) << path.toCharArray();
		return terrain.getPlacementHeight(building, kSlopeX, kSlopeY, 77);
	};

	EXPECT_FLOAT_EQ(terrain.getFormulaHeight(kSlopeX, kSlopeY), placed("object/building/faction_perk/hq/hq_s02_imp.iff"));
	EXPECT_FLOAT_EQ(77, placed("object/building/player/player_house_naboo_small_style_01.iff"));
	EXPECT_FLOAT_EQ(77, terrain.getPlacementHeight(nullptr, kSlopeX, kSlopeY, 77));
}

// The walking map's ground has its corners at the poles, and reaches past the area on every side.
TEST_F(DrawnGroundWorldTest, MapsAreBuiltOnTheGamesPoles) {
	Vector3 centre(1500.7f, 0, -2200.3f);
	const float size = 100, half = size / 2;

	for (float spacing : {2.f, 4.f}) {
		Reference<MeshData*> mesh = RecastNavMeshBuilder::getTerrainMesh(centre, size, &terrain, 32, spacing);
		const Vector<Vector3>& corners = *mesh->getVerts();
		ASSERT_GT(corners.size(), 0);
		float minX = corners.get(0).getX(), maxX = minX, minY = -corners.get(0).getZ(), maxY = minY;
		int offPole = 0, offGround = 0;

		for (int i = 0; i < corners.size(); ++i) {
			const float x = corners.get(i).getX(), y = -corners.get(i).getZ();
			minX = std::min(minX, x);
			maxX = std::max(maxX, x);
			minY = std::min(minY, y);
			maxY = std::max(maxY, y);
			offPole += std::fmod(x, spacing) != 0 || std::fmod(y, spacing) != 0;
			offGround += std::fabs(corners.get(i).getY() - terrain.getFormulaHeight(x, y)) > 0.001f;
		}

		EXPECT_EQ(0, offPole) << "of " << corners.size() << ", spacing " << spacing;
		EXPECT_EQ(0, offGround) << "spacing " << spacing;
		EXPECT_LE(minX, centre.getX() - half);
		EXPECT_GE(maxX, centre.getX() + half);
		EXPECT_LE(minY, centre.getZ() - half);
		EXPECT_GE(maxY, centre.getZ() + half);
	}
}
