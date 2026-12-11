/*
 * LavaDamage.cpp
 */

#include "LavaDamage.h"
#include "terrain/ribbon/ribbon_surface.h"

#include <algorithm>
#include <cmath>

namespace {
// Float tolerance: a creature at exactly surface + kLavaContactTolerance is still in the lava.
const float kInLava = kLavaContactTolerance + 1e-4f;
}

bool lavaContact(bool lavaHere, float surface, float ground, float z, float floorHeight) {
	if (!lavaHere || surface <= ground)
		return false;

	if (z <= surface + kInLava)
		return true;

	return floorHeight <= surface + kInLava;
}

bool lavaNeedsFloorCheck(bool lavaHere, float surface, float ground, float z) {
	return lavaHere && surface > ground && z > surface + kInLava;
}

float lavaClosestFloor(float ground, float z, const std::vector<float>& objectFloors) {
	float closest = ground;

	for (float floor : objectFloors) {
		if (std::fabs(floor - z) < std::fabs(closest - z))
			closest = floor;
	}

	return closest;
}

bool lavaBurningEffect(bool riding) {
	return !riding;
}

float lavaTickDamage(float maxPool, float percent, float resistance) {
	const float keep = 1.0f - std::min(std::max(resistance, 0.0f), 100.0f) / 100.0f;

	return std::max(0.0f, maxPool * percent / 100.0f * keep);
}

LavaStep lavaStep(bool zoneHasLava, bool isPlayer, bool dead, bool inZone, bool inCell, bool inLava, float resistance) {
	if (!zoneHasLava || !isPlayer)
		return LavaStep::Skip;

	if (dead || !inZone || inCell || !inLava || resistance >= 100.0f)
		return LavaStep::Stop;

	return LavaStep::Burn;
}

bool lavaBlocksSpawn(bool onRibbon, bool lavaLake, float lakeHeight, float ground) {
	return onRibbon || (lavaLake && lakeHeight >= ground);
}
