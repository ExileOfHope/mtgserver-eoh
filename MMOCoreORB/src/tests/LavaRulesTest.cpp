// Mustafar lava rules, damage and decisions (LAVA_DAMAGE_PLAN.md Task 5).
#include "gtest/gtest.h"
#include "server/zone/objects/creature/lava/LavaDamage.h"
#include "server/zone/objects/creature/lava/LavaRules.h"
#include "conf/ConfigManager.h"
#include "templates/manager/DataArchiveStore.h"

#include <sys/stat.h>

// The server's own tables: LavaRules::loadFromArchive reads them from the configured TRE archives at startup.
TEST(LavaRulesTest, LoadsArchiveTables) {
	ASSERT_TRUE(ConfigManager::instance()->loadConfigData());
	const String& trePath = ConfigManager::instance()->getTrePath();
	struct stat treFolder;
	if (stat(trePath.toCharArray(), &treFolder) != 0 || !S_ISDIR(treFolder.st_mode))
		GTEST_SKIP() << "no TRE folder at " << trePath.toCharArray();
	DataArchiveStore::instance()->loadTres(trePath, ConfigManager::instance()->getTreFiles());

	LavaRules rules;
	ASSERT_TRUE(rules.loadFromArchive()) << "no lava water tables in the configured archives";
	const LavaWaterValues& lava = rules.getLava();
	EXPECT_TRUE(lava.causesDamage);
	EXPECT_TRUE(lava.damageKills);
	EXPECT_EQ(1, lava.intervalSecs);
	EXPECT_FLOAT_EQ(35, lava.percent);
	EXPECT_FLOAT_EQ(100, rules.getResistance("object/mobile/vehicle/landspeeder_lava_skiff.iff"));
	EXPECT_FLOAT_EQ(100, rules.getResistance("object/mobile/som/lava_flea.iff"));
	EXPECT_FLOAT_EQ(0, rules.getResistance("object/mobile/vehicle/speederbike.iff"));
	EXPECT_FLOAT_EQ(0, rules.getResistance(""));
}

TEST(LavaRulesTest, TickDamage) {
	EXPECT_FLOAT_EQ(770, lavaTickDamage(2200, 35, 0));
	EXPECT_FLOAT_EQ(350, lavaTickDamage(1000, 35, 0));
	EXPECT_FLOAT_EQ(0, lavaTickDamage(2200, 35, 100));
	EXPECT_FLOAT_EQ(385, lavaTickDamage(2200, 35, 50));
	EXPECT_FLOAT_EQ(0, lavaTickDamage(2200, 35, 150));
}

// NGE's lava test: the lava must lie over the ground, and a creature above it is in it
// unless a solid floor holds it there. Arguments: lavaHere, surface, ground, z, floorHeight.
TEST(LavaContactTest, WadingAndShallowLavaBurn) {
	EXPECT_TRUE(lavaContact(true, 100, 90, 99.5f, 90));
	EXPECT_TRUE(lavaContact(true, 100, 99.9f, 99.9f, 99.9f));
	EXPECT_TRUE(lavaContact(true, 100, 90, 100.1f, 90));
}

TEST(LavaContactTest, ShoreAtOrAboveTheLavaNeverBurns) {
	// The old 0.1 m band: ground just above the surface used to burn.
	EXPECT_FALSE(lavaContact(true, 100, 100.05f, 100.05f, 100.05f));
	EXPECT_FALSE(lavaContact(true, 100, 100, 100, 100));
	EXPECT_FALSE(lavaContact(false, 0, -50, -50, -50));
}

TEST(LavaContactTest, SolidFloorAboveTheLavaNeverBurns) {
	EXPECT_FALSE(lavaContact(true, 100, 90, 105, 105));
	EXPECT_FALSE(lavaContact(true, 100, 90, 100.5f, 100.5f));
}

