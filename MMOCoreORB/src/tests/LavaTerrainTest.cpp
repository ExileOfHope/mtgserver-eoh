// Terrain records: water types on lake boundaries, NGE's fixed-height roads, the other roads, rivers, terraces, noise, filters,
// and the ribbon surface.
#include <cmath>
#include <cstdlib>
#include <cstring>
#include <fstream>
#include <iterator>
#include <string>
#include <utility>
#include <vector>

#include "gtest/gtest.h"
#include "terrain/manager/TerrainManager.h" // before PerlinNoise.h, whose macros break gmock
#include "terrain/ProceduralTerrainAppearance.h"
#include "terrain/PerlinNoise.h"
#include "terrain/RadialGroup.h"
#include "terrain/layer/affectors/AffectorRiver.h"
#include "terrain/layer/affectors/AffectorRoad.h"
#include "terrain/layer/affectors/AffectorHeightTerrace.h" // needs the base class from the two above
#include "terrain/layer/boundaries/BoundaryPolygon.h"
#include "terrain/layer/boundaries/BoundaryRectangle.h"
#include "terrain/layer/filters/FilterBitmap.h"
#include "terrain/ribbon/RibbonLoad.h"

namespace {
std::string littleEndian(uint32 value, int bytes = 4) {
	std::string result;
	for (int i = 0; i < bytes; ++i)
		result += static_cast<char>((value >> (8 * i)) & 0xff);
	return result;
}

std::string floatBytes(float value) {
	uint32 bits;
	std::memcpy(&bits, &value, sizeof(bits));
	return littleEndian(bits);
}

std::string chunk(const std::string& tag, const std::string& contents) {
	uint32 size = contents.size();
	std::string result = tag;
	for (int i = 3; i >= 0; --i)
		result += static_cast<char>((size >> (8 * i)) & 0xff);
	return result + contents;
}

std::string form(const std::string& tag, const std::string& contents) {
	return chunk("FORM", tag + contents);
}

// A square lake from (0, 0) to (size, size), shader size 2. withType: typedVersion (0006 or 0007) with the given
// type, else 0005.
std::string lakeRecord(bool withType, int waterType, float waterHeight = 5, float size = 10, const char* typedVersion = "0006") {
	std::string data = littleEndian(4);
	const float corners[] = {0, 0, size, 0, size, size, 0, size};
	for (float c : corners)
		data += floatBytes(c);
	data += littleEndian(0) + floatBytes(0) + littleEndian(1) + floatBytes(waterHeight) + floatBytes(2);
	if (withType)
		data += littleEndian(waterType);
	data += std::string("wter_lava_01_still\0", 19);
	std::string header = form("IHDR", form("0001", chunk("DATA", littleEndian(1) + std::string("lake\0", 5))));
	return form("BPOL", form(withType ? typedVersion : "0005", header + chunk("DATA", data)));
}

std::string header(const char* name) {
	return form("IHDR", form("0001", chunk("DATA", littleEndian(1) + std::string(name) + std::string(1, '\0'))));
}

// A lava rectangle from (0, 0) to (10, 10) with its water table on at waterHeight. 0004 appends the water type
// after the shader name; 0003 has none.
std::string rectangleRecord(const char* version, int waterType, float waterHeight = 5) {
	std::string data;
	for (float c : {0.f, 0.f, 10.f, 10.f})
		data += floatBytes(c);
	data += littleEndian(0) + floatBytes(0) + littleEndian(1) + littleEndian(0) + floatBytes(waterHeight) + floatBytes(2);
	data += std::string("wter_lava_01_still\0", 19);
	if (std::string(version) == "0004")
		data += littleEndian(waterType);
	return form("BREC", form(version, header("rect") + chunk("DATA", data)));
}

// AROA 0006: a road from (0, 0) to (100, 0), heights 10 and 20, width 10, linear feathering over half the
// half-width, and the fixed-height flag.
std::string roadRecord(int flag, int heightCount = 2) {
	std::string data = littleEndian(2) + floatBytes(0) + floatBytes(0) + floatBytes(100) + floatBytes(0);
	data += littleEndian(heightCount);
	for (int i = 0; i < heightCount; ++i)
		data += floatBytes(10.f + 10.f * i);
	data += floatBytes(10) + littleEndian(0) + littleEndian(0) + floatBytes(0.5f) + littleEndian(0) + floatBytes(0.5f);
	data += littleEndian(flag);
	std::string heights = form("HDTA", form("0001", ""));
	return form("AROA", form("0006", header("road") + form("DATA", heights + chunk("DATA", data))));
}

struct RoadProfile {
	std::vector<Vector3> points;  // x, height, y, as the file stores them
};

std::string profileChunks(const std::vector<RoadProfile>& segments) {
	std::string result;
	for (const RoadProfile& segment : segments) {
		std::string data;
		for (const Vector3& point : segment.points)
			data += floatBytes(point.getX()) + floatBytes(point.getY()) + floatBytes(point.getZ());
		result += chunk("SGMT", data);
	}
	return form("HDTA", form("0001", result));
}

// AROA without fixed heights, 10 m wide, with a stored height profile for each segment. 0006 adds an empty height
// list and the flag, off. The edge band is half the half-width: core to 2.5 m, band to 5 m.
std::string profileRoadRecord(const std::vector<std::pair<float, float>>& points, const std::vector<RoadProfile>& segments, const char* version = "0006") {
	const bool withList = std::string(version) == "0006";
	std::string data = littleEndian(points.size());
	for (const auto& point : points)
		data += floatBytes(point.first) + floatBytes(point.second);
	if (withList)
		data += littleEndian(0);
	data += floatBytes(10) + littleEndian(0) + littleEndian(3) + floatBytes(0.5f) + littleEndian(0) + floatBytes(0.5f);
	if (withList)
		data += littleEndian(0);
	return form("AROA", form(version, header("road") + form("DATA", profileChunks(segments) + chunk("DATA", data))));
}

// A straight road from (0, 0) to (100, 0) that climbs, dips and ends level.
std::string straightRoadRecord(const char* version = "0006") {
	return profileRoadRecord({{0, 0}, {100, 0}}, {{{{0, 10, 0}, {25, 14, 0}, {50, 12, 0}, {75, 20, 0}, {100, 20, 0}}}}, version);
}

// ARIV 0005: a river from (0, 0) to (200, 0), 40 m wide and 5 m deep, along a profile that climbs from 10 to 30. The
// edge band is half the width left by the river's own narrowing.
std::string riverRecord(bool withProfile = true) {
	std::vector<RoadProfile> profile;
	if (withProfile)
		profile.push_back({{{0, 10, 0}, {100, 20, 0}, {200, 30, 0}}});
	std::string data = littleEndian(2) + floatBytes(0) + floatBytes(0) + floatBytes(200) + floatBytes(0);
	data += floatBytes(40) + littleEndian(1) + littleEndian(2) + littleEndian(3) + floatBytes(0.5f) + floatBytes(5) + floatBytes(1);
	data += littleEndian(0) + floatBytes(2) + floatBytes(30) + floatBytes(2) + std::string("water\0", 6);
	return form("ARIV", form("0005", header("river") + form("DATA", profileChunks(profile) + chunk("DATA", data))));
}

// FBIT: bitmap 0, linear feathering, range 0.2 to 0.8; 0001 adds the gain.
std::string bitmapFilterRecord(const char* version, float gain) {
	std::string parm = littleEndian(0) + littleEndian(0) + floatBytes(0) + floatBytes(0.2f) + floatBytes(0.8f);
	if (std::string(version) == "0001")
		parm += floatBytes(gain);
	return form("FBIT", form(version, header("bitmap") + form("DATA", chunk("PARM", parm))));
}

template<class T>
void readRecord(const std::string& record, T& object) {
	std::string data = record;
	IffStream stream;
	ASSERT_TRUE(stream.parseChunks(reinterpret_cast<uint8*>(&data[0]), data.size(), "record.trn"));
	object.readObject(&stream);
}

float roadHeight(AffectorProceduralRule& road, float x, float y, float amount, float base) {
	road.process(x, y, amount, base, nullptr);
	return base;
}

void readLake(const std::string& record, BoundaryPolygon& lake) {
	std::string data = record;
	IffStream stream;
	ASSERT_TRUE(stream.parseChunks(reinterpret_cast<uint8*>(&data[0]), data.size(), "lake.trn"));
	lake.readObject(&stream);
}

int lakeWaterType(const std::string& record, float& height) {
	std::string data = record;
	IffStream stream;
	EXPECT_TRUE(stream.parseChunks(reinterpret_cast<uint8*>(&data[0]), data.size(), "lake.trn"));
	BoundaryPolygon lake;
	lake.readObject(&stream);
	height = lake.getLocalWaterTableHeight();
	EXPECT_TRUE(lake.containsPoint(5, 5));
	return lake.getWaterType();
}

std::string str16(const std::string& s) {
	return littleEndian(s.size(), 2) + s;
}

// The ribbon data layout (ribbon_file.h): one flat 10 m quad at height 7.
std::string ribbonFile(const std::string& terrain) {
	std::string out = "MTGR" + littleEndian(1) + str16(terrain) + littleEndian(1);
	out += str16("shader/wter_lava_01_slow_ribbon.sht") + floatBytes(64) + littleEndian(4);
	const float corners[][3] = {{0, 7, 0}, {10, 7, 0}, {10, 7, 10}, {0, 7, 10}};
	for (const auto& c : corners)
		out += floatBytes(c[0]) + floatBytes(c[1]) + floatBytes(c[2]) + floatBytes(0) + floatBytes(0) + floatBytes(0);
	out += littleEndian(6);
	for (uint32 i : {0, 1, 2, 0, 2, 3})
		out += littleEndian(i, 2);
	return out;
}

std::string readFile(const std::string& path) {
	std::ifstream in(path, std::ios::binary);
	return std::string(std::istreambuf_iterator<char>(in), std::istreambuf_iterator<char>());
}
// A terrain with nothing but its global water table, of type 0.
class GlobalTableTerrain : public ProceduralTerrainAppearance {
public:
	GlobalTableTerrain(float height) {
		useGlobalWaterTable = 1;
		globalWaterTableHeight = height;
	}
};

// Flat ground at 3 m, with a lake of type 0 from (0, 0) to (100, 100) unless lakeHeight is NAN.
class FlatTerrain : public TerrainAppearance {
	float lakeHeight;

public:
	FlatTerrain(float lakeHeight) : lakeHeight(lakeHeight) {
	}

