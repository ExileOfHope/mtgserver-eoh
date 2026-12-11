/*
 * LavaDamage.h
 *
 * Mustafar lava: the pure decisions behind the burn (NGE Visual Conversion/LAVA_DAMAGE_DESIGN.md 6.2).
 */

#ifndef LAVADAMAGE_H_
#define LAVADAMAGE_H_

enum class LavaStep { Skip, Burn, Stop };

// In lava: a lava lake or a ribbon/pool surface, with the creature no more than kLavaContactTolerance above it.
bool lavaContact(bool lavaLake, float lakeHeight, bool onRibbon, float ribbonHeight, float z);

// One tick's damage: maxPool * percent / 100, reduced by resistance (0-100, clamped). Never negative.
float lavaTickDamage(float maxPool, float percent, float resistance);

// Skip: nothing to do (the zone has no lava, or the creature is not a player: NGE burns players only). Stop: not
// burning (dead, out of the zone, in a cell, out of the lava, or immune). Burn: in the lava and not immune.
LavaStep lavaStep(bool zoneHasLava, bool isPlayer, bool dead, bool inZone, bool inCell, bool inLava, float resistance);

// No spawning on a ribbon or pool, or where the ground is at or under the highest lava lake surface.
bool lavaBlocksSpawn(bool onRibbon, bool lavaLake, float lakeHeight, float ground);

#endif /* LAVADAMAGE_H_ */
