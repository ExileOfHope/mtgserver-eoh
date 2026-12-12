/*
 * TerrainManager.cpp
 *
 *  Created on: 18/04/2010
 *      Author: victor
 */

#include "TerrainManager.h"
#include "templates/building/SharedBuildingObjectTemplate.h"
#include "templates/manager/TemplateManager.h"
#include "terrain/DrawnGround.h"
#include "terrain/ProceduralTerrainAppearance.h"
#include "terrain/TerrainGenerator.h"
#include "terrain/SpaceTerrainAppearance.h"
#include "terrain/ribbon/RibbonLoad.h"
#include "templates/manager/DataArchiveStore.h"

#define USE_CACHED_HEIGHT

TerrainManager::TerrainManager() : Logger("TerrainManager") {
	heightCache = nullptr;

	min = max = 0;
}

TerrainManager::~TerrainManager() {
	delete heightCache;
}

bool TerrainManager::initialize(const String& terrainFile) {
	IffStream* iffStream = TemplateManager::instance()->openIffFile(terrainFile);

	if (iffStream == nullptr)
		return false;

	if (iffStream->getNextFormType() == 'PTAT') {
		terrainData = new ProceduralTerrainAppearance();
	} else if (iffStream->getNextFormType() == 'STAT') {
		terrainData = new SpaceTerrainAppearance();
	}

	bool val = terrainData->load(iffStream);

	delete iffStream;

	loadRibbons(terrainFile);

	if (heightCache != nullptr) {
		delete heightCache;
	}

	heightCache = new TerrainCache(this);

	min = getMin();
	max = getMax();

	return val;
}

void TerrainManager::loadRibbons(const String& terrainFile) {
	auto procedural = dynamic_cast<ProceduralTerrainAppearance*>(terrainData.get());
	lavaLakes = procedural != nullptr && procedural->hasWaterType(kLavaWaterType);

	String path = ribbonTreePath(terrainFile.toCharArray()).c_str();

	if (path.isEmpty())
		return;

	int size = 0;
	byte* data = DataArchiveStore::instance()->getData(path, size);

	if (data == nullptr || size <= 0) {
		delete [] data;
		return;
	}

	if (loadRibbonSurface(data, size, terrainFile, ribbonSurface))
		info(true) << "Loaded lava ribbon surface " << path;
	else
		error() << "Could not use the lava ribbon data " << path;

	delete [] data;
}

/**
 *	|----------------| x1,y1
 *	|----------------| <- stepping
 *	|----------------|
 *  	|----------------|
 *x0,y0 |----------------|
 */
float TerrainManager::getHighestHeight(float x0, float y0, float x1, float y1, int stepping) {
	int deltaX = (int)fabs(x1 - x0);
	int deltaY = (int)fabs(y1 - y0);

	float maxHeight = -16000.f;

	for (int i = (int)y0; i < (int)y0 + deltaY; i += stepping) {
		for (int j = (int)x0; j < (int)x0 + deltaX; j += stepping) {
			float height = getHeight(j, i);

			if (height > maxHeight)
				maxHeight = height;
		}
	}

	return maxHeight;
}

float TerrainManager::getLowestHeight(float x0, float y0, float x1, float y1, int stepping) {
	int deltaX = (int)fabs(x1 - x0);
	int deltaY = (int)fabs(y1 - y0);

	float minHeight = 16000.f;

	for (int i = (int)y0; i < (int)y0 + deltaY; i += stepping) {
		for (int j = (int)x0; j < (int)x0 + deltaX; j += stepping) {
			float height = getHeight(j, i);

			if (height < minHeight)
				minHeight = height;
		}
	}

	return minHeight;
}

float TerrainManager::getHighestHeightDifference(float x0, float y0, float x1, float y1, int stepping) {
	return getHighestHeight(x0, y0, x1, y1, stepping) - getLowestHeight(x0, y0, x1, y1, stepping);
}

