/*
 * BasicTerrainTest.cpp
 *
 *  Created on: 06/09/2013
 *      Author: victor
 */

#include <cmath>
#include <cstdlib>
#include <fstream>
#include <iterator>
#include <memory>
#include <sstream>
#include <string>
#include <vector>

#include "gtest/gtest.h"
#include "gmock/gmock.h"

#include "templates/manager/DataArchiveStore.h"
#include "terrain/ProceduralTerrainAppearance.h"
#include "terrain/SpaceTerrainAppearance.h"
#include "conf/ConfigManager.h"
// AffectorRoad.h reaches PerlinNoise.h, whose B and N macros break headers included after it: keep these last.
#include "terrain/layer/boundaries/BoundaryPolygon.h"
#include "terrain/layer/boundaries/BoundaryRectangle.h"
#include "terrain/layer/affectors/AffectorRoad.h"

namespace {
// NGE's Mustafar terrain, its re-centred copy and a CSV of NGE's road heights (one row per test point: id, road,
// kind, x and z in NGE's frame and the live one, base, expected, weight, nearest, terrain_height, status) are not in
// the archives: the tests that need them read these variables and skip when they are unset.
const char* const kNgeTerrain = "MUSTAFAR_NGE_TRN";
const char* const kCandidateTerrain = "MUSTAFAR_CANDIDATE_TRN";
const char* const kRoadHeights = "MUSTAFAR_ROAD_HEIGHTS_CSV";
// The client's formula heights on the installed terrain/mustafar.trn, one "x y height" per line.
const char* const kClientHeights = "MUSTAFAR_CLIENT_HEIGHTS";
// A folder with the heights of the ground the client draws, one walked_<planet>.txt of "x y height flags" lines each.
const char* const kDrawnHeights = "CLIENT_DRAWN_HEIGHTS";

std::string envPath(const char* name) {
	const char* value = std::getenv(name);
	return value == nullptr ? "" : value;
}

std::string readFile(const std::string& path) {
	std::ifstream in(path, std::ios::binary);
	return std::string(std::istreambuf_iterator<char>(in), std::istreambuf_iterator<char>());
}

std::string archiveFile(const String& path) {
	int size = 0;
	byte* data = DataArchiveStore::instance()->getData(path, size);
	std::string bytes = data == nullptr || size <= 0 ? "" : std::string(reinterpret_cast<char*>(data), size);
	delete [] data;
	return bytes;
}

bool isNgeTerrain(const std::string& bytes) {
	return bytes.size() > 24 && bytes.compare(8, 4, "PTAT") == 0 && bytes.compare(20, 4, "0015") == 0;
}

bool loadTerrain(const std::string& bytes, const char* name, ProceduralTerrainAppearance& terrain) {
	std::string data = bytes;
	IffStream stream;
	return !data.empty() && stream.parseChunks(reinterpret_cast<uint8*>(&data[0]), data.size(), name) && terrain.load(&stream);
}

// Every FORM of this type in an IFF file, as standalone records in file order.
std::vector<std::string> formsOfType(const std::string& bytes, const char* type) {
	std::vector<std::string> out;
	for (size_t pos = bytes.find(type); pos != std::string::npos; pos = bytes.find(type, pos + 1)) {
		if (pos < 8 || bytes.compare(pos - 8, 4, "FORM") != 0)
			continue;
		const uint8* size = reinterpret_cast<const uint8*>(bytes.data() + pos - 4);
		out.push_back(bytes.substr(pos - 8, 8 + ((size[0] << 24) | (size[1] << 16) | (size[2] << 8) | size[3])));
	}
	return out;
}

template<class T>
std::unique_ptr<T> readRecord(const std::string& record) {
	std::unique_ptr<T> object(new T());
	std::string data = record;
	IffStream stream;
	if (stream.parseChunks(reinterpret_cast<uint8*>(&data[0]), data.size(), "record.trn"))
		object->readObject(&stream);
	return object;
}

struct RoadRow {
	int road;
	std::string kind, status;
	float x[2], z[2];  // [0] NGE's frame, [1] the live frame
	float base, expected, terrainHeight;
};

std::vector<RoadRow> readRoadRows(const std::string& path) {
	std::vector<RoadRow> rows;
	std::ifstream in(path);
	std::string line;
	std::getline(in, line);
	while (std::getline(in, line)) {
		if (!line.empty() && line.back() == '\r')
			line.pop_back();
		std::vector<std::string> f;
		std::stringstream fields(line);
		for (std::string cell; std::getline(fields, cell, ',');)
			f.push_back(cell);
		if (f.size() < 13)
			continue;
		RoadRow row;
		row.road = std::atoi(f[1].c_str());
		row.kind = f[2];
		row.x[0] = std::atof(f[3].c_str());
		row.z[0] = std::atof(f[4].c_str());
		row.x[1] = std::atof(f[5].c_str());
		row.z[1] = std::atof(f[6].c_str());
		row.base = std::atof(f[7].c_str());
		row.expected = std::atof(f[8].c_str());
		row.terrainHeight = f[11].empty() ? NAN : std::atof(f[11].c_str());
		row.status = f[12];
		rows.push_back(row);
	}
	return rows;
}

// Kind A rows: the road height in the core, through the whole terrain. B: the feather band. C: just outside.
char rowKind(const RoadRow& row) {
	if (row.status.compare(0, 5, "final") == 0)
		return 'A';
	return row.status == "depends on base" ? 'B' : (row.status == "untouched" ? 'C' : '?');
}

// One point inside a polygon: its vertex centroid if inside, else the first of a grid over its bounds.
bool pointInside(const BoundaryPolygon& polygon, float& x, float& y) {
	const Vector<Point2D*>& vertices = polygon.getVertices();
	x = y = 0;
	for (int i = 0; i < vertices.size(); ++i) {
		x += vertices.get(i)->x / vertices.size();
		y += vertices.get(i)->y / vertices.size();
	}
	for (int i = 0; i <= 64 * 64 && !polygon.containsPoint(x, y); ++i) {
		x = polygon.getMinX() + (polygon.getMaxX() - polygon.getMinX()) * ((i % 64) + 0.5f) / 64;
		y = polygon.getMinY() + (polygon.getMaxY() - polygon.getMinY()) * ((i / 64) + 0.5f) / 64;
	}
	return polygon.containsPoint(x, y);
}
}  // namespace