TEST(LavaContactTest, HoveringMountOverLavaBurns) {
	// A rider is judged at its mount; a hovering mount has no floor under it but the lava.
	EXPECT_TRUE(lavaContact(true, 100, 99.5f, 101.5f, 99.5f));
	EXPECT_TRUE(lavaContact(true, 100, 60, 103, 60));
}

TEST(LavaContactTest, FloorCheckOnlyAboveLavaOverGround) {
	EXPECT_TRUE(lavaNeedsFloorCheck(true, 100, 90, 105));
	EXPECT_FALSE(lavaNeedsFloorCheck(true, 100, 90, 99.5f));
	EXPECT_FALSE(lavaNeedsFloorCheck(true, 100, 100.05f, 105));
	EXPECT_FALSE(lavaNeedsFloorCheck(false, 100, 90, 105));
}

TEST(LavaContactTest, ClosestFloorToTheCreature) {
	// As findClosestWorldFloor: the floor nearest the creature's height, the ground included.
	EXPECT_FLOAT_EQ(105, lavaClosestFloor(90, 105.2f, {105, 120}));
	EXPECT_FLOAT_EQ(90, lavaClosestFloor(90, 92, {110}));
	EXPECT_FLOAT_EQ(90, lavaClosestFloor(90, 101.5f, {}));
}

TEST(LavaDecisionTest, RiderSeesNoBurningEffect) {
	// NGE's client never plays the burning effect on a rider; the damage still applies.
	EXPECT_FALSE(lavaBurningEffect(true));
	EXPECT_TRUE(lavaBurningEffect(false));
}

TEST(LavaDecisionTest, CellParentNeverBurnsRiderUsesMount) {
	EXPECT_EQ(LavaStep::Stop, lavaStep(true, true, false, true, true, true, 0));
	EXPECT_EQ(LavaStep::Stop, lavaStep(true, true, false, true, false, true, 100));
	EXPECT_EQ(LavaStep::Burn, lavaStep(true, true, false, true, false, true, 0));
	EXPECT_EQ(LavaStep::Stop, lavaStep(true, true, false, true, false, false, 0));
}

TEST(LavaDecisionTest, DeadOrZonelessStops) {
	EXPECT_EQ(LavaStep::Stop, lavaStep(true, true, true, true, false, true, 0));
	EXPECT_EQ(LavaStep::Stop, lavaStep(true, true, false, false, false, true, 0));
}

// NGE burns players only: its immunity table lists only what players ride, and NPCs it spawns in lava (the
// mining droids in lake 4) survive there. A rider is still judged by the mount's resistance.
TEST(LavaDecisionTest, NonPlayersNeverBurn) {
	EXPECT_EQ(LavaStep::Skip, lavaStep(true, false, false, true, false, true, 0));
	EXPECT_EQ(LavaStep::Burn, lavaStep(true, true, false, true, false, true, 0));
	EXPECT_EQ(LavaStep::Stop, lavaStep(true, true, false, true, false, true, 100));
}

// No spawning on a ribbon or pool, or under any lava lake surface (user, 2026-12-08).
TEST(LavaSpawnTest, RibbonsAndLavaLakesBlockSpawns) {
	EXPECT_TRUE(lavaBlocksSpawn(true, false, 0, 120));
	EXPECT_TRUE(lavaBlocksSpawn(false, true, 100, 99.8f));
	EXPECT_TRUE(lavaBlocksSpawn(false, true, 100, 100));
	EXPECT_FALSE(lavaBlocksSpawn(false, true, 100, 100.5f));
	EXPECT_FALSE(lavaBlocksSpawn(false, false, 0, -5));
}

TEST(LavaDecisionTest, NoLavaPlanetSkips) {
	EXPECT_EQ(LavaStep::Skip, lavaStep(false, true, false, true, false, true, 0));
	EXPECT_EQ(LavaStep::Skip, lavaStep(false, true, true, false, true, false, 100));
}
