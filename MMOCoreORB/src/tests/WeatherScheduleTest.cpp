// The weather schedule (weathermaps/WeatherSchedule.h), its settings in weather_manager.lua, and the manager using it.
#include <deque>
#include <random>
#include <string>
#include <vector>

#include "gtest/gtest.h"
#include "engine/lua/Lua.h"
#include "conf/ConfigManager.h"
#include "server/zone/GroundZone.h"
#include "server/zone/ZoneProcessServer.h"
#include "server/zone/ZoneServer.h"
#include "server/zone/managers/weather/WeatherManager.h"
#include "server/zone/managers/weather/weathermaps/WeatherSchedule.h"
#include "server/zone/objects/creature/CreatureObject.h"

namespace {
const char* const kChances = "weatherChances = {70, 15, 10, 5}";
const char* const kDurations = "weatherDurations = {{1200, 2400}, {240, 480}, {120, 300}, {120, 300}}";

struct Planet {
	Lua lua;
	WeatherSchedule schedule;
	bool valid;

	explicit Planet(const std::string& fields) {
		lua.init();
		lua.runString(("planet = {" + fields + "}").c_str());
		LuaObject object = lua.getGlobalObject("planet");
		int before = lua_gettop(object.getLuaState());
		valid = schedule.readObject(object);
		EXPECT_EQ(before, lua_gettop(object.getLuaState())) << fields;
		object.pop();
	}
};

std::string both() {
	return std::string(kChances) + ", " + kDurations;
}

// Answers with the given rolls and the middle of every duration range, and notes the ranges asked for.
struct Dice {
	std::deque<int> rolls;
	std::vector<std::pair<int, int>> ranges;

	int operator()(int low, int high) {
		if (low == 1 && high == 100) {
			EXPECT_FALSE(rolls.empty());
			int roll = rolls.empty() ? 1 : rolls.front();
			if (!rolls.empty())
				rolls.pop_front();
			return roll;
		}
		ranges.push_back({low, high});
		return (low + high) / 2;
	}
};

struct Step {
	int level, seconds;
	bool operator==(const Step& other) const {
		return level == other.level && seconds == other.seconds;
	}
};

void PrintTo(const Step& step, std::ostream* out) {
	*out << "level " << step.level << " for " << step.seconds << " s";
}

std::vector<Step> play(std::deque<int> rolls, int steps) {
	Planet planet(both());
	Dice dice{rolls, {}};
	std::vector<Step> result;
	for (int i = 0; i < steps; ++i) {
		int seconds = planet.schedule.next(std::ref(dice));
		result.push_back({planet.schedule.getLevel(), seconds});
	}
	return result;
}
}  // namespace

TEST(WeatherScheduleTest, StartsClearWithoutARoll) {
	EXPECT_EQ((std::vector<Step>{{0, 1800}}), play({}, 1));
}

TEST(WeatherScheduleTest, StaysClear) {
	EXPECT_EQ((std::vector<Step>{{0, 1800}, {0, 1800}, {0, 1800}}), play({1, 70}, 3));
}

// Half the time at each level on the way up and down, the whole time at the target.
TEST(WeatherScheduleTest, GoesUpAndDownOneLevelAtATime) {
	EXPECT_EQ((std::vector<Step>{{0, 1800}, {1, 360}, {0, 1800}}), play({71}, 3));
	EXPECT_EQ((std::vector<Step>{{0, 1800}, {1, 180}, {2, 210}, {1, 180}, {0, 1800}}), play({86}, 5));
	EXPECT_EQ((std::vector<Step>{{0, 1800}, {1, 180}, {2, 105}, {3, 210}, {2, 105}, {1, 180}, {0, 1800}}), play({96}, 7));
}

TEST(WeatherScheduleTest, OddsChangeAtTheirBorders) {
	auto highest = [](int roll) {
		int level = 0;
		for (const Step& step : play({roll, 1, 1, 1, 1}, 5))
			level = std::max(level, step.level);
		return level;
	};

	EXPECT_EQ(0, highest(70));
	EXPECT_EQ(1, highest(71));
	EXPECT_EQ(1, highest(85));
	EXPECT_EQ(2, highest(86));
	EXPECT_EQ(2, highest(95));
	EXPECT_EQ(3, highest(96));
	EXPECT_EQ(3, highest(100));
}

TEST(WeatherScheduleTest, DrawsEachLevelsOwnRange) {
	Planet planet(both());
	Dice dice{{96}, {}};
	for (int i = 0; i < 4; ++i)
		planet.schedule.next(std::ref(dice));
	EXPECT_EQ((std::vector<std::pair<int, int>>{{1200, 2400}, {240, 480}, {120, 300}, {120, 300}}), dice.ranges);
}

