// Meditative Discipline (Jedi Trials plan, Task 10): NGE's meditation buffs while Force Meditating.
#include "gtest/gtest.h"
#include "server/zone/objects/player/events/MeditativeDiscipline.h"

namespace {

int skillMod(const MeditativeBuffDef& def, const char* name) {
	for (const auto& mod : def.skillMods) {
		if (mod.first == name)
			return mod.second;
	}

	return 0;
}

}

TEST(MeditativeDisciplineTest, AppliesEverySixthTick) {
	ASSERT_EQ(MEDITATIVE_TICKS_PER_BUFF, 6);

	int counter = 0;

	for (int cycle = 0; cycle < 3; ++cycle) {
		for (int tick = 1; tick < MEDITATIVE_TICKS_PER_BUFF; ++tick)
			EXPECT_FALSE(meditativeDisciplineShouldApply(counter)) << "cycle " << cycle << " tick " << tick;

		EXPECT_TRUE(meditativeDisciplineShouldApply(counter)) << "cycle " << cycle;
		EXPECT_EQ(counter, 0);
	}
}

TEST(MeditativeDisciplineTest, PicksEachBuffByRoll) {
	EXPECT_EQ(pickMeditativeBuff(0), 0);
	EXPECT_EQ(pickMeditativeBuff(1), 1);
	EXPECT_EQ(pickMeditativeBuff(2), 2);
	EXPECT_EQ(pickMeditativeBuff(5), 2);
	EXPECT_EQ(pickMeditativeBuff(-1), 2);

	const MeditativeBuffDef& guard = meditativeBuffDef(0);
	const MeditativeBuffDef& strike = meditativeBuffDef(1);
	const MeditativeBuffDef& fury = meditativeBuffDef(2);

	EXPECT_EQ(skillMod(guard, "saber_block"), 2);
	EXPECT_EQ(skillMod(guard, "melee_defense"), 10);
	EXPECT_EQ(guard.strength, 0);

	for (const char* saber : { "onehandlightsaber", "twohandlightsaber", "polearmlightsaber" }) {
		EXPECT_EQ(skillMod(strike, (String(saber) + "_accuracy").toCharArray()), 6) << saber;
		// Saber speed mods are already 100 at master (interval at the 1.0 s floor), so Fury adds damage instead.
		EXPECT_EQ(skillMod(fury, (String(saber) + "_speed").toCharArray()), 0) << saber;
	}

	EXPECT_EQ(skillMod(fury, "private_melee_damage_bonus"), 15);
	EXPECT_EQ(fury.strength, 85);
	EXPECT_EQ(strike.strength, 0);

	EXPECT_NE(guard.name, strike.name);
	EXPECT_NE(strike.name, fury.name);
	EXPECT_EQ(&meditativeBuffDef(7), &meditativeBuffDef(1));
}

TEST(MeditativeDisciplineTest, BuffsShareOneGroupAnd1800Seconds) {
	const uint32 crc = meditativeBuffDef(0).crc;

	EXPECT_NE(crc, 0u);

	for (int i = 0; i < 3; ++i) {
		EXPECT_EQ(meditativeBuffDef(i).crc, crc) << i;
		EXPECT_EQ(meditativeBuffDef(i).durationSeconds, 1800) << i;
	}
}
