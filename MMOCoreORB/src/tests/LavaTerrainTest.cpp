// Terrain records: water types on lake boundaries, NGE's fixed-height roads and filters, and the ribbon surface.
#include <cmath>
#include <cstdlib>
#include <cstring>
#include <fstream>
#include <iterator>
#include <string>

#include "gtest/gtest.h"
#include "terrain/manager/TerrainManager.h" // before PerlinNoise.h, whose macros break gmock
#include "terrain/ProceduralTerrainAppearance.h"
#include "terrain/RadialGroup.h"
#include "terrain/layer/affectors/AffectorRoad.h"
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

float roadHeight(AffectorRoad& road, float x, float y, float amount, float base) {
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
