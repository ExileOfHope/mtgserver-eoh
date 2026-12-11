// Outdoor AI floats on Mustafar's raised lava lakes instead of walking the lake bed.
#include "gtest/gtest.h"
#include "server/zone/objects/creature/ai/LavaLakeFloat.h"

TEST(LavaLakeFloatTest, FloatsOnALakeAboveTheFloor) {
	// The SE mining droids: lake 4 at 100 m over a lake bed at about 96 m, base creature swimHeight 1 m
	EXPECT_FLOAT_EQ(lavaLakeFloatHeight(true, 100.f, 96.f, 1.f), 99.f);
}

TEST(LavaLakeFloatTest, KeepsTheFloorWithoutALake) {
	EXPECT_FLOAT_EQ(lavaLakeFloatHeight(false, 100.f, 96.f, 1.f), 96.f);
}

TEST(LavaLakeFloatTest, KeepsAFloorAboveTheLava) {
	// Mustafar's 0 m lava sea lies under all dry ground; shallower lava than swimHeight is waded through
	EXPECT_FLOAT_EQ(lavaLakeFloatHeight(true, 0.f, 96.f, 1.f), 96.f);
	EXPECT_FLOAT_EQ(lavaLakeFloatHeight(true, 100.f, 99.5f, 1.f), 99.5f);
	EXPECT_FLOAT_EQ(lavaLakeFloatHeight(true, 100.f, 101.f, 1.f), 101.f);
}
