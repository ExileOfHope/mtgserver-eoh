/*
 * LavaDamage.cpp
 */

#include "LavaDamage.h"
#include "terrain/ribbon/ribbon_surface.h"

#include <algorithm>

bool lavaContact(bool lavaLake, float lakeHeight, bool onRibbon, float ribbonHeight, float z) {
	// Float tolerance: a creature at exactly surface + tolerance is still touching.
	const float tolerance = kLavaContactTolerance + 1e-4f;

	return (lavaLake && z <= lakeHeight + tolerance) || (onRibbon && z <= ribbonHeight + tolerance);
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
