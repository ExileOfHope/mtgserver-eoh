/*
 * LavaRules.h
 *
 * NGE's lava rules, read from its water tables (NGE Visual Conversion/LAVA_DAMAGE_DESIGN.md 4 and 6.2):
 * datatables/terrain/water_values.iff (row "lava") and datatables/terrain/creature_water_values.iff
 * (lava_resistance by object template, 0-100).
 */

#ifndef LAVARULES_H_
#define LAVARULES_H_

#include "engine/engine.h"
#include "templates/datatables/DataTableIff.h"

struct LavaWaterValues {
	bool causesDamage = false;
	bool damageKills = false;
	int intervalSecs = 0;
	float percent = 0;
};

class LavaRules : public Singleton<LavaRules>, public Logger, public Object {
	LavaWaterValues lava;
	VectorMap<String, float> resistances;

public:
	LavaRules();

	// Reads both tables from the archives. Missing tables leave lava harmless (causesDamage false).
	bool loadFromArchive();

	bool loadTables(DataTableIff& waterValues, DataTableIff& creatureWaterValues);

	const LavaWaterValues& getLava() const {
		return lava;
	}

	// 0 for a template the table does not list.
	float getResistance(const String& objectTemplatePath) const;
};

#endif /* LAVARULES_H_ */
