#ifndef LAVALAKEFLOAT_H_
#define LAVALAKEFLOAT_H_

// Mustafar's raised lava lakes are NGE water (type 1), and NGE keeps creatures on them at the surface (its mining
// droids spawn at 99.8 m in the 100 m lake). Outdoor AI therefore floats on a lava lake as it does on water, swimHeight
// under the surface, instead of walking the lake bed below: the generic water lookup sees only the first water
// boundary, which on Mustafar is the 0 m lava sea (LAVA_DAMAGE_DESIGN.md 9). NPCs never burn, so this only moves them.
inline float lavaLakeFloatHeight(bool lavaLake, float lakeHeight, float floorHeight, float swimHeight) {
	if (lavaLake && lakeHeight > floorHeight + swimHeight)
		return lakeHeight - swimHeight;

	return floorHeight;
}

#endif /* LAVALAKEFLOAT_H_ */