class BasicTerrainTest : public ::testing::Test {
public:

	BasicTerrainTest() {
		// Perform creation setup here.
		ConfigManager::instance()->loadConfigData();
		DataArchiveStore::instance()->loadTres(ConfigManager::instance()->getTrePath(), ConfigManager::instance()->getTreFiles());
	}

	~BasicTerrainTest() {
		// Clean up.
	}

	void SetUp() {
		// Perform setup of common constructs here.
		//DataArchiveStore
	}

	void TearDown() {
		// Perform clean up of common constructs here.
	}
};

TEST_F(BasicTerrainTest, LoadTestTerrainTest) {
	UniqueReference<IffStream*> stream(DataArchiveStore::instance()->openIffFile("terrain/test_terrain.trn"));

	ASSERT_TRUE(stream != nullptr);

	ProceduralTerrainAppearance terrain;

	terrain.readObject(stream);

	float x = -238;
	float y = -166;
	float res = terrain.getHeight(x, y);

	EXPECT_NEAR(res, 30.367649, 0.01);

	res = terrain.getHeight(-45.1f, 49.0f);

	EXPECT_NEAR(res, 83.3, 0.1);

	//printf("height at %f, %f is:%f\n", x, y, res);
}

TEST_F(BasicTerrainTest, LoadTestSpaceTerrain) {
	UniqueReference<IffStream*> stream(DataArchiveStore::instance()->openIffFile("terrain/space_corellia.trn"));

	ASSERT_TRUE(stream != nullptr);

	SpaceTerrainAppearance terrain;

	terrain.readObject(stream);
}

// The tests from here to OpenGroundMatchesTheClient, MustafarHeightsMatchTheClientFile and
// MustafarRoadHeightsThroughTheTerrain check the client's height formula, between its poles too. The ground creatures
// stand on is checked by TheGroundIsTheOneTheClientDraws and DrawnHeightsMatchTheClientFiles.