	bool load(IffStream*) override {
		return true;
	}

	float getSize() const override {
		return 1024;
	}

	float getHeight(float, float) const override {
		return 3;
	}

	bool getWater(float x, float y, float& waterHeight) const override {
		if (std::isnan(lakeHeight) || x < 0 || y < 0 || x > 100 || y > 100)
			return false;

		waterHeight = lakeHeight;
		return true;
	}
};

// FlatTerrain with ribbonFile's quad.
class RibbonTerrainManager : public TerrainManager {
public:
	RibbonTerrainManager(float lakeHeight = NAN) {
		std::string data = ribbonFile("terrain/mustafar.trn");
		terrainData = new FlatTerrain(lakeHeight);
		EXPECT_TRUE(loadRibbonSurface(reinterpret_cast<const uint8*>(data.data()), data.size(), "terrain/mustafar.trn", ribbonSurface));
	}
};
}  // namespace

TEST(BoundaryPolygonTest, Reads0006WaterType) {
	float height = 0;
	EXPECT_EQ(1, lakeWaterType(lakeRecord(true, 1), height));
	EXPECT_FLOAT_EQ(5, height);
	EXPECT_EQ(0, lakeWaterType(lakeRecord(true, 0), height));
}

TEST(BoundaryPolygonTest, Reads0005AsType0) {
	float height = 0;
	EXPECT_EQ(0, lakeWaterType(lakeRecord(false, 0), height));
	EXPECT_FLOAT_EQ(5, height);
}

