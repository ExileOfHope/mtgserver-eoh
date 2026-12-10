#ifndef WEARABLECERTIFICATION_H_
#define WEARABLECERTIFICATION_H_

#include "system/lang.h"

// Certification check for equipping a wearable. Ordinary wearables need any one of the listed skills. Jedi robes
// (requireAll) need every listed skill, so a robe can require both a rank title and a council's rank skill.
// Blank entries are ignored. An empty list needs nothing.
template <typename HasSkill>
inline bool meetsWearableCertifications(const Vector<String>& required, bool requireAll, HasSkill hasSkill) {
	if (required.size() == 0)
		return true;

	bool anyHeld = false;

	for (int i = 0; i < required.size(); ++i) {
		const String& skill = required.get(i);

		if (skill.isEmpty())
			continue;

		if (hasSkill(skill))
			anyHeld = true;
		else if (requireAll)
			return false;
	}

	return requireAll || anyHeld;
}

#endif /* WEARABLECERTIFICATION_H_ */