// PTAT 0015 (NGE's Mustafar, re-centred): the fixed-height roads at four control points and the Mensix plain away
// from the roads. Reads MUSTAFAR_CANDIDATE_TRN if set, else the installed terrain/mustafar.trn; skips until that is
// NGE's file.
TEST_F(BasicTerrainTest, LoadMustafarPostCUTerrain) {
	std::string candidate = envPath(kCandidateTerrain);
	std::string bytes = candidate.empty() ? archiveFile("terrain/mustafar.trn") : readFile(candidate);

	if (!isNgeTerrain(bytes))
		GTEST_SKIP() << "terrain/mustafar.trn is not PTAT 0015 yet; set " << kCandidateTerrain;

	ProceduralTerrainAppearance terrain;
	ASSERT_TRUE(loadTerrain(bytes, "terrain/mustafar.trn", terrain));

	const float fixedRoadPoints[][3] = {
		{314.f, -1321.f, 220.f}, {965.f, -2212.f, 203.f}, {431.5f, -2105.f, 110.f}, {-2421.f, 1769.f, 280.f}
	};

	for (const auto& point : fixedRoadPoints)
		EXPECT_NEAR(terrain.getFormulaHeight(point[0], point[1]), point[2], 0.01) << point[0] << ", " << point[1];

	EXPECT_NEAR(terrain.getFormulaHeight(409.5f, -1353.92f), 101.24, 0.1);
}

// Roads 01 to 04 and 10 have no fixed heights. The expected heights are the client's: road 02's shoulder by the lava,
// and road 01's first control point.
TEST_F(BasicTerrainTest, MustafarProfileRoadsMatchTheClient) {
	std::string bytes = archiveFile("terrain/mustafar.trn");

	if (!isNgeTerrain(bytes))
		GTEST_SKIP() << "terrain/mustafar.trn is not PTAT 0015 yet";

	ProceduralTerrainAppearance terrain;
	ASSERT_TRUE(loadTerrain(bytes, "terrain/mustafar.trn", terrain));

	const float clientHeights[][3] = {
		{-1480.f, -834.f, 72.4763f}, {-1094.949f, -746.265f, 61.178982f}, {-1084.42f, -749.191f, 45.679024f}, {-1091.716f, -739.277f, 53.426369f}
	};

	for (const auto& point : clientHeights)
		EXPECT_NEAR(terrain.getFormulaHeight(point[0], point[1]), point[2], 0.02) << point[0] << ", " << point[1];
}

namespace {
struct PlanetHeights {
	const char* name;
	std::vector<Vector3> points;  // x, y, height
};

// Checks getFormulaHeight, or getHeight for the ground the client draws.
void expectHeights(float (ProceduralTerrainAppearance::*getHeight)(float, float) const, const std::vector<PlanetHeights>& planets) {
	for (const PlanetHeights& planet : planets) {
		const std::string path = std::string("terrain/") + planet.name + ".trn";
		std::string bytes = archiveFile(path.c_str());

		if (bytes.empty())
			GTEST_SKIP() << path << " is not in the archives";

		ProceduralTerrainAppearance terrain;
		ASSERT_TRUE(loadTerrain(bytes, path.c_str(), terrain)) << path;

		for (const Vector3& point : planet.points)
			EXPECT_NEAR((terrain.*getHeight)(point.getX(), point.getY()), point.getZ(), 0.02) << planet.name << " " << point.getX() << ", " << point.getY();
	}
}
}  // namespace

// The other planets' roads and Dathomir's two rivers. The expected heights are the client's, at road cores, road edge
// bands, river beds and river banks; the last Dathomir point is just outside a river.
TEST_F(BasicTerrainTest, RoadsAndRiversMatchTheClient) {
	expectHeights(&ProceduralTerrainAppearance::getFormulaHeight, {
		{"corellia", {{-3280.6201f, 2870.9677f, 58.445564f}, {-3442.487f, 3341.7532f, 78.f}}},
		{"dantooine", {{-602.4573f, 2511.5043f, 3.f}, {-681.1817f, 2323.7348f, 2.551754f}}},
		{"dathomir", {{263.4211f, 4732.3667f, 347.101562f}, {3132.4549f, 1623.9871f, 86.87072f},
			{3623.1053f, 1554.0789f, 77.481667f}, {3614.915f, 1561.4219f, 85.783104f}, {3009.3333f, 1332.6667f, 65.626991f},
			{3006.691f, 1342.3112f, 70.237984f}, {3614.1704f, 1562.0895f, 87.824722f}}},
		{"endor", {{-3027.45f, 5099.f, 136.999054f}, {3611.25f, 4804.f, 79.556f}}},
		{"naboo", {{5182.3572f, -1498.6892f, 344.637726f}, {4802.1075f, -1484.8572f, 336.496796f}}},
		{"tatooine", {{-12.4092f, -5480.0639f, 30.f}, {-909.4934f, -3834.2609f, 19.314688f}}},
		{"yavin4", {{-2720.8177f, -3772.8141f, 67.253136f}, {-2719.5166f, -3769.5111f, 75.480728f}}}
	});
}