// The water at a point is the highest surface there: Mustafar's lava sea (0 m) is listed before the higher lakes
// inside it, and four lakes at Naboo's Keren lie inside a lower one.
TEST(WaterSurfaceTest, HighestSurfaceWinsInEitherOrder) {
	BoundaryPolygon sea, lake;
	readLake(lakeRecord(true, 1, 0, 100), sea);
	readLake(lakeRecord(true, 0, 5, 10), lake);

	for (bool seaFirst : {true, false}) {
		ProceduralTerrainAppearance terrain;
		terrain.insertWaterBoundary(seaFirst ? &sea : &lake);
		terrain.insertWaterBoundary(seaFirst ? &lake : &sea);

		float height = -1;
		int type = -1;
		ASSERT_TRUE(terrain.getWater(5, 5, height, type));
		EXPECT_FLOAT_EQ(5, height);
		EXPECT_EQ(0, type);
		ASSERT_TRUE(terrain.getWater(50, 50, height, type));
		EXPECT_FLOAT_EQ(0, height);
		EXPECT_EQ(1, type);
		EXPECT_FALSE(terrain.getWater(150, 150, height, type));
		ASSERT_TRUE(terrain.getWater(5, 5, height));
		EXPECT_FLOAT_EQ(5, height);
	}
}

TEST(WaterSurfaceTest, FirstInTheFileWinsAtEqualHeights) {
	BoundaryPolygon lava, water;
	readLake(lakeRecord(true, 1, 5), lava);
	readLake(lakeRecord(true, 0, 5), water);
	ProceduralTerrainAppearance lavaFirst, waterFirst;
	lavaFirst.insertWaterBoundary(&lava);
	lavaFirst.insertWaterBoundary(&water);
	waterFirst.insertWaterBoundary(&water);
	waterFirst.insertWaterBoundary(&lava);

	float height = -1;
	int type = -1;
	ASSERT_TRUE(lavaFirst.getWater(5, 5, height, type));
	EXPECT_EQ(1, type);
	ASSERT_TRUE(waterFirst.getWater(5, 5, height, type));
	EXPECT_EQ(0, type);
}

