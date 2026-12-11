// Mustafar lava terrain: BPOL water type and the ribbon surface (LAVA_DAMAGE_PLAN.md Task 4).
#include "gtest/gtest.h"
#include "terrain/ProceduralTerrainAppearance.h"
#include "terrain/layer/boundaries/BoundaryPolygon.h"
#include "terrain/ribbon/RibbonLoad.h"

#include <cstdlib>
#include <cstring>
#include <fstream>
#include <iterator>
#include <string>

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

// A square lake from (0, 0) to (size, size), shader size 2. withType: version 0006 with the given type, else 0005.
std::string lakeRecord(bool withType, int waterType, float waterHeight = 5, float size = 10) {
	std::string data = littleEndian(4);
	const float corners[] = {0, 0, size, 0, size, size, 0, size};
	for (float c : corners)
		data += floatBytes(c);
	data += littleEndian(0) + floatBytes(0) + littleEndian(1) + floatBytes(waterHeight) + floatBytes(2);
	if (withType)
		data += littleEndian(waterType);
	data += std::string("wter_lava_01_still\0", 19);
	std::string header = form("IHDR", form("0001", chunk("DATA", littleEndian(1) + std::string("lake\0", 5))));
	return form("BPOL", form(withType ? "0006" : "0005", header + chunk("DATA", data)));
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
