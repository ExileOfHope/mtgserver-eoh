#ifndef MEDITATIVEDISCIPLINE_H_
#define MEDITATIVEDISCIPLINE_H_

#include "system/lang.h"

#include <utility>
#include <vector>

// Meditative Discipline, the reward for the second set of Jedi trial holocrons: NGE's meditation buffs
// (base_player.java, library/meditation.java MEDITATE_BUFFS). While a player with force_trial_meditative_discipline
// Force Meditates, every sixth ForceMeditateTask tick (the task runs every 5 s, so every 30 s, as NGE's every third
// 10 s tick) applies one of three buffs at random. They share one buff CRC, so a new one replaces the old, and last
// 1,800 s. Pre-CU has no block, strikethrough or critical expertise, so each maps to the nearest Pre-CU stats
// (values checked in the balance sim: Jedi Trials/MEDITATIVE_BUFFS.md).

constexpr int MEDITATIVE_TICKS_PER_BUFF = 6;
constexpr int MEDITATIVE_BUFF_SECONDS = 1800;

struct MeditativeBuffDef {
	uint32 crc;
	String name;
	int durationSeconds;
	std::vector<std::pair<String, int>> skillMods;
	int strength;
};

// Counts a meditation tick; true (and the count restarts) on every sixth.
inline bool meditativeDisciplineShouldApply(int& tickCounter) {
	if (++tickCounter < MEDITATIVE_TICKS_PER_BUFF)
		return false;

	tickCounter = 0;
	return true;
}

inline int pickMeditativeBuff(int roll) {
	return ((roll % 3) + 3) % 3;
}

inline const MeditativeBuffDef& meditativeBuffDef(int index) {
	static const uint32 crc = STRING_HASHCODE("meditative_discipline");

	static const MeditativeBuffDef defs[3] = {
		// NGE fs_meditate_1: +2 block chance, +450 block value.
		{ crc, "Meditative Guard", MEDITATIVE_BUFF_SECONDS, { { "saber_block", 2 }, { "melee_defense", 10 } }, 0 },
		// NGE fs_meditate_2: +3 strikethrough chance, +50 strikethrough value.
		{ crc, "Meditative Strike", MEDITATIVE_BUFF_SECONDS,
			{ { "onehandlightsaber_accuracy", 6 }, { "twohandlightsaber_accuracy", 6 }, { "polearmlightsaber_accuracy", 6 } }, 0 },
		// NGE fs_meditate_3: +3 critical chance (all), +85 strength. Critical hits become a flat bonus on every melee
		// hit (about 3% of a gen-4 saber's average roll); saber speed would do nothing, as master saber speed mods
		// already put the interval at the 1.0 s floor.
		{ crc, "Meditative Fury", MEDITATIVE_BUFF_SECONDS, { { "private_melee_damage_bonus", 15 } }, 85 },
	};

	return defs[pickMeditativeBuff(index)];
}

#endif /* MEDITATIVEDISCIPLINE_H_ */
