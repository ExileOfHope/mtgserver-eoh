// Meditative Discipline (Jedi Trials plan, Task 10): NGE's meditation buffs, the Visions of the Past, Present and
// Future, while Force Meditating. JediMeditationTest (Force Meditate split plan, Task 1): the rules that separate
// Force Meditate (the visions) from Force Recovery (Force Synergy IV's regen meditation).
#include "gtest/gtest.h"
#include "server/zone/objects/player/events/JediMeditation.h"
#include "server/zone/objects/player/events/MeditativeDiscipline.h"

#include <set>
#include <string>

namespace {

int skillMod(const MeditativeBuffDef& def, const char* name) {
	for (const auto& mod : def.skillMods) {
		if (mod.first == name)
			return mod.second;
	}

	return 0;
}

// Stands in for CreatureObject's hasBuff / removeBuff.
struct FakeBuffHolder {
	std::set<uint32> active;
	std::vector<uint32> removed;

	bool hasBuff(uint32 crc) {
		return active.count(crc) > 0;
	}

	bool removeBuff(uint32 crc) {
		removed.push_back(crc);
		return active.erase(crc) > 0;
	}
};

// Stands in for CreatureObject's containsPendingTask.
struct FakeTaskHolder {
	std::set<std::string> pending;

	bool containsPendingTask(const char* name) {
		return pending.count(name) > 0;
	}
};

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

	const MeditativeBuffDef& past = meditativeBuffDef(0);
	const MeditativeBuffDef& present = meditativeBuffDef(1);
	const MeditativeBuffDef& future = meditativeBuffDef(2);

	EXPECT_EQ(skillMod(past, "saber_block"), 2);
	EXPECT_EQ(skillMod(past, "melee_defense"), 10);
	EXPECT_EQ(past.strength, 0);

	for (const char* saber : { "onehandlightsaber", "twohandlightsaber", "polearmlightsaber" }) {
		EXPECT_EQ(skillMod(present, (String(saber) + "_accuracy").toCharArray()), 6) << saber;
		// Saber speed mods are already 100 at master (interval at the 1.0 s floor), so the Future adds damage instead.
		EXPECT_EQ(skillMod(future, (String(saber) + "_speed").toCharArray()), 0) << saber;
	}

	EXPECT_EQ(skillMod(future, "private_melee_damage_bonus"), 15);
	EXPECT_EQ(future.strength, 85);
	EXPECT_EQ(present.strength, 0);

	EXPECT_EQ(&meditativeBuffDef(7), &meditativeBuffDef(1));
}

TEST(MeditativeDisciplineTest, VisionsKeepNgeNamesAndParticles) {
	// NGE string/en/ui_buff.stf fs_meditate_1..3 and buff.tab PARTICLE; the client's .cef files play those particles.
	const MeditativeBuffDef& past = meditativeBuffDef(0);
	const MeditativeBuffDef& present = meditativeBuffDef(1);
	const MeditativeBuffDef& future = meditativeBuffDef(2);

	EXPECT_EQ(past.name, String("Vision of the Past"));
	EXPECT_EQ(present.name, String("Vision of the Present"));
	EXPECT_EQ(future.name, String("Vision of the Future"));

	EXPECT_EQ(past.clientEffect, String("clienteffect/pl_force_channel_self.cef"));
	EXPECT_EQ(present.clientEffect, String("clienteffect/pl_force_meditate_self.cef"));
	EXPECT_EQ(future.clientEffect, String("clienteffect/pl_force_channel_self.cef"));
}

TEST(MeditativeDisciplineTest, EachVisionHasItsClientModifierCrc) {
	// The client shows a buff's name and icon from the datatables/modifiers/modifiers.iff row whose ModifierName has
	// the buff's CRC; the balance TRE adds fs_meditate_1..3. Values are the client's CRC of those names.
	EXPECT_EQ(meditativeBuffDef(0).crc, 0xFD829102u);
	EXPECT_EQ(meditativeBuffDef(1).crc, 0xF0C1B7DBu);
	EXPECT_EQ(meditativeBuffDef(2).crc, 0xF400AA6Cu);

	for (int i = 0; i < 3; ++i)
		EXPECT_EQ(meditativeBuffDef(i).durationSeconds, 1800) << i;
}

TEST(MeditativeDisciplineTest, ANewVisionClearsTheOthers) {
	const uint32 past = meditativeBuffDef(0).crc;
	const uint32 present = meditativeBuffDef(1).crc;
	const uint32 unrelated = STRING_HASHCODE("food.incap_recovery");

	FakeBuffHolder holder;
	holder.active = { past, present, unrelated };

	// The new vision's own CRC is left to Buff replacement; unrelated buffs and absent visions are not touched.
	clearOtherMeditativeBuffs(holder, present);

	EXPECT_EQ(holder.active, (std::set<uint32>{ present, unrelated }));
	EXPECT_EQ(holder.removed, std::vector<uint32>{ past });
}

TEST(JediMeditationTest, TaskNamesCoverBothMeditations) {
	ASSERT_EQ(JediMeditation::TASK_COUNT, 2);
	EXPECT_STREQ(JediMeditation::TASKS[0], "forcerecovery");
	EXPECT_STREQ(JediMeditation::TASKS[1], "forcemeditate");
	EXPECT_STREQ(JediMeditation::NOT_SITTING_MESSAGE, "@jedi_rank_trials:meditate_not_sitting");
}

TEST(JediMeditationTest, OnlyForceRecoveryTriplesRegen) {
	EXPECT_EQ(JediMeditation::forceRegenMultiplier(true, true), 3);
	EXPECT_EQ(JediMeditation::forceRegenMultiplier(true, false), 1);  // Force Meditate or Teras Kasi
	EXPECT_EQ(JediMeditation::forceRegenMultiplier(false, true), 1);  // task left after the state ended
	EXPECT_EQ(JediMeditation::forceRegenMultiplier(false, false), 1);
}

TEST(JediMeditationTest, ForceMeditateNeedsToSitOnTheGround) {
	EXPECT_TRUE(JediMeditation::canStartForceMeditate(true, false));
	EXPECT_FALSE(JediMeditation::canStartForceMeditate(true, true));   // on a chair
	EXPECT_FALSE(JediMeditation::canStartForceMeditate(false, false)); // standing
}

TEST(JediMeditationTest, EitherTaskCountsAsJediMeditation) {
	FakeTaskHolder holder;
	EXPECT_FALSE(JediMeditation::isInJediMeditation(holder));
	holder.pending = {"meditate"};  // Teras Kasi
	EXPECT_FALSE(JediMeditation::isInJediMeditation(holder));
	holder.pending = {"forcerecovery"};
	EXPECT_TRUE(JediMeditation::isInJediMeditation(holder));
	holder.pending = {"forcemeditate"};
	EXPECT_TRUE(JediMeditation::isInJediMeditation(holder));
}