// The shares NGE's own script gives.
TEST(WeatherScheduleTest, GivesNgesSharesOfTime) {
	Planet planet(both());
	ASSERT_TRUE(planet.schedule.isEnabled());
	std::mt19937 generator(1);
	auto between = [&](int low, int high) { return std::uniform_int_distribution<int>(low, high)(generator); };
	double time[5] = {}, total = 0;

	for (int i = 0; i < 2000000; ++i) {
		int seconds = planet.schedule.next(between);
		ASSERT_GT(seconds, 0);
		ASSERT_LE(0, planet.schedule.getLevel());
		ASSERT_GE(3, planet.schedule.getLevel());
		time[planet.schedule.getLevel()] += seconds;
		total += seconds;
	}

	EXPECT_NEAR(92.3, 100 * time[0] / total, 0.1);
	EXPECT_NEAR(5.5, 100 * time[1] / total, 0.1);
	EXPECT_NEAR(1.6, 100 * time[2] / total, 0.1);
	EXPECT_NEAR(0.5, 100 * time[3] / total, 0.1);
}

TEST(WeatherScheduleTest, ReadsItsTables) {
	Planet planet(both());
	EXPECT_TRUE(planet.valid);
	EXPECT_TRUE(planet.schedule.isEnabled());
}

TEST(WeatherScheduleTest, IsOffWithoutTables) {
	Planet planet("weatherStability = 90");
	EXPECT_TRUE(planet.valid);
	EXPECT_FALSE(planet.schedule.isEnabled());
}

TEST(WeatherScheduleTest, RefusesWrongTables) {
	const std::string chances = kChances, durations = kDurations;
	for (const std::string& fields : {
			chances,
			durations,
			chances + ", weatherDurations = 5",
			"weatherChances = {70, 15, 15}, " + durations,
			"weatherChances = {70, 15, 10, 4, 1}, " + durations,
			"weatherChances = {70, 15, 10, 6}, " + durations,
			"weatherChances = {120, -20, 0, 0}, " + durations,
			chances + ", weatherDurations = {{1200, 2400}, {240, 480}, {120, 300}}",
			chances + ", weatherDurations = {{1200, 2400}, {240, 480}, {120, 300}, 120}",
			chances + ", weatherDurations = {{1200, 2400}, {240, 480}, {120, 300}, {120}}",
			chances + ", weatherDurations = {{1200, 2400}, {240, 480}, {120, 300}, {300, 120}}",
			chances + ", weatherDurations = {{1200, 2400}, {240, 480}, {120, 300}, {1, 300}}",
			chances + ", weatherDurations = {{1200, 100000000}, {240, 480}, {120, 300}, {120, 300}}"}) {
		Planet planet(fields);
		EXPECT_FALSE(planet.valid) << fields;
		EXPECT_FALSE(planet.schedule.isEnabled()) << fields;
	}
}

// Reading again starts over from clear weather, and tables that are gone switch the schedule off.
TEST(WeatherScheduleTest, ReadingAgainStartsOver) {
	Planet planet(both()), plain("weatherStability = 90");
	Dice dice{{96}, {}};
	for (int i = 0; i < 3; ++i)
		planet.schedule.next(std::ref(dice));
	ASSERT_EQ(2, planet.schedule.getLevel());

	LuaObject object = planet.lua.getGlobalObject("planet");
	ASSERT_TRUE(planet.schedule.readObject(object));
	object.pop();
	EXPECT_EQ(0, planet.schedule.getLevel());
	EXPECT_EQ(1800, planet.schedule.next(std::ref(dice)));
	EXPECT_EQ(0, planet.schedule.getLevel());

	object = plain.lua.getGlobalObject("planet");
	ASSERT_TRUE(planet.schedule.readObject(object));
	object.pop();
	EXPECT_FALSE(planet.schedule.isEnabled());
}

TEST(WeatherManagerLuaTest, OnlyMustafarHasASchedule) {
	Lua lua;
	lua.init();
	ASSERT_TRUE(lua.runFile("scripts/managers/weather_manager.lua"));

	for (const char* name : {"corellia", "tatooine", "dantooine", "dathomir", "endor", "kashyyyk_hunting", "kashyyyk_main",
			"lok", "mustafar", "naboo", "rori", "talus", "yavin4"}) {
		LuaObject planet = lua.getGlobalObject(name);
		ASSERT_TRUE(planet.isValidTable()) << name;
		WeatherSchedule schedule;
		EXPECT_TRUE(schedule.readObject(planet)) << name;
		EXPECT_EQ(String(name) == "mustafar", schedule.isEnabled()) << name;
		planet.pop();
	}
}

