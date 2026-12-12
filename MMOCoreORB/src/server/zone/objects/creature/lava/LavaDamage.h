/*
 * LavaDamage.h
 *
 * Mustafar lava: the pure decisions behind the burn.
 */

#ifndef LAVADAMAGE_H_
#define LAVADAMAGE_H_

#include <vector>

enum class LavaStep { Skip, Burn, Stop };

// A creature up to this far above a lava surface is in the lava.
constexpr float kLavaContactTolerance = 0.1f;

// NGE's lava test. lavaHere: a lava lake, ribbon or pool here, whose
// highest surface is surface. In lava when that surface lies above the ground, and the creature is in it (no more
// than kLavaContactTolerance above it), or above it with no solid floor holding it there: floorHeight, the floor
// nearest the creature, is not above the surface. A rider is judged at its mount.
bool lavaContact(bool lavaHere, float surface, float ground, float z, float floorHeight);

// Whether lavaContact needs the solid floor: lava over the ground, and the creature above its surface.
bool lavaNeedsFloorCheck(bool lavaHere, float surface, float ground, float z);

// The floor nearest height z among the ground and the object floors, as findClosestWorldFloor picks it.
float lavaClosestFloor(float ground, float z, const std::vector<float>& objectFloors);

// Whether to play the burning effect: never on a rider, as in NGE's client.
bool lavaBurningEffect(bool riding);

// One tick's damage: maxPool * percent / 100, reduced by resistance (0-100, clamped). Never negative.
float lavaTickDamage(float maxPool, float percent, float resistance);

// Skip: nothing to do (the zone has no lava, or the creature is not a player: NGE burns players only). Stop: not
// burning (dead, out of the zone, in a cell, out of the lava, or immune). Burn: in the lava and not immune.
LavaStep lavaStep(bool zoneHasLava, bool isPlayer, bool dead, bool inZone, bool inCell, bool inLava, float resistance);

#endif /* LAVADAMAGE_H_ */
