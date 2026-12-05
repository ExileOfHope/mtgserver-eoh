#ifndef EQUIPHAMBONUS_H_
#define EQUIPHAMBONUS_H_

#include "server/zone/objects/creature/CreatureObject.h"
#include "templates/SharedTangibleObjectTemplate.h"
#include "templates/params/creature/CreatureAttribute.h"

/**
 * Maximum Health and Action granted while an item is worn (template fields equipHealthBonus and equipActionBonus).
 * The creature's maximums persist, so the bonus is applied on equip and removal only; PlayerManager::fixHAM
 * must count it through getEquipped.
 */
class EquipHamBonus {
public:
	static int get(SceneObject* item, int attribute) {
		if (item == nullptr)
			return 0;

		auto tano = dynamic_cast<const SharedTangibleObjectTemplate*>(item->getObjectTemplate());

		if (tano == nullptr)
			return 0;

		if (attribute == CreatureAttribute::HEALTH)
			return tano->getEquipHealthBonus();

		if (attribute == CreatureAttribute::ACTION)
			return tano->getEquipActionBonus();

		return 0;
	}

	/** Raises maximums only; current values are not filled, so swapping items never heals. */
	static void apply(CreatureObject* creature, SceneObject* item) {
		change(creature, item, 1);
	}

	static void remove(CreatureObject* creature, SceneObject* item) {
		change(creature, item, -1);
	}

	static int getEquipped(CreatureObject* creature, int attribute) {
		SortedVector<uint64> counted;
		counted.setNoDuplicateInsertPlan();
		int total = 0;

		for (int i = 0; i < creature->getSlottedObjectsSize(); ++i) {
			SceneObject* item = creature->getSlottedObject(i);

			// An item fills one entry per slot it occupies
			if (item == nullptr || counted.contains(item->getObjectID()))
				continue;

			counted.put(item->getObjectID());
			total += get(item, attribute);
		}

		return total;
	}

private:
	static void change(CreatureObject* creature, SceneObject* item, int sign) {
		const uint8 attributes[] = {CreatureAttribute::HEALTH, CreatureAttribute::ACTION};

		for (uint8 attribute : attributes) {
			int bonus = get(item, attribute);

			if (bonus == 0)
				continue;

			int before = creature->getHAM(attribute);

			creature->addMaxHAM(attribute, sign * bonus, true);

			if (sign > 0)
				continue;

			// Removal only lowers current: to the wound cap, but never taking a conscious wearer below 1
			int cap = Math::max(1, creature->getMaxHAM(attribute) - creature->getWounds(attribute));
			int current = before > cap ? cap : before;

			if (creature->getHAM(attribute) != current)
				creature->setHAM(attribute, current, true);
		}
	}
};

#endif /* EQUIPHAMBONUS_H_ */