// The global water table is one more surface, of type 0.
TEST(WaterSurfaceTest, GlobalTableIsOneMoreSurface) {
	BoundaryPolygon lava;
	readLake(lakeRecord(true, 1, 5), lava);
	GlobalTableTerrain above(8), below(2);
	above.insertWaterBoundary(&lava);
	below.insertWaterBoundary(&lava);

	float height = -1;
	int type = -1;
	ASSERT_TRUE(above.getWater(5, 5, height, type));
	EXPECT_FLOAT_EQ(8, height);
	EXPECT_EQ(0, type);
	ASSERT_TRUE(below.getWater(5, 5, height, type));
	EXPECT_FLOAT_EQ(5, height);
	EXPECT_EQ(1, type);
	ASSERT_TRUE(below.getWater(50, 50, height, type));
	EXPECT_FLOAT_EQ(2, height);
	EXPECT_EQ(0, type);
}

// At equal heights the global table comes before the boundaries, and both before the ribbons, as in the client.
TEST(WaterSurfaceTest, GlobalTableWinsAtEqualHeights) {
	BoundaryPolygon lava;
	readLake(lakeRecord(true, 1, 5), lava);
	GlobalTableTerrain terrain(5);
	terrain.insertWaterBoundary(&lava);

	float height = -1;
	int type = -1;
	ASSERT_TRUE(terrain.getWater(5, 5, height, type));
	EXPECT_FLOAT_EQ(5, height);
	EXPECT_EQ(0, type);
}

TEST(WaterSurfaceTest, LakeWinsOverARibbonAtEqualHeights) {
	RibbonTerrainManager terrain(7);
	float height = -1;
	int type = -1;
	ASSERT_TRUE(terrain.getWaterHeightAndType(5, 5, height, type));
	EXPECT_FLOAT_EQ(7, height);
	EXPECT_EQ(0, type);
}

// The ribbon quad of ribbonFile lies at 7 m over (0, 0) to (10, 10); the lake reaches to (100, 100).
TEST(WaterSurfaceTest, RibbonsCountAsLava) {
	for (float lakeHeight : {5.f, 9.f}) {
		RibbonTerrainManager terrain(lakeHeight);
		float height = -1;
		int type = -1;
		ASSERT_TRUE(terrain.getWaterHeightAndType(5, 5, height, type));
		EXPECT_FLOAT_EQ(lakeHeight < 7 ? 7 : 9, height);
		EXPECT_EQ(lakeHeight < 7 ? 1 : 0, type);
		ASSERT_TRUE(terrain.getWaterHeight(5, 5, height));
		EXPECT_FLOAT_EQ(lakeHeight < 7 ? 7 : 9, height);
		ASSERT_TRUE(terrain.getWaterHeightAndType(50, 50, height, type));
		EXPECT_FLOAT_EQ(lakeHeight, height);
		EXPECT_EQ(0, type);
		EXPECT_FALSE(terrain.getWaterHeight(150, 150, height));
	}
}

TEST(WaterSurfaceTest, RibbonWithoutALake) {
	RibbonTerrainManager terrain;
	float height = -1;
	int type = -1;
	ASSERT_TRUE(terrain.getWaterHeightAndType(5, 5, height, type));
	EXPECT_FLOAT_EQ(7, height);
	EXPECT_EQ(1, type);
	EXPECT_FALSE(terrain.getWaterHeight(20, 5, height));
	EXPECT_TRUE(terrain.hasLava());
}

// The ground is the terrain's own under a river: FlatTerrain's 3 m, with the surface at 7.
TEST(WaterSurfaceTest, GroundUnderARiverIsTheTerrain) {
	RibbonTerrainManager terrain;
	EXPECT_FLOAT_EQ(3, terrain.getUnCachedHeight(5, 5));
	EXPECT_FLOAT_EQ(3, terrain.getUnCachedHeight(20, 5));
}

TEST(WaterSurfaceTest, LavaRaisesAFloorAndWaterDoesNot) {
	RibbonTerrainManager river, lake(9);
	EXPECT_FLOAT_EQ(6.8f, river.getLavaHeldHeight(5, 5, 3, 1));
	EXPECT_FLOAT_EQ(7.5f, river.getLavaHeldHeight(5, 5, 7.5f, 1));
	EXPECT_FLOAT_EQ(3, river.getLavaHeldHeight(20, 5, 3, 1));
	EXPECT_FLOAT_EQ(3, lake.getLavaHeldHeight(5, 5, 3, 1));
}

