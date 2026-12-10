// Jedi rank skill-point gates (Jedi Trials plan, Task 1).
#include "gtest/gtest.h"
#include "server/zone/managers/skill/JediRankRequirements.h"

namespace {

// Discipline boxes worth `total` Jedi points, built only from tier-1 style
// boxes (no tier-4 and no master box), so a pass can't come from the old
// "two tier-4 boxes" rule or the master-box rule.
Vector<JediSkillEntry> pointsSet(int total) {
	Vector<JediSkillEntry> skills;
	int i = 0;

	while (total > 0) {
		int points = total >= 8 ? 8 : total;
		skills.add(JediSkillEntry{"force_discipline_test_branch" + String::valueOf(i++) + "_01", points});
		total -= points;
	}

	skills.add(JediSkillEntry{"force_title_jedi_rank_02", 0});

	return skills;
}

Vector<JediSkillEntry> pointsSetWithMaster(int total) {
	Vector<JediSkillEntry> skills = pointsSet(total - 1);
	skills.add(JediSkillEntry{"force_discipline_light_saber_master", 1});
	return skills;
}

} // namespace

TEST(JediRankRequirementsTest, CountsOnlyDisciplineBoxes) {
	Vector<JediSkillEntry> skills;
	skills.add(JediSkillEntry{"force_discipline_light_saber_novice", 8});
	skills.add(JediSkillEntry{"force_discipline_light_saber_onehanded_01", 8});
	skills.add(JediSkillEntry{"force_discipline_light_saber_onehanded_02", 6});
	skills.add(JediSkillEntry{"force_discipline_light_saber_onehanded_03", 4});
	skills.add(JediSkillEntry{"force_discipline_light_saber_onehanded_04", 2});
	// Not counted: titles, Force-sensitive boxes, and a discipline box that is
	// neither a tier (no "0"), a novice nor a master box.
	skills.add(JediSkillEntry{"force_title_jedi_rank_03", 3});
	skills.add(JediSkillEntry{"force_sensitive_combat_prowess_ranged_accuracy_01", 4});
	skills.add(JediSkillEntry{"force_discipline_light_saber", 5});

	EXPECT_EQ(countJediPoints(skills, ""), 28);
}

TEST(JediRankRequirementsTest, KnightNeeds125NoTier4Rule) {
	EXPECT_FALSE(meetsJediRankRequirement(JediRank::KNIGHT, pointsSet(124), ""));
	EXPECT_TRUE(meetsJediRankRequirement(JediRank::KNIGHT, pointsSet(125), ""));
}

TEST(JediRankRequirementsTest, GuardianNeeds175) {
	EXPECT_FALSE(meetsJediRankRequirement(JediRank::GUARDIAN, pointsSet(174), ""));
	EXPECT_TRUE(meetsJediRankRequirement(JediRank::GUARDIAN, pointsSet(175), ""));
}

TEST(JediRankRequirementsTest, MasterNeeds225AndAMasterBox) {
	EXPECT_FALSE(meetsJediRankRequirement(JediRank::MASTER, pointsSet(230), ""));
	EXPECT_FALSE(meetsJediRankRequirement(JediRank::MASTER, pointsSetWithMaster(224), ""));
	EXPECT_TRUE(meetsJediRankRequirement(JediRank::MASTER, pointsSetWithMaster(225), ""));

	// The Jedi Master title is not a discipline master box.
	Vector<JediSkillEntry> titleOnly = pointsSet(300);
	titleOnly.add(JediSkillEntry{"force_title_jedi_master", 0});
	EXPECT_FALSE(hasJediMasterBox(titleOnly, ""));
	EXPECT_FALSE(meetsJediRankRequirement(JediRank::MASTER, titleOnly, ""));
}

TEST(JediRankRequirementsTest, SkillToDropIsExcluded) {
	Vector<JediSkillEntry> knight = pointsSet(123);
	knight.add(JediSkillEntry{"force_discipline_light_saber_onehanded_04", 2});
	EXPECT_TRUE(meetsJediRankRequirement(JediRank::KNIGHT, knight, ""));
	EXPECT_FALSE(meetsJediRankRequirement(JediRank::KNIGHT, knight, "force_discipline_light_saber_onehanded_04"));

	// Dropping a box the player doesn't hold changes nothing.
	EXPECT_TRUE(meetsJediRankRequirement(JediRank::KNIGHT, knight, "force_discipline_powers_lightning_04"));

	// Dropping the only master box fails Master even with points to spare.
	Vector<JediSkillEntry> master = pointsSetWithMaster(300);
	EXPECT_TRUE(meetsJediRankRequirement(JediRank::MASTER, master, ""));
	EXPECT_FALSE(meetsJediRankRequirement(JediRank::MASTER, master, "force_discipline_light_saber_master"));

	// With a second master box, dropping one is allowed.
	master.add(JediSkillEntry{"force_discipline_healing_master", 1});
	EXPECT_TRUE(meetsJediRankRequirement(JediRank::MASTER, master, "force_discipline_light_saber_master"));
}
