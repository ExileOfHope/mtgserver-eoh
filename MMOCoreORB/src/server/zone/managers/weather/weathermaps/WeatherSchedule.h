// Planet-wide weather that moves one level at a time, with its own odds and durations for each level.
#ifndef WEATHERSCHEDULE_H_
#define WEATHERSCHEDULE_H_

#include "engine/engine.h"

class WeatherSchedule {
public:
	static const int LEVELS = 4;

private:
	static const int MAXSECONDS = 24 * 60 * 60;

	int chances[LEVELS];  // percent, for the level that clear weather heads for next
	int shortest[LEVELS], longest[LEVELS];  // seconds
	int level = 0, target = 0;
	bool enabled = false, started = false;

public:
	/**
	 * Reads weatherChances and weatherDurations from the planet's table and starts over from clear weather.
	 * Without either table the schedule is off.
	 * @return false if the tables are wrong; the schedule is then off too
	 */
	bool readObject(LuaObject& planet) {
		level = target = 0;
		enabled = started = false;

		LuaObject chancesTable = planet.getObjectField("weatherChances");
		bool noChances = lua_isnil(planet.getLuaState(), -1), chancesRead = readChances(chancesTable);
		chancesTable.pop();

		LuaObject durationsTable = planet.getObjectField("weatherDurations");
		bool noDurations = lua_isnil(planet.getLuaState(), -1), durationsRead = readDurations(durationsTable);
		durationsTable.pop();

		enabled = chancesRead && durationsRead;
		return enabled || (noChances && noDurations);
	}

	bool isEnabled() const {
		return enabled;
	}

	int getLevel() const {
		return level;
	}

	/**
	 * Moves to the next weather.
	 * @param randomBetween (low, high) gives a random whole number from low to high, both included
	 * @return how long the new level lasts, in seconds
	 */
	template <class RandomBetween>
	int next(RandomBetween randomBetween) {
		if (!started)
			started = true;
		else if (level != target)
			level += level < target ? 1 : -1;
		else if (level > 0) {
			target = 0;
			--level;
		} else {
			target = drawTarget(randomBetween(1, 100));
			if (target > 0)
				++level;
		}

		int seconds = randomBetween(shortest[level], longest[level]);
		return level == target ? seconds : seconds / 2;
	}

private:
	bool readChances(LuaObject& table) {
		if (!table.isValidTable() || table.getTableSize() != LEVELS)
			return false;

		int sum = 0;

		for (int i = 0; i < LEVELS; ++i) {
			chances[i] = table.getSignedIntAt(i + 1);
			if (chances[i] < 0 || chances[i] > 100)
				return false;
			sum += chances[i];
		}

		return sum == 100;
	}

	bool readDurations(LuaObject& table) {
		if (!table.isValidTable() || table.getTableSize() != LEVELS)
			return false;

		for (int i = 0; i < LEVELS; ++i) {
			LuaObject range = table.getObjectAt(i + 1);
			bool isRange = range.isValidTable() && range.getTableSize() == 2;

			if (isRange) {
				shortest[i] = range.getSignedIntAt(1);
				longest[i] = range.getSignedIntAt(2);
			}

			range.pop();

			// From 2 seconds, as half of it is used on the way between levels.
			if (!isRange || shortest[i] < 2 || longest[i] < shortest[i] || longest[i] > MAXSECONDS)
				return false;
		}

		return true;
	}

	int drawTarget(int roll) const {
		for (int i = 0; i < LEVELS; ++i) {
			if (roll <= chances[i])
				return i;
			roll -= chances[i];
		}

		return 0;
	}
};

#endif /* WEATHERSCHEDULE_H_ */
