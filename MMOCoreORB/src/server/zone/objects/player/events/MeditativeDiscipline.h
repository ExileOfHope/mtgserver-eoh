#ifndef MEDITATIVEDISCIPLINE_H_
#define MEDITATIVEDISCIPLINE_H_

#include "system/lang.h"

#include <utility>
#include <vector>

// Meditative Discipline, the reward for the second set of Jedi trial holocrons: NGE's meditation buffs
// (base_player.java, library/meditation.java MEDITATE_BUFFS). While a player with force_trial_meditative_discipline
// Force Meditates, every sixth ForceMeditateTask tick (the task runs every 5 s, so every 30 s, as NGE's every third
// 10 s tick) applies one of three buffs at random: NGE's fs_meditate_1..3, the Visions of the Past, Present and Future
// (string/en/ui_buff.stf). Each keeps its NGE particle (buff.tab PARTICLE, played through the client's .cef that holds
// it) and has its own CRC, the CRC of its NGE name, so the client shows its name and icon from the fs_meditate rows the
// balance TRE adds to datatables/modifiers/modifiers.iff. NGE's visions shared one buff group; here a new vision clears
// the others. They last 1,800 s. Pre-CU has no block, strikethrough or critical expertise, so each maps to the nearest
// Pre-CU stats (values checked in the balance sim: Jedi Trials/MEDITATIVE_BUFFS.md).

constexpr int MEDITATIVE_TICKS_PER_BUFF = 6;
constexpr int MEDITATIVE_BUFF_SECONDS = 1800;
constexpr int MEDITATIVE_BUFF_COUNT = 3;

struct MeditativeBuffDef {
	uint32 crc;
	String name;
	int durationSeconds;
	std::vector<std::pair<String, int>> skillMods;
	int strength;
	String clientEffect;
};

// Counts a meditation tick; true (and the count restarts) on every sixth.
inline bool meditativeDisciplineShouldApply(int& tickCounter) {
	if (++tickCounter < MEDITATIVE_TICKS_PER_BUFF)
		return false;

	tickCounter = 0;
	return true;
}

inline int pickMeditativeBuff(int roll) {
	return ((roll % MEDITATIVE_BUFF_COUNT) + MEDITATIVE_BUFF_COUNT) % MEDITATIVE_BUFF_COUNT;
}

inline const MeditativeBuffDef& meditativeBuffDef(int index) {
	static const MeditativeBuffDef defs[MEDITATIVE_BUFF_COUNT] = {
		// NGE fs_meditate_1: +2 block chance, +450 block value; particle pt_force_channel_force.
		{ STRING_HASHCODE("fs_meditate_1"), "Vision of the Past", MEDITATIVE_BUFF_SECONDS,
			{ { "saber_block", 2 }, { "melee_defense", 10 } }, 0, "clienteffect/pl_force_channel_self.cef" },
		// NGE fs_meditate_2: +3 strikethrough chance, +50 strikethrough value; particle pt_force_meditate.
		{ STRING_HASHCODE("fs_meditate_2"), "Vision of the Present", MEDITATIVE_BUFF_SECONDS,
			{ { "onehandlightsaber_accuracy", 6 }, { "twohandlightsaber_accuracy", 6 }, { "polearmlightsaber_accuracy", 6 } },
			0, "clienteffect/pl_force_meditate_self.cef" },
		// NGE fs_meditate_3: +3 critical chance (all), +85 strength; particle pt_force_channel_force. Critical hits become
		// a flat bonus on every melee hit (about 3% of a gen-4 saber's average roll); saber speed would do nothing, as
		// master saber speed mods already put the interval at the 1.0 s floor.
		{ STRING_HASHCODE("fs_meditate_3"), "Vision of the Future", MEDITATIVE_BUFF_SECONDS,
			{ { "private_melee_damage_bonus", 15 } }, 85, "clienteffect/pl_force_channel_self.cef" },
	};

	return defs[pickMeditativeBuff(index)];
}

// Removes whichever other vision the holder (a CreatureObject) has; a vision with keepCrc is left to Buff replacement.
template <class BuffHolder>
void clearOtherMeditativeBuffs(BuffHolder& holder, uint32 keepCrc) {
	for (int i = 0; i < MEDITATIVE_BUFF_COUNT; ++i) {
		const uint32 crc = meditativeBuffDef(i).crc;

		if (crc != keepCrc && holder.hasBuff(crc))
			holder.removeBuff(crc);
	}
}

#endif /* MEDITATIVEDISCIPLINE_H_ */