// Open ground. The expected heights are the client's. Endor and Naboo have terraces below 0 m; on Dathomir and Yavin 4
// the noise's rounding decides on which side of a sharp edge the point lies.
TEST_F(BasicTerrainTest, OpenGroundMatchesTheClient) {
	expectHeights(&ProceduralTerrainAppearance::getFormulaHeight, {
		{"dathomir", {{-511.5f, 2048.5f, 82.099869f}, {4352.5f, 5376.5f, 57.296734f}}},
		{"endor", {{5632.5f, 5376.5f, 129.846298f}, {512.5f, 3072.5f, 138.135223f}}},
		{"naboo", {{1536.5f, -7423.5f, -293.457397f}}},
		{"yavin4", {{3584.5f, -5631.5f, 86.456444f}, {2560.5f, -511.5f, 168.21077f}}}
	});
}

// The ground the client draws, and stands creatures on, between the 2 m points where its formula is worked out. The
// formula is 0.15 to 2.4 m away at these points. The second one is at a road or river on the planets that have them, the
// third where the terraces below 0 m or the noise's rounding matter.
TEST_F(BasicTerrainTest, TheGroundIsTheOneTheClientDraws) {
	expectHeights(&ProceduralTerrainAppearance::getHeight, {
		{"corellia", {{2539.0913f, 4544.7262f, 17.033485f}, {-3271.3044f, 2836.7123f, 51.579178f}}},
		{"dantooine", {{408.222f, 4334.7327f, -1.36131f}, {-662.7845f, 2376.6688f, 3.78749f}}},
		{"dathomir", {{555.25f, 3422.25f, 126.959694f}, {608.919f, 4590.1215f, 240.973236f}, {-4889.8477f, 678.1214f, 77.096786f}}},
		{"endor", {{-4018.0919f, 5338.5254f, 92.396019f}, {3607.45f, 5093.f, 203.225449f}, {-741.049f, -5080.3398f, -5.963016f}}},
		{"lok", {{-754.077f, 4118.8059f, 47.21088f}, {643.25f, 5234.25f, 4.60809f}}},
		{"mustafar", {{-2472.695f, 1716.6328f, 399.354462f}, {-2454.264f, 858.9885f, 145.772171f}}},
		{"naboo", {{6035.5264f, -6824.0357f, 1.081857f}, {4544.3095f, -1289.5067f, 315.840729f}, {-1200.9164f, -7996.8487f, -338.001343f}}},
		{"rori", {{-5458.9389f, -4393.8688f, 102.993248f}, {4240.5813f, 1101.4775f, 102.536316f}}},
		{"talus", {{5566.8614f, 6576.5288f, 158.317429f}, {3896.2623f, -5126.5342f, 89.444237f}}},
		{"tatooine", {{423.1745f, -1081.6011f, 175.759338f}, {-4069.f, 6290.4069f, 32.558525f}}},
		{"yavin4", {{-1475.8715f, -2892.1142f, 79.737831f}, {-2720.3948f, -3788.1246f, 66.806526f}, {-5434.75f, 4769.25f, 91.321701f}}}
	});
}

