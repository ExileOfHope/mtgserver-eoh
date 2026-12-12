/*
 * TerrainManager.h
 *
 *  Created on: 31/01/2010
 *      Author: victor
 */

#ifndef TERRAINMANAGER_H_
#define TERRAINMANAGER_H_

#include "terrain/TerrainAppearance.h"
#ifdef COMPILE_CORE3_TESTS
#include "gmock/gmock.h"
#endif
#include "TerrainCache.h"
#include "terrain/ribbon/lava_rule.h"
#include "terrain/ribbon/ribbon_surface.h"

class ProceduralTerrainAppearance;
class SharedObjectTemplate;

class TerrainManager : public Logger, public Object {
	// The height formula at the ground's poles.
	TerrainCache* heightCache;

	float min, max;

	bool lavaLakes = false;

	void loadRibbons(const String& terrainFile);

	float getPoleHeight(float x, float y);

protected:
	Reference<TerrainAppearance*> terrainData;

	// The lava surface of Mustafar's ribbons and their pools; empty on other planets.
	RibbonSurface ribbonSurface;

	void clearCache(TerrainGenerator* generator);

public:
	TerrainManager();
	~TerrainManager();

	bool initialize(const String& terrainFile);

	// The highest water surface at (x, y), ribbons and pools included. False, leaving waterHeight alone, where there
	// is none.
	inline bool getWaterHeight(float x, float y, float& waterHeight) const {
		int waterType = 0;

		return getWaterHeightAndType(x, y, waterHeight, waterType);
	}

	// getWaterHeight with that surface's NGE water type: 0 water, kLavaWaterType lava.
	bool getWaterHeightAndType(float x, float y, float& waterHeight, int& waterType) const;

	// A floor at (x, y) raised to where a creature of this swim height is held in lava; the floor itself where the
	// highest surface is not lava.
	float getLavaHeldHeight(float x, float y, float floor, float swimHeight) const;

	// Ribbons loaded, or a lava lake: the zone needs lava checks.
	inline bool hasLava() const {
		return lavaLakes || !ribbonSurface.empty();
	}

	/**
	 *  	|--------------- | x1,y1
	 *  	|----------------| <- stepping
	 *	|----------------|
	 *  	|----------------|
	 *x0,y0 |----------------|
	 */
	float getHighestHeight(float x0, float y0, float x1, float y1, int stepping = 1);
	float getLowestHeight(float x0, float y0, float x1, float y1, int stepping = 1);
	float getHighestHeightDifference(float x0, float y0, float x1, float y1, int stepping = 1);

	void addTerrainModification(float x, float y, const String& terrainModificationFilename, uint64 objectid);
	void removeTerrainModification(uint64 objectid);

	ProceduralTerrainAppearance* getProceduralTerrainAppearance();

	float getUnCachedHeight(float x, float y) const;

	// The level the game gives the ground it flattens under an object at (x, y): the height formula, not the drawn ground.
	float getFormulaHeight(float x, float y) const;

	// z, unless an object of this template flattens the ground under it: then that ground's level.
	float getPlacementHeight(SharedObjectTemplate* templateData, float x, float y, float z) const;

	virtual float getHeight(float x, float y);

	float getMin() const {
		if (terrainData) {
			return terrainData->getSize() / 2 * -1;
		} else {
			return -256;
		}
	}

	float getMax() const {
		if (terrainData) {
			return terrainData->getSize() / 2;
		} else {
			return 256;
		}
	}

	float getSize() const {
		return terrainData->getSize();
	}

	int getCacheHitCount() const {
		return heightCache->getHitCount();
	}

	int getCacheMissCount() const {
		return heightCache->getMissCount();
	}

	int getCacheClearCount() const {
		return heightCache->getClearCount();
	}

	int getCacheClearHeightsCount() const {
		return heightCache->getClearHeightsCount();
	}

	int getCachedValuesCount() const {
		return heightCache->getSize();
	}

	int getCacheEvictCount() const {
		return heightCache->getEvictCount();
	}
};

#ifdef COMPILE_CORE3_TESTS
class MockTerrainManager : public TerrainManager {
public:
	MOCK_METHOD2(getHeight,float(float x, float y));
};
#endif

#endif /* TERRAINMANAGER_H_ */
