#ifndef JEDIRANKREQUIREMENTS_H_
#define JEDIRANKREQUIREMENTS_H_

#include "system/lang.h"

// Skill-point gates for the Jedi rank trials. The values match the rank
// numbers the screenplays pass in (force_title_jedi_rank_03 = Knight).
enum class JediRank { KNIGHT = 3, GUARDIAN = 4, MASTER = 5 };

struct JediSkillEntry {
	String name;
	int points;

	// Engine3 Vector requires these; entries are never persisted.
	bool toBinaryStream(ObjectOutputStream* stream) {
		return false;
	}

	bool parseFromBinaryStream(ObjectInputStream* stream) {
		return false;
	}
};

// A box counts toward Jedi points when it is a Force discipline tier, novice
// or master box (the count the Knight check has always used).
inline bool isJediPointSkill(const String& name) {
	return name.contains("force_discipline_") && (name.indexOf("0") != -1 || name.contains("novice") || name.contains("master"));
}

inline bool isJediMasterBox(const String& name) {
	return name.beginsWith("force_discipline_") && name.endsWith("_master");
}

inline int countJediPoints(const Vector<JediSkillEntry>& skills, const String& skillToDrop) {
	int total = 0;

	for (int i = 0; i < skills.size(); ++i) {
		const JediSkillEntry& skill = skills.get(i);

		if (skill.name == skillToDrop || !isJediPointSkill(skill.name))
			continue;

		total += skill.points;
	}

	return total;
}

inline bool hasJediMasterBox(const Vector<JediSkillEntry>& skills, const String& skillToDrop) {
	for (int i = 0; i < skills.size(); ++i) {
		const JediSkillEntry& skill = skills.get(i);

		if (skill.name != skillToDrop && isJediMasterBox(skill.name))
			return true;
	}

	return false;
}

inline int getJediRankPointThreshold(JediRank rank) {
	switch (rank) {
	case JediRank::KNIGHT:
		return 125;
	case JediRank::GUARDIAN:
		return 175;
	case JediRank::MASTER:
		return 225;
	}

	// Unknown rank: no point total is enough.
	return 0x7FFFFFFF;
}

inline bool meetsJediRankRequirement(JediRank rank, const Vector<JediSkillEntry>& skills, const String& skillToDrop) {
	if (countJediPoints(skills, skillToDrop) < getJediRankPointThreshold(rank))
		return false;

	if (rank == JediRank::MASTER && !hasJediMasterBox(skills, skillToDrop))
		return false;

	return true;
}

#endif /* JEDIRANKREQUIREMENTS_H_ */