TEST(RibbonLoadTest, LoadsShippedFormat) {
	std::string data = ribbonFile("terrain/mustafar.trn");
	RibbonSurface surface;
	ASSERT_TRUE(loadRibbonSurface(reinterpret_cast<const uint8*>(data.data()), data.size(), "terrain/mustafar.trn", surface));
	float height = 0;
	ASSERT_TRUE(surface.surfaceAt(5, 5, height));
	EXPECT_FLOAT_EQ(7, height);
	EXPECT_FALSE(surface.surfaceAt(20, 5, height));
}

TEST(RibbonLoadTest, MissingDataIsEmpty) {
	RibbonSurface surface;
	EXPECT_FALSE(loadRibbonSurface(nullptr, 0, "terrain/mustafar.trn", surface));
	EXPECT_TRUE(surface.empty());
	std::string bad = "MTGR";
	EXPECT_FALSE(loadRibbonSurface(reinterpret_cast<const uint8*>(bad.data()), bad.size(), "terrain/mustafar.trn", surface));
	EXPECT_TRUE(surface.empty());
}

TEST(RibbonLoadTest, OtherTerrainIsEmpty) {
	std::string data = ribbonFile("terrain/tatooine.trn");
	RibbonSurface surface;
	EXPECT_FALSE(loadRibbonSurface(reinterpret_cast<const uint8*>(data.data()), data.size(), "terrain/mustafar.trn", surface));
	EXPECT_TRUE(surface.empty());
}

// The client keeps its own copies of the shared lava files; the test skips when its folder is not given.
TEST(RibbonLoadTest, CopiesMatchClient) {
	const char* clientDir = std::getenv("LAVA_CLIENT_SRC");
	if (clientDir == nullptr || *clientDir == '\0')
		GTEST_SKIP() << "set LAVA_CLIENT_SRC to the client folder with the shared lava files";
	std::string client = clientDir;
	if (client.back() != '/')
		client += "/";
	const std::string core3 = __FILE__;
	const std::string here = core3.substr(0, core3.rfind("/tests/")) + "/terrain/ribbon/";
	for (const char* name : {"lava_rule.h", "ribbon_surface.h", "ribbon_surface.cpp", "ribbon_file.h"}) {
		std::string ours = readFile(here + name);
		EXPECT_FALSE(ours.empty()) << name;
		EXPECT_EQ(ours, readFile(client + name)) << name;
	}
}

// NGE's BPOL 0007 has the 0006 layout: the water type after the shader size.
TEST(BoundaryPolygonTest, Reads0007WaterType) {
	float height = 0;
	EXPECT_EQ(1, lakeWaterType(lakeRecord(true, 1, 5, 10, "0007"), height));
	EXPECT_FLOAT_EQ(5, height);
	EXPECT_EQ(0, lakeWaterType(lakeRecord(true, 0, 5, 10, "0007"), height));
}

TEST(BoundaryRectangleTest, Reads0004WaterType) {
	BoundaryRectangle lava, water;
	readRecord(rectangleRecord("0004", 1), lava);
	readRecord(rectangleRecord("0004", 0), water);
	EXPECT_EQ(1, lava.getWaterType());
	EXPECT_EQ(0, water.getWaterType());
	EXPECT_FLOAT_EQ(5, lava.getLocalWaterTableHeight());
	EXPECT_TRUE(lava.containsPoint(5, 5));
}

TEST(BoundaryRectangleTest, Reads0003AsType0) {
	BoundaryRectangle rectangle;
	readRecord(rectangleRecord("0003", 1), rectangle);
	EXPECT_EQ(0, rectangle.getWaterType());
	EXPECT_FLOAT_EQ(5, rectangle.getLocalWaterTableHeight());
}

TEST(WaterSurfaceTest, LavaRectangleIsALavaSurface) {
	BoundaryRectangle lava;
	readRecord(rectangleRecord("0004", 1, 7), lava);
	ProceduralTerrainAppearance terrain;
	terrain.insertWaterBoundary(&lava);

	float height = -1;
	int type = -1;
	ASSERT_TRUE(terrain.getWater(5, 5, height, type));
	EXPECT_FLOAT_EQ(7, height);
	EXPECT_EQ(1, type);
	EXPECT_TRUE(terrain.hasWaterType(1));
}

// NGE's fixed-height roads (AROA 0006 with its flag): the core takes the road height, the feather band blends
// towards it, and the layer amount only has to be above 0.
TEST(FixedHeightRoadTest, CoreTakesTheRoadHeight) {
	AffectorRoad road;
	readRecord(roadRecord(1), road);
	EXPECT_FLOAT_EQ(15, roadHeight(road, 50, 0, 1, 0));
	EXPECT_FLOAT_EQ(15, roadHeight(road, 50, 2, 1, 100));
	EXPECT_FLOAT_EQ(12.5f, roadHeight(road, 25, -1, 1, 0));
}

