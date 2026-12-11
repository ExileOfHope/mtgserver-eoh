/*
 * LavaRules.cpp
 */

#include "LavaRules.h"
#include "templates/manager/TemplateManager.h"

namespace {
int columnIndex(DataTableIff& table, const String& name) {
	for (int i = 0; i < table.getTotalColumns(); ++i) {
		if (table.getColumnNameByIndex(i) == name)
			return i;
	}

	return -1;
}
}  // namespace

LavaRules::LavaRules() : Logger("LavaRules") {
	resistances.setNoDuplicateInsertPlan();
	resistances.setNullValue(0.f);
}

bool LavaRules::loadFromArchive() {
	IffStream* waterStream = TemplateManager::instance()->openIffFile("datatables/terrain/water_values.iff");
	IffStream* creatureStream = TemplateManager::instance()->openIffFile("datatables/terrain/creature_water_values.iff");

	bool loaded = false;

	if (waterStream != nullptr && creatureStream != nullptr) {
		DataTableIff water, creature;
		water.readObject(waterStream);
		creature.readObject(creatureStream);

		loaded = loadTables(water, creature);
	}

	delete waterStream;
	delete creatureStream;

	if (loaded)
		info(true) << "Lava: " << lava.percent << "% every " << lava.intervalSecs << " s, " << resistances.size() << " resistant templates";
	else
		info(true) << "Lava tables not loaded: lava does no damage";

	return loaded;
}

bool LavaRules::loadTables(DataTableIff& waterValues, DataTableIff& creatureWaterValues) {
	lava = LavaWaterValues();
	resistances.removeAll();

	int type = columnIndex(waterValues, "water_type");
	int causes = columnIndex(waterValues, "causes_damage");
	int kills = columnIndex(waterValues, "damage_kills");
	int interval = columnIndex(waterValues, "damage_interval_secs");
	int percent = columnIndex(waterValues, "damage_per_interval_percentage");

	if (type < 0 || causes < 0 || kills < 0 || interval < 0 || percent < 0) {
		error() << "water_values is missing a column";
		return false;
	}

	bool found = false;

	for (int i = 0; i < waterValues.getTotalRows(); ++i) {
		DataTableRow* row = waterValues.getRow(i);
		String name;
		row->getValue(type, name);

		if (name != "lava")
			continue;

		row->getValue(causes, lava.causesDamage);
		row->getValue(kills, lava.damageKills);
		row->getValue(interval, lava.intervalSecs);
		row->getValue(percent, lava.percent);
		found = true;
	}

	if (!found || lava.intervalSecs <= 0) {
		error() << "water_values has no usable lava row";
		lava = LavaWaterValues();
		return false;
	}

	int templateColumn = columnIndex(creatureWaterValues, "object_template_name");
	int resistanceColumn = columnIndex(creatureWaterValues, "lava_resistance");

	if (templateColumn < 0 || resistanceColumn < 0) {
		error() << "creature_water_values is missing a column";
		lava = LavaWaterValues();
		return false;
	}

	for (int i = 0; i < creatureWaterValues.getTotalRows(); ++i) {
		DataTableRow* row = creatureWaterValues.getRow(i);
		String path;
		float resistance = 0;
		row->getValue(templateColumn, path);
		row->getValue(resistanceColumn, resistance);
		resistances.put(path, resistance);
	}

	return true;
}

float LavaRules::getResistance(const String& objectTemplatePath) const {
	return resistances.get(objectTemplatePath);
}
