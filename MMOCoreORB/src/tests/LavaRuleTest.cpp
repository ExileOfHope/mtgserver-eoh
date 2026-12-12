// Where a creature stands in lava (terrain/ribbon/lava_rule.h), the rule the client shares, and the surface it uses.
#include "gtest/gtest.h"
#include "terrain/ribbon/lava_rule.h"
#include "terrain/ribbon/ribbon_surface.h"

namespace {
// A 10 m square at one height, from (x, z).
RibbonStrip square(float x, float z, float height) {
	RibbonStrip strip;
	for (const auto& corner : {std::pair<float, float>{x, z}, {x + 10, z}, {x + 10, z + 10}, {x, z + 10}})
		for (float value : {corner.first, height, corner.second, 0.f, 0.f, 0.f})
			strip.vertices.push_back(value);
	strip.indices = {0, 1, 2, 0, 2, 3};
	return strip;
}
}  // namespace

TEST(LavaRuleTest, HoldsACreatureAFifthOfItsSwimHeightUnderTheSurface) {
	EXPECT_FLOAT_EQ(99.8f, lavaHeldHeight(96.f, 100.f, 1.f));
	EXPECT_FLOAT_EQ(100.f, lavaHeldHeight(96.f, 100.f, 0.f));
	EXPECT_FLOAT_EQ(99.9f, lavaHeldHeight(96.f, 100.f, 0.5f));
	EXPECT_FLOAT_EQ(99.6f, lavaHeldHeight(96.f, 100.f, 2.f));
}

// Lava between a fifth of the swim height and the whole of it deep: water would be waded, lava lifts.
TEST(LavaRuleTest, ShallowLavaAlsoLifts) {
	EXPECT_FLOAT_EQ(99.8f, lavaHeldHeight(99.5f, 100.f, 1.f));
}

TEST(LavaRuleTest, KeepsAFloorAboveTheHeldHeight) {
	EXPECT_FLOAT_EQ(99.9f, lavaHeldHeight(99.9f, 100.f, 1.f));
	EXPECT_FLOAT_EQ(101.f, lavaHeldHeight(101.f, 100.f, 1.f));
	// Mustafar's 0 m lava sea lies under all dry ground.
	EXPECT_FLOAT_EQ(96.f, lavaHeldHeight(96.f, 0.f, 1.f));
}

// NGE's five mining droid spawners in its 100 m lava lake stand at the heights the rule gives.
TEST(LavaRuleTest, GivesNgesSpawnerHeights) {
	EXPECT_NEAR(99.7973f, lavaHeldHeight(96.f, 100.f, 1.0135f), 1e-4);
	EXPECT_NEAR(99.8088f, lavaHeldHeight(96.f, 100.f, 0.956f), 1e-4);
}

TEST(LavaRuleTest, LavaIsWaterTypeOne) {
	EXPECT_EQ(1, kLavaWaterType);
}

TEST(RibbonSurfaceTest, HighestOfOverlappingStripsAndNothingOutside) {
	RibbonSurface surface;
	surface.build({square(0, 0, 7), square(5, 0, 9)});

	float height = -1;
	ASSERT_TRUE(surface.surfaceAt(2, 5, height));
	EXPECT_FLOAT_EQ(7, height);
	ASSERT_TRUE(surface.surfaceAt(7, 5, height));
	EXPECT_FLOAT_EQ(9, height);
	ASSERT_TRUE(surface.surfaceAt(15, 10, height));
	EXPECT_FLOAT_EQ(9, height);
	EXPECT_FALSE(surface.surfaceAt(15.1f, 5, height));
	EXPECT_FALSE(surface.surfaceAt(-0.1f, 5, height));
}

TEST(RibbonSurfaceTest, VerticalFacesAreLeftOut) {
	RibbonStrip face;
	for (const auto& v : {std::pair<float, float>{0, 5}, {10, 5}, {10, 9}})
		for (float value : {v.first, v.second, 3.f, 0.f, 0.f, 0.f})
			face.vertices.push_back(value);
	face.indices = {0, 1, 2};

	RibbonSurface surface;
	surface.build({face});

	float height = -1;
	EXPECT_TRUE(surface.empty());
	EXPECT_FALSE(surface.surfaceAt(5, 3, height));
}
