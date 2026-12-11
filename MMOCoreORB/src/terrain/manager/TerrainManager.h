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
#include "terrain/ribbon/ribbon_surface.h"

class ProceduralTerrainAppearance;

class TerrainManager : public Logger, public Object {
	Reference<TerrainAppearance*> terrainData;

	TerrainCache* heightCache;

	float min, max;

	// Mustafar lava (LAVA_DAMAGE_DESIGN.md 6.2): the ribbon and pool surface, and whether any lake is lava.
	RibbonSurface ribbonSurface;
	bool lavaLakes = false;

	void loadRibbons(const String& terrainFile);

protected:
	void clearCache(TerrainGenerator* generator);

public:
	TerrainManager();
	~TerrainManager();

	bool initialize(const String& terrainFile);

	inline bool getWaterHeight(float x, float y, float& waterHeight) const {
		return terrainData->getWater(x, y, waterHeight);
	}

	// The water height and NGE's water type (0 water, 1 lava). Ribbons are not water.
	inline bool getWaterHeightAndType(float x, float y, float& waterHeight, int& waterType) const {
		return terrainData->getWater(x, y, waterHeight, waterType);
	}

	// The highest lava lake surface at (x, y) (NGE water type 1). Mustafar's lava sea contains most other lakes.
	inline bool getLavaLakeHeight(float x, float y, float& height) const {
		return terrainData->getWaterSurface(x, y, 1, height);
	}

	// The lava surface of a ribbon or pool at (x, y); false off the ribbons or with no ribbon data.
	inline bool getRibbonSurface(float x, float y, float& height) const {
		return ribbonSurface.surfaceAt(x, y, height);
	}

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

	float getCachedHeight(float x, float y);
	float getUnCachedHeight(float x, float y) const;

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
