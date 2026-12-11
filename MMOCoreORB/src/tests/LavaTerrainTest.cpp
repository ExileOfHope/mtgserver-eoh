// Terrain records: water types on lake boundaries, NGE's fixed-height roads and filters, and the ribbon surface.
#include <cstdlib>
#include <cstring>
#include <fstream>
#include <iterator>
#include <string>

#include "gtest/gtest.h"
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

// Mustafar's lava sea (height 0) contains 40 higher lava lakes, listed after it. Lava contact needs the highest
// surface of that type at the point, not the first boundary found.
TEST(WaterSurfaceTest, HighestSurfaceOfTypeWins) {
	BoundaryPolygon sea, lake, water;
	readLake(lakeRecord(true, 1, 0, 100), sea);
	readLake(lakeRecord(true, 1, 5, 10), lake);
	readLake(lakeRecord(true, 0, 8, 10), water);
	ProceduralTerrainAppearance terrain;
	terrain.insertWaterBoundary(&sea);
	terrain.insertWaterBoundary(&lake);
	terrain.insertWaterBoundary(&water);

	float height = -1;
	ASSERT_TRUE(terrain.getWaterSurface(5, 5, 1, height));
	EXPECT_FLOAT_EQ(5, height);
	ASSERT_TRUE(terrain.getWaterSurface(50, 50, 1, height));
	EXPECT_FLOAT_EQ(0, height);
	ASSERT_TRUE(terrain.getWaterSurface(5, 5, 0, height));
	EXPECT_FLOAT_EQ(8, height);
	EXPECT_FALSE(terrain.getWaterSurface(150, 150, 1, height));
	EXPECT_FALSE(terrain.getWaterSurface(50, 50, 0, height));

	// getWater is unchanged: the first boundary found.
	int type = -1;
	ASSERT_TRUE(terrain.getWater(5, 5, height, type));
	EXPECT_FLOAT_EQ(0, height);
	EXPECT_EQ(1, type);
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

TEST(RibbonLoadTest, CopiesMatchDll) {
	// The client ribbon DLL's src folder; the test skips when it is unset.
	const char* dllDir = std::getenv("LAVA_RIBBON_DLL_SRC");
	if (dllDir == nullptr || *dllDir == '\0')
		GTEST_SKIP() << "set LAVA_RIBBON_DLL_SRC to the ribbon DLL's src folder";
	std::string dll = dllDir;
	if (dll.back() != '/')
		dll += "/";
	const std::string core3 = __FILE__;
	const std::string here = core3.substr(0, core3.rfind("/tests/")) + "/terrain/ribbon/";
	ASSERT_FALSE(readFile(dll + "ribbon_surface.h").empty()) << "no ribbon_surface.h in LAVA_RIBBON_DLL_SRC";
	for (const char* name : {"ribbon_file.h", "ribbon_file.cpp", "ribbon_surface.h", "ribbon_surface.cpp"}) {
		std::string theirs = readFile(dll + name);
		EXPECT_FALSE(theirs.empty()) << name;
		EXPECT_EQ(theirs, readFile(here + name)) << name;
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
	ASSERT_TRUE(terrain.getWaterSurface(5, 5, 1, height));
	EXPECT_FLOAT_EQ(7, height);
	EXPECT_FALSE(terrain.getWaterSurface(5, 5, 0, height));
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