namespace {
// A zone that has its map limits without loading its terrain.
class FlatZoneImplementation : public GroundZoneImplementation {
public:
	FlatZoneImplementation(ZoneProcessServer* server, const String& name) : GroundZoneImplementation(server, name) {
		_initializeImplementation();
	}

	void setStub(GroundZone* zone) {
		_setStub(zone);
	}

	float getMinX() override { return -8192; }
	float getMaxX() override { return 8192; }
	float getMinY() override { return -8192; }
	float getMaxY() override { return 8192; }
};

class FlatZone : public GroundZone {
public:
	FlatZone(ZoneProcessServer* server, const String& name) : GroundZone(DummyConstructorParameter::instance()) {
		FlatZoneImplementation* implementation = new FlatZoneImplementation(server, name);
		_impl = implementation;
		implementation->setStub(this);
	}
};

class WeatherManagerTest : public ::testing::Test {
protected:
	Reference<ZoneServer*> zoneServer;
	Reference<ZoneProcessServer*> processServer;
	Reference<GroundZone*> zone;
	Reference<WeatherManager*> manager;

	void start(const String& planet) {
		ASSERT_TRUE(ConfigManager::instance()->loadConfigData());
		zoneServer = new ZoneServer(ConfigManager::instance());
		processServer = new ZoneProcessServer(zoneServer);
		zone = new FlatZone(processServer, planet);
		manager = new WeatherManager(zone);
		manager->initialize();
	}

	void TearDown() override {
		if (manager != nullptr)
			manager->disableWeather(createPlayer(0, 0));  // stops its event
	}

	static Reference<CreatureObject*> createPlayer(float x, float y) {
		static AtomicLong nextObjectID(5000);
		Reference<CreatureObject*> player = new CreatureObject();
		player->setContainerComponent("ContainerComponent");
		player->setGroundZoneComponent("GroundZoneComponent");
		player->_setObjectID(nextObjectID.increment());
		player->initializeContainerObjectsMap();
		player->initializePosition(x, 0, y);
		player->setCurrentWind(0);
		player->setCurrentWeather(0xFF);
		return player;
	}

	int weatherAt(CreatureObject* player) {
		Locker locker(player);
		manager->sendWeatherTo(player);
		return player->getCurrentWeather();
	}
};
}  // namespace

// Players anywhere, and those who arrive in mid-storm, get the same level; it moves one step at a time.
TEST_F(WeatherManagerTest, MustafarHasOneLevelForThePlanet) {
	start("mustafar");
	Reference<CreatureObject*> here = createPlayer(-2500, 2500), there = createPlayer(3000, -3000);
	EXPECT_EQ(0, weatherAt(here));
	int last = 0, counts[5] = {};

	for (int i = 0; i < 4000; ++i) {
		manager->createNewWeatherPattern();
		int level = weatherAt(here);
		ASSERT_LE(0, level);
		ASSERT_GE(3, level);
		ASSERT_GE(1, std::abs(level - last));
		ASSERT_EQ(level, weatherAt(there));
		++counts[level];
		last = level;

		if (level == 2) {
			Reference<CreatureObject*> arrival = createPlayer(0, 0);
			ASSERT_EQ(2, weatherAt(arrival));
		}
	}

	for (int level = 0; level <= 3; ++level)
		EXPECT_GT(counts[level], 0) << level;
}

TEST_F(WeatherManagerTest, AdminsCanHoldALevelAndStartOver) {
	start("mustafar");
	Reference<CreatureObject*> player = createPlayer(0, 0);
	manager->changeWeather(player, 2);
	EXPECT_FALSE(manager->isWeatherEnabled());
	EXPECT_EQ(2, weatherAt(player));
	manager->enableWeather(player);
	EXPECT_TRUE(manager->isWeatherEnabled());
	EXPECT_EQ(0, weatherAt(player));
}

// A planet without the tables still jumps between levels: today's method.
TEST_F(WeatherManagerTest, OtherPlanetsKeepTheirMethod) {
	start("dathomir");
	Reference<CreatureObject*> player = createPlayer(0, 0);
	int last = weatherAt(player);
	bool jumped = false;

	for (int i = 0; i < 2000 && !jumped; ++i) {
		manager->createNewWeatherPattern();
		int level = weatherAt(player);
		jumped = std::abs(level - last) > 1;
		last = level;
	}

	EXPECT_TRUE(jumped);
}
