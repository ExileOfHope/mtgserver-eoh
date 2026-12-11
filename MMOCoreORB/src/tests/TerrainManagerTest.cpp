/*
 * TerrainManagerTest.cpp
 *
 *  Created on: Feb 22, 2014
 *      Author: swgemu
 */

#include <cstring>
#include <string>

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