TEST(FixedHeightRoadTest, LayerAmountIsNotAFactor) {
	AffectorRoad road;
	readRecord(roadRecord(1), road);
	EXPECT_FLOAT_EQ(15, roadHeight(road, 50, 0, 0.5f, 0));
	EXPECT_FLOAT_EQ(7, roadHeight(road, 50, 0, 0, 7));
}

TEST(FixedHeightRoadTest, FeatherBandBlendsTowardsTheRoad) {
	AffectorRoad road;
	readRecord(roadRecord(1), road);
	// Half-width 5, core 2.5: at 3.75 m from the centre line the linear weight is 0.5.
	EXPECT_NEAR(7.5f, roadHeight(road, 50, 3.75f, 1, 0), 1e-4);
	EXPECT_NEAR(12.5f, roadHeight(road, 50, -3.75f, 1, 10), 1e-4);
}

TEST(FixedHeightRoadTest, OutsideHalfTheWidthIsUntouched) {
	AffectorRoad road;
	readRecord(roadRecord(1), road);
	EXPECT_FLOAT_EQ(7, roadHeight(road, 50, 5.5f, 1, 7));
	EXPECT_FLOAT_EQ(7, roadHeight(road, 106, 0, 1, 7));
}

// A road without fixed heights (AROA 0006, flag off) follows the game's rule: the stored profile at the nearest point
// of the centre line in the core, and a straight blend to the ground over the edge band.
TEST(ProfileRoadTest, CoreFollowsTheStoredProfile) {
	AffectorRoad road;
	readRecord(straightRoadRecord(), road);
	EXPECT_FLOAT_EQ(10, roadHeight(road, 0, 1, 1, 0));
	EXPECT_FLOAT_EQ(12, roadHeight(road, 12.5f, 0, 1, 0));
	EXPECT_FLOAT_EQ(12, roadHeight(road, 50, 2, 1, 100));
	EXPECT_FLOAT_EQ(15.2f, roadHeight(road, 60, -2.5f, 1, 0));
	EXPECT_FLOAT_EQ(20, roadHeight(road, 90, 0, 1, 0));
}

TEST(ProfileRoadTest, EdgeBandBlendsToTheGround) {
	AffectorRoad road;
	readRecord(straightRoadRecord(), road);
	// The ground's share is distance / half the width, whatever the record's feather function says.
	EXPECT_NEAR(3, roadHeight(road, 50, 3.75f, 1, 0), 1e-4);
	EXPECT_NEAR(12 + 8 * 0.9f, roadHeight(road, 50, -4.5f, 1, 20), 1e-4);
}

// The blend starts at the core's share of the ground, not at 0, so the height steps at the core's edge. That step is
// the game's own: the client draws it, so it must stay.
TEST(ProfileRoadTest, StepAtTheCoreEdgeIsTheGames) {
	AffectorRoad road;
	readRecord(straightRoadRecord(), road);
	EXPECT_FLOAT_EQ(12, roadHeight(road, 50, 2.5f, 1, 0));
	EXPECT_NEAR(5.976f, roadHeight(road, 50, 2.51f, 1, 0), 1e-3);
}

TEST(ProfileRoadTest, OutsideTheWidthIsUntouched) {
	AffectorRoad road;
	readRecord(straightRoadRecord(), road);
	EXPECT_FLOAT_EQ(7, roadHeight(road, 50, 5, 1, 7));
	EXPECT_FLOAT_EQ(7, roadHeight(road, 50, -5.01f, 1, 7));
	EXPECT_FLOAT_EQ(7, roadHeight(road, 106, 0, 1, 7));
	// Past the end, within the width of the last control point.
	EXPECT_NEAR(8, roadHeight(road, 103, 0, 1, 0), 1e-4);
}

TEST(ProfileRoadTest, LayerAmountIsNotAFactor) {
	AffectorRoad road;
	readRecord(straightRoadRecord(), road);
	EXPECT_FLOAT_EQ(12, roadHeight(road, 50, 0, 0.5f, 0));
	EXPECT_FLOAT_EQ(7, roadHeight(road, 50, 0, 0, 7));
}

TEST(ProfileRoadTest, WholeRoadBeyond500Metres) {
	AffectorRoad road;
	readRecord(profileRoadRecord({{0, 0}, {1000, 0}}, {{{{0, 0, 0}, {500, 5, 0}, {1000, 30, 0}}}}), road);
	EXPECT_FLOAT_EQ(15, roadHeight(road, 700, 0, 1, 99));
}