TEST_F(BasicTerrainTest, DrawnHeightsMatchTheClientFiles) {
	const std::string folder = envPath(kDrawnHeights);

	if (folder.empty())
		GTEST_SKIP() << "set " << kDrawnHeights;

	for (const char* planet : {"corellia", "dantooine", "dathomir", "endor", "lok", "mustafar", "naboo", "rori", "talus", "tatooine", "yavin4"}) {
		const std::string path = std::string("terrain/") + planet + ".trn";
		ProceduralTerrainAppearance terrain;
		ASSERT_TRUE(loadTerrain(archiveFile(path.c_str()), path.c_str(), terrain)) << path;

		std::ifstream in(folder + "/walked_" + planet + ".txt");
		float x, y, expected, largest = 0;
		std::string flags;
		int points = 0, over = 0;
		while (in >> x >> y >> expected >> flags) {
			float difference = std::fabs(terrain.getHeight(x, y) - expected);
			++points;
			largest = std::max(largest, difference);
			if (!(difference <= 0.02f))
				++over;
		}
		EXPECT_TRUE(in.eof()) << planet << ": unreadable line after " << points << " points";
		EXPECT_GT(points, 0) << planet;
		EXPECT_EQ(0, over) << planet << ": of " << points << "; largest difference " << largest;
		std::cout << planet << ": " << points << " points, largest difference " << largest << std::endl;
	}
}

TEST_F(BasicTerrainTest, MustafarHeightsMatchTheClientFile) {
	const std::string path = envPath(kClientHeights);

	if (path.empty())
		GTEST_SKIP() << "set " << kClientHeights;

	ProceduralTerrainAppearance terrain;
	ASSERT_TRUE(loadTerrain(archiveFile("terrain/mustafar.trn"), "terrain/mustafar.trn", terrain));

	std::ifstream in(path);
	float x, y, expected, largest = 0;
	int points = 0, over = 0;
	while (in >> x >> y >> expected) {
		float difference = std::fabs(terrain.getFormulaHeight(x, y) - expected);
		++points;
		largest = std::max(largest, difference);
		if (!(difference <= 0.02f) && over++ < 5)
			ADD_FAILURE() << x << ", " << y << " is off by " << difference;
	}
	EXPECT_TRUE(in.eof()) << "unreadable line after " << points << " points";
	EXPECT_GT(points, 0);
	EXPECT_EQ(0, over) << "of " << points << "; largest difference " << largest;
}

// The CSV's 1,344 kind A rows, through the whole terrain, within 0.01 m: on NGE's file in NGE's frame and on the
// re-centred copy in the live frame.
TEST_F(BasicTerrainTest, MustafarRoadHeightsThroughTheTerrain) {
	const std::string csv = envPath(kRoadHeights);
	const std::string files[2] = {envPath(kNgeTerrain), envPath(kCandidateTerrain)};

	if (csv.empty() || (files[0].empty() && files[1].empty()))
		GTEST_SKIP() << "set " << kRoadHeights << " and " << kNgeTerrain << " or " << kCandidateTerrain;

	std::vector<RoadRow> rows = readRoadRows(csv);
	int kindA = 0;
	for (const RoadRow& row : rows)
		kindA += rowKind(row) == 'A';
	ASSERT_EQ(1344, kindA);

	for (int frame = 0; frame < 2; ++frame) {
		if (files[frame].empty())
			continue;

		std::string bytes = readFile(files[frame]);
		ASSERT_TRUE(isNgeTerrain(bytes)) << files[frame];
		ProceduralTerrainAppearance terrain;
		ASSERT_TRUE(loadTerrain(bytes, "terrain/mustafar.trn", terrain)) << files[frame];

		int over = 0;
		float largest = 0;
		for (const RoadRow& row : rows) {
			if (rowKind(row) != 'A')
				continue;
			float difference = std::fabs(terrain.getFormulaHeight(row.x[frame], row.z[frame]) - row.terrainHeight);
			largest = std::max(largest, difference);
			if (difference > 0.01f && over++ < 5)
				ADD_FAILURE() << files[frame] << ": road " << row.road << " " << row.kind << " off by " << difference;
		}
		EXPECT_EQ(0, over) << files[frame] << ": largest difference " << largest;
	}
}