void TerrainManager::addTerrainModification(float x, float y, const String& terrainModificationFilename, uint64 objectid) {
	ProceduralTerrainAppearance* ptat = dynamic_cast<ProceduralTerrainAppearance*>(terrainData.get());

	if (ptat == nullptr)
		return;

	IffStream* stream = TemplateManager::instance()->openIffFile(terrainModificationFilename);

	if (stream == nullptr) {
		error("could not find custom terrain file: " + terrainModificationFilename);
		return;
	}

	//to be safe that the generator is not deleted when we clear the cache
	Locker locker(ptat->getGuard());

	TerrainGenerator* generator = ptat->addTerrainModification(stream, x, y, objectid);
	if (generator == nullptr) {
		error("could not add custom terrain file: " + terrainModificationFilename);

		return;
	}

	clearCache(generator);

	locker.release();

	delete stream;
}

void TerrainManager::clearCache(TerrainGenerator* generator) {
/*	totalHitCount.add(getCurrentCacheHitCount());
	totalMissCount.add(getCurrentCacheMissCount());*/

	heightCache->clear(generator);
}

void TerrainManager::removeTerrainModification(uint64 objectid) {
	ProceduralTerrainAppearance* ptat = dynamic_cast<ProceduralTerrainAppearance*>(terrainData.get());

	if (ptat == nullptr)
		return;

	TerrainGenerator* generator = ptat->removeTerrainModification(objectid);

	if (generator != nullptr) {
		clearCache(generator);

		delete generator;
	}
}

ProceduralTerrainAppearance* TerrainManager::getProceduralTerrainAppearance() {
	return dynamic_cast<ProceduralTerrainAppearance*>(terrainData.get());
}

float TerrainManager::getUnCachedHeight(float x, float y) const {
	if (terrainData == nullptr) {
		return 0.f;
	}

	return terrainData->getHeight(x, y);
}

float TerrainManager::getFormulaHeight(float x, float y) const {
	if (terrainData == nullptr) {
		return 0.f;
	}

	return terrainData->getFormulaHeight(x, y);
}

float TerrainManager::getPlacementHeight(SharedObjectTemplate* templateData, float x, float y, float z) const {
	auto building = dynamic_cast<SharedBuildingObjectTemplate*>(templateData);

	if (building == nullptr || building->getTerrainModificationFile().isEmpty())
		return z;

	return getFormulaHeight(x, y);
}

bool TerrainManager::getWaterHeightAndType(float x, float y, float& waterHeight, int& waterType) const {
	bool found = terrainData->getWater(x, y, waterHeight, waterType);
	float ribbonHeight = 0;

	if (ribbonSurface.surfaceAt(x, y, ribbonHeight) && (!found || ribbonHeight > waterHeight)) {
		waterHeight = ribbonHeight;
		waterType = kLavaWaterType;
		found = true;
	}

	return found;
}

float TerrainManager::getLavaHeldHeight(float x, float y, float floor, float swimHeight) const {
	float surface = 0;
	int waterType = 0;

	if (!hasLava() || !getWaterHeightAndType(x, y, surface, waterType) || waterType != kLavaWaterType)
		return floor;

	return lavaHeldHeight(floor, surface, swimHeight);
}

float TerrainManager::getPoleHeight(float x, float y) {
	// The cache could not clear a pole on the planet's edge again when the ground there changes.
	if (heightCache == nullptr || x <= min || x >= max || y <= min || y >= max)
		return getFormulaHeight(x, y);

	return heightCache->getHeight(x, y);
}

float TerrainManager::getHeight(float x, float y) {
	if (x <= min || x >= max || y <= min || y >= max) {
		warning() << "position  (" << x << ", " << y << ") out of planet/cache bounds: ["
				<< min << ", " << max << "]";

		StackTrace::printStackTrace();

		return 0.f;
	}

#ifdef USE_CACHED_HEIGHT
	const float spacing = terrainData->getDistanceBetweenPoles();

	if (!(spacing > 0))
		return getUnCachedHeight(x, y);

	return DrawnGround::height(x, y, spacing, [this](float poleX, float poleY) {
		return getPoleHeight(poleX, poleY);
	});
#else
	return getUnCachedHeight(x, y);
#endif
}