// The second segment runs along y, towards smaller y. Each point takes the segment nearest to it, and outside the
// bend the control point, whose height is the next segment's first.
TEST(ProfileRoadTest, BendTakesTheNearestSegment) {
	AffectorRoad road;
	readRecord(profileRoadRecord({{0, 0}, {100, 0}, {100, -100}},
		{{{{0, 10, 0}, {50, 10, 0}, {100, 20, 0}}}, {{{100, 22, 0}, {100, 30, -50}, {100, 60, -100}}}}), road);
	EXPECT_FLOAT_EQ(19, roadHeight(road, 95, 1, 1, 0));
	EXPECT_FLOAT_EQ(22.8f, roadHeight(road, 101, -5, 1, 0));
	EXPECT_FLOAT_EQ(45, roadHeight(road, 98, -75, 1, 0));
	EXPECT_FLOAT_EQ(22, roadHeight(road, 101, 1, 1, 0));
}

// The game divides 0 by 0 where the point looked up is the profile's end with the smaller coordinate. Core3 and our
// client return that end's height instead.
TEST(ProfileRoadTest, ProfileEndsHaveAHeight) {
	HeightData profile;
	readRecord(profileChunks({{{{0, 10, 0}, {50, 14, 0}, {100, 20, 0}}}, {{{100, 20, 0}, {50, 14, 0}, {0, 10, 0}}}}), profile);
	const float ends[][3] = {{-1, 10}, {0, 10}, {100, 20}, {101, 20}};
	for (int segment = 0; segment < 2; ++segment) {
		for (const auto& end : ends) {
			float height = NAN;
			EXPECT_TRUE(profile.getHeight({end[0], 0, 0, segment, true}, height));
			EXPECT_FLOAT_EQ(end[1], height) << "segment " << segment << ", x " << end[0];
		}
	}

	float height = 5;
	EXPECT_FALSE(profile.getHeight({0, 0, 0, 2, true}, height));
	EXPECT_FLOAT_EQ(5, height);
}

// Every other planet's roads are AROA 0005, which has no place for fixed heights. The rule is the same.
TEST(ProfileRoadTest, OtherPlanetsFollowTheSameRule) {
	AffectorRoad road, mustafar;
	readRecord(straightRoadRecord("0005"), road);
	readRecord(straightRoadRecord("0006"), mustafar);
	EXPECT_FLOAT_EQ(15.2f, roadHeight(road, 60, -2.5f, 1, 0));
	EXPECT_NEAR(3, roadHeight(road, 50, 3.75f, 1, 0), 1e-4);

	for (float x = -6; x <= 106; x += 0.7f) {
		for (float y = -6; y <= 6; y += 0.3f)
			EXPECT_EQ(roadHeight(mustafar, x, y, 1, 7), roadHeight(road, x, y, 1, 7)) << x << ", " << y;
	}
}

// The game narrows a river with noise along its length. At every whole 100 m the noise is exactly half, so here the
// river reaches 10 m from its centre line and its bed 5 m.
TEST(RiverTest, BedIsTheTrenchDepthBelowTheProfile) {
	AffectorRiver river;
	readRecord(riverRecord(), river);
	EXPECT_NEAR(15, roadHeight(river, 100, 0, 1, 30), 1e-4);
	EXPECT_NEAR(15, roadHeight(river, 100, -4.9f, 1, 30), 1e-4);
	EXPECT_NEAR(5, roadHeight(river, 0, 4.9f, 1, 30), 1e-4);
	EXPECT_NEAR(25, roadHeight(river, 200, 4.9f, 1, 30), 1e-4);
}

TEST(RiverTest, BankBlendsWithTheSquareOfTheDistance) {
	AffectorRiver river;
	readRecord(riverRecord(), river);
	EXPECT_NEAR(15 + 15 * 0.64f, roadHeight(river, 100, 8, 1, 30), 1e-3);
	EXPECT_NEAR(15 + 15 * 0.36f, roadHeight(river, 100, -6, 1, 30), 1e-3);
}

TEST(RiverTest, OutsideTheNarrowedWidthIsUntouched) {
	AffectorRiver river;
	readRecord(riverRecord(), river);
	EXPECT_FLOAT_EQ(30, roadHeight(river, 100, 10.1f, 1, 30));
	EXPECT_FLOAT_EQ(30, roadHeight(river, 100, -21, 1, 30));
	EXPECT_FLOAT_EQ(30, roadHeight(river, 221, 0, 1, 30));
}

TEST(RiverTest, LayerAmountIsNotAFactor) {
	AffectorRiver river;
	readRecord(riverRecord(), river);
	EXPECT_NEAR(15, roadHeight(river, 100, 0, 0.5f, 30), 1e-4);
	EXPECT_FLOAT_EQ(30, roadHeight(river, 100, 0, 0, 30));
}