// Kinds B (the feather band, 0.02 m) and C (just outside, unchanged) on the road function alone, given the CSV's
// base height. The CSV numbers the roads in file order; each is read from its own AROA record. Kind A (the core,
// 0.01 m, whatever the base) runs on the function too, which also checks that numbering.
TEST_F(BasicTerrainTest, MustafarRoadHeightsOnTheFunction) {
	const std::string csv = envPath(kRoadHeights);
	const std::string files[2] = {envPath(kNgeTerrain), envPath(kCandidateTerrain)};

	if (csv.empty() || (files[0].empty() && files[1].empty()))
		GTEST_SKIP() << "set " << kRoadHeights << " and " << kNgeTerrain << " or " << kCandidateTerrain;

	std::vector<RoadRow> rows = readRoadRows(csv);

	for (int frame = 0; frame < 2; ++frame) {
		if (files[frame].empty())
			continue;

		std::vector<std::unique_ptr<AffectorRoad>> roads;
		for (const std::string& record : formsOfType(readFile(files[frame]), "AROA"))
			roads.push_back(readRecord<AffectorRoad>(record));
		ASSERT_EQ(22u, roads.size()) << files[frame];

		int counted[3] = {0, 0, 0}, failed = 0;
		for (const RoadRow& row : rows) {
			char kind = rowKind(row);
			ASSERT_TRUE(kind == 'A' || kind == 'B' || kind == 'C') << row.status;
			ASSERT_TRUE(row.road >= 1 && row.road <= 22) << row.road;
			float height = row.base;
			roads[row.road - 1]->process(row.x[frame], row.z[frame], 1, height, nullptr);
			bool ok = kind == 'C' ? height == row.base : std::fabs(height - row.expected) <= (kind == 'A' ? 0.01f : 0.02f);
			counted[kind - 'A']++;
			if (!ok && failed++ < 5)
				ADD_FAILURE() << files[frame] << ": road " << row.road << " " << row.kind << " gave " << height << ", expected " << row.expected;
		}
		EXPECT_EQ(1344, counted[0]);
		EXPECT_EQ(442, counted[1]);
		EXPECT_EQ(136, counted[2]);
		EXPECT_EQ(0, failed) << files[frame];
	}
}

// BPOL 0007 and BREC 0004 keep NGE's water type: 88 lava polygons and 12 lava rectangles in the candidate. At a
// point inside each lava polygon the lava lake surface is the same on the candidate as on the installed terrain.
TEST_F(BasicTerrainTest, MustafarLavaBoundariesKeepTheWaterType) {
	const std::string candidatePath = envPath(kCandidateTerrain);

	if (candidatePath.empty())
		GTEST_SKIP() << "set " << kCandidateTerrain;

	std::string bytes = readFile(candidatePath);
	ASSERT_TRUE(isNgeTerrain(bytes)) << candidatePath;

	std::vector<std::unique_ptr<BoundaryPolygon>> lavaPolygons;
	int polygons = 0, rectangles = 0, lavaRectangles = 0;
	for (const std::string& record : formsOfType(bytes, "BPOL")) {
		polygons++;
		std::unique_ptr<BoundaryPolygon> polygon = readRecord<BoundaryPolygon>(record);
		if (polygon->getWaterType() == 1)
			lavaPolygons.push_back(std::move(polygon));
	}
	for (const std::string& record : formsOfType(bytes, "BREC")) {
		rectangles++;
		lavaRectangles += readRecord<BoundaryRectangle>(record)->getWaterType() == 1;
	}
	EXPECT_EQ(172, polygons);
	EXPECT_EQ(88u, lavaPolygons.size());
	EXPECT_EQ(103, rectangles);
	EXPECT_EQ(12, lavaRectangles);

	ProceduralTerrainAppearance candidate, live;
	ASSERT_TRUE(loadTerrain(bytes, "terrain/mustafar.trn", candidate));
	ASSERT_TRUE(loadTerrain(archiveFile("terrain/mustafar.trn"), "terrain/mustafar.trn", live));

	for (const auto& polygon : lavaPolygons) {
		float x = 0, y = 0, onCandidate = NAN, onLive = NAN;
		int candidateType = -1, liveType = -1;
		ASSERT_TRUE(pointInside(*polygon, x, y));
		bool foundCandidate = candidate.getWater(x, y, onCandidate, candidateType) && candidateType == 1;
		bool foundLive = live.getWater(x, y, onLive, liveType) && liveType == 1;
		EXPECT_EQ(foundLive, foundCandidate) << x << ", " << y;
		if (foundLive && foundCandidate) {
			EXPECT_EQ(onLive, onCandidate) << x << ", " << y;
		}
	}
}
