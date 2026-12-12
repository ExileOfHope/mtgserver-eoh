// Nav areas kept in navareas.db that the planet's region list doesn't name, such as those of the older navAreas tables.
#ifndef UNLISTEDNAVAREAS_H_
#define UNLISTEDNAVAREAS_H_

#include <vector>

#include "engine/engine.h"

class UnlistedNavAreas {
public:
	struct StoredArea {
		String name;
		float x, y, radius;
		bool built;  // false if it has no mesh
	};

	/**
	 * Adds the stored areas that nothing else looks after to the list, with the place and size they already have.
	 * An area without a mesh is left out if a listed area or a city's area lies over it: it isn't needed.
	 * @param navAreas name to x, y and radius, filled from the region list
	 * @return how many were added
	 */
	static int addTo(VectorMap<String, Vector<float>>& navAreas, const std::vector<StoredArea>& stored, const String& zoneName) {
		std::vector<const StoredArea*> current, unlisted;

		for (const StoredArea& area : stored) {
			if (navAreas.contains(area.name) || area.name.beginsWith(zoneName + "_city_"))
				current.push_back(&area);
			else if (!isStructureName(area.name) && !area.name.beginsWith("screenplay_"))
				unlisted.push_back(&area);
		}

		int added = 0;

		for (const StoredArea* area : unlisted) {
			if (!area->built && isCovered(*area, current))
				continue;

			Vector<float> location;
			location.add(area->x);
			location.add(area->y);
			location.add(area->radius);

			navAreas.put(area->name, location);
			++added;
		}

		return added;
	}

private:
	// Structures name their area after their object ID
	static bool isStructureName(const String& name) {
		for (int i = 0; i < name.length(); ++i) {
			if (name.charAt(i) < '0' || name.charAt(i) > '9')
				return false;
		}

		return true;
	}

	// A mesh is square: the radius is half its side
	static bool isCovered(const StoredArea& area, const std::vector<const StoredArea*>& others) {
		for (const StoredArea* other : others) {
			if (fabs(area.x - other->x) <= other->radius && fabs(area.y - other->y) <= other->radius)
				return true;
		}

		return false;
	}
};

#endif /* UNLISTEDNAVAREAS_H_ */