TEST(RiverTest, WithoutAProfileTheGroundStays) {
	AffectorRiver river;
	readRecord(riverRecord(false), river);
	EXPECT_FLOAT_EQ(30, roadHeight(river, 100, 0, 1, 30));
}

// The terrain only runs affectors that say they change heights and are switched on.
TEST(RiverTest, TheTerrainRunsIt) {
	AffectorRiver river;
	readRecord(riverRecord(), river);
	AffectorProceduralRule& affector = river;
	EXPECT_TRUE(affector.isHeightTypeAffector());
	EXPECT_FALSE(affector.isEnvoronmentTypeAffector());
	EXPECT_TRUE(affector.isEnabled());
}

// A terrace (AHTR 0004) with 40 m steps; flatRatio is the flat share of each step.
float terraceHeight(float flatRatio, float base) {
	AffectorHeightTerrace terrace;
	readRecord(form("AHTR", form("0004", header("terrace") + chunk("DATA", floatBytes(flatRatio) + floatBytes(40)))), terrace);
	terrace.process(0, 0, 1, base, nullptr);
	return base;
}

TEST(TerraceTest, GroundAboveZeroTakesTheStepUnderneath) {
	EXPECT_FLOAT_EQ(40, terraceHeight(0.5f, 50));
	EXPECT_FLOAT_EQ(70, terraceHeight(0.5f, 75));
	EXPECT_FLOAT_EQ(40, terraceHeight(1, 75));
}

// Below 0 m too, the step is the one underneath, not the one above.
TEST(TerraceTest, GroundBelowZeroTakesTheStepUnderneath) {
	EXPECT_FLOAT_EQ(-60, terraceHeight(0.5f, -50));
	EXPECT_FLOAT_EQ(-10, terraceHeight(0.5f, -5));
	EXPECT_FLOAT_EQ(-80, terraceHeight(1, -50));
}

TEST(TerraceTest, GroundAtZeroStays) {
	EXPECT_FLOAT_EQ(0, terraceHeight(0.5f, 0));
	EXPECT_FLOAT_EQ(0, terraceHeight(1, 0));
}

// The game adds 4096 to a noise position in single precision, which rounds the position to 1/2048.
TEST(PerlinNoiseTest, PositionsAreRoundedLikeTheGames) {
	trn::ptat::Random random;
	random.setSeed(1234);
	PerlinNoise noise(&random);
	noise.init();

	double nearZero[] = {0.0001f, 0}, position[] = {12.3456f, -7.6543f}, rounded[] = {25284 / 2048., -15676 / 2048.};
	EXPECT_EQ(0, noise.noise2(nearZero));
	EXPECT_NE(0, noise.noise2(position));
	EXPECT_EQ(noise.noise2(rounded), noise.noise2(position));
	EXPECT_EQ(0, noise.noise1(0.0001f));
	EXPECT_EQ(noise.noise1(rounded[0]), noise.noise1(position[0]));
}

// FBIT 0001 adds a gain after the maximum. How NGE applies it is not decoded, and every one on Mustafar is 0, so
// the gain is kept and a non-zero one is logged as unsupported.
TEST(FilterBitmapTest, Reads0001Gain) {
	FilterBitmap plain, zero, gained;
	readRecord(bitmapFilterRecord("0000", 0), plain);
	EXPECT_FLOAT_EQ(0, plain.getGain());

	testing::internal::CaptureStdout();
	readRecord(bitmapFilterRecord("0001", 0), zero);
	EXPECT_EQ("", testing::internal::GetCapturedStdout());
	EXPECT_FLOAT_EQ(0, zero.getGain());

	testing::internal::CaptureStdout();
	readRecord(bitmapFilterRecord("0001", 0.25f), gained);
	EXPECT_NE(std::string::npos, testing::internal::GetCapturedStdout().find("gain"));
	EXPECT_FLOAT_EQ(0.25f, gained.getGain());
}

// RGRP 0004 with no families is accepted quietly; a 0004 group with families is still an error (its layout is
// not decoded).
TEST(RadialGroupTest, AcceptsAnEmpty0004Group) {
	RadialGroup empty, full;

	testing::internal::CaptureStdout();
	readRecord(form("RGRP", form("0004", "")), empty);
	EXPECT_EQ("", testing::internal::GetCapturedStdout());

	testing::internal::CaptureStdout();
	readRecord(form("RGRP", form("0004", form("RFAM", chunk("DATA", littleEndian(1))))), full);
	EXPECT_NE("", testing::internal::GetCapturedStdout());
}
