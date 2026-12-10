// Wearable certification rules (Jedi Trials plan, Task 5): Jedi robes need every listed skill
// (rank title and council), other wearables need any one of them.
#include "gtest/gtest.h"
#include "server/zone/objects/tangible/wearables/WearableCertification.h"

namespace {

Vector<String> certs(std::initializer_list<const char*> names) {
	Vector<String> list;

	for (const char* name : names)
		list.add(name);

	return list;
}

auto holds(std::initializer_list<const char*> names) {
	Vector<String> held = certs(names);

	return [held](const String& skill) {
		for (int i = 0; i < held.size(); ++i) {
			if (held.get(i) == skill)
				return true;
		}

		return false;
	};
}

} // namespace

TEST(WearableCertificationTest, OrdinaryWearablesNeedAnyListedSkill) {
	Vector<String> required = certs({"combat_brawler_novice", "combat_marksman_novice"});

	EXPECT_TRUE(meetsWearableCertifications(required, false, holds({"combat_marksman_novice"})));
	EXPECT_FALSE(meetsWearableCertifications(required, false, holds({"crafting_artisan_novice"})));
}

TEST(WearableCertificationTest, RobesNeedEveryListedSkill) {
	Vector<String> lightKnightRobe = certs({"force_title_jedi_rank_03", "force_rank_light_novice"});

	EXPECT_TRUE(meetsWearableCertifications(lightKnightRobe, true, holds({"force_title_jedi_rank_03", "force_rank_light_novice"})));
	EXPECT_FALSE(meetsWearableCertifications(lightKnightRobe, true, holds({"force_title_jedi_rank_03", "force_rank_dark_novice"})));
	EXPECT_FALSE(meetsWearableCertifications(lightKnightRobe, true, holds({"force_rank_light_novice"})));
}

TEST(WearableCertificationTest, EmptyListNeedsNothing) {
	EXPECT_TRUE(meetsWearableCertifications(Vector<String>(), false, holds({})));
	EXPECT_TRUE(meetsWearableCertifications(Vector<String>(), true, holds({})));
}

TEST(WearableCertificationTest, BlankEntriesAreIgnored) {
	EXPECT_TRUE(meetsWearableCertifications(certs({"", "force_title_jedi_master"}), true, holds({"force_title_jedi_master"})));
	EXPECT_FALSE(meetsWearableCertifications(certs({""}), false, holds({})));
}
