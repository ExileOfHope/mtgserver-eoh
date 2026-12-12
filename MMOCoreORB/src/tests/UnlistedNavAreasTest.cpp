// Which stored nav areas are rebuilt besides those of the region list (managers/planet/UnlistedNavAreas.h).
#include "gtest/gtest.h"
#include "server/zone/managers/planet/UnlistedNavAreas.h"

namespace {
const String kZone = "tatooine";
const String kListed = "tatooine_region_fort_tusken";

VectorMap<String, Vector<float>> regionList() {
	Vector<float> location;
	location.add(-3900);
	location.add(6260);
	location.add(250);

	VectorMap<String, Vector<float>> list;
	list.put(kListed, location);
	return list;
}

void expectLocation(const VectorMap<String, Vector<float>>& list, const String& name, float x, float y, float radius) {
	ASSERT_TRUE(list.contains(name)) << name.toCharArray();
	const Vector<float>& location = list.get(name);
	ASSERT_EQ(3, location.size());
	EXPECT_EQ(x, location.get(0));
	EXPECT_EQ(y, location.get(1));
	EXPECT_EQ(radius, location.get(2));
}
}

TEST(UnlistedNavAreasTest, AddsOlderAreasWithTheirOwnPlaceAndSize) {
	auto list = regionList();

	// The second lies over a listed area, but it has a mesh that creatures use
	EXPECT_EQ(2, UnlistedNavAreas::addTo(list, {{"darklighter_estate", -687, -6750, 164, true},
			{"fort_tusken", -3981, 6261, 128, true}, {kListed, -3900, 6260, 250, true}}, kZone));

	EXPECT_EQ(3, list.size());
	expectLocation(list, "darklighter_estate", -687, -6750, 164);
	expectLocation(list, "fort_tusken", -3981, 6261, 128);
}

TEST(UnlistedNavAreasTest, KeepsTheListsPlaceForAListedArea) {
	auto list = regionList();

	EXPECT_EQ(0, UnlistedNavAreas::addTo(list, {{kListed, 10, 20, 30, true}}, kZone));

	EXPECT_EQ(1, list.size());
	expectLocation(list, kListed, -3900, 6260, 250);
}

TEST(UnlistedNavAreasTest, LeavesAreasToTheirOwners) {
	auto list = regionList();

	EXPECT_EQ(0, UnlistedNavAreas::addTo(list, {{"tatooine_city_bestine", -1218, -3688, 336, true},
			{"tatooine_city_Sandy Hollow_player", 100, 200, 480, false}, {"281474993877563", 500, 600, 40, true},
			{"screenplay_tatooine_camp", 700, 800, 64, false}}, kZone));

	EXPECT_EQ(1, list.size());
}

TEST(UnlistedNavAreasTest, SkipsAnAreaWithoutMeshOnlyWhereACurrentOneLies) {
	auto list = regionList();

	EXPECT_EQ(1, UnlistedNavAreas::addTo(list, {{"mos_eisley", 3562.5f, -4758, 556.5f, false},
			{"tatooine_city_mos_eisley", 3460, -4768, 456, true}, {"fort_tusken", -3981, 6261, 128, false},
			{kListed, -3900, 6260, 250, true}, {"tusken_bunker", -3981, -6261, 32, false}}, kZone));

	EXPECT_EQ(2, list.size());
	expectLocation(list, "tusken_bunker", -3981, -6261, 32);
}
