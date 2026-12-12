/*
 * TerrainAppearance.h
 *
 *  Created on: 18/10/2013
 *      Author: victor
 */

#ifndef TERRAINAPPEARANCE_H_
#define TERRAINAPPEARANCE_H_

#include "system/lang/Object.h"
#include "engine/util/iffstream/IffStream.h"

class TerrainAppearance : public Object {
public:
	virtual bool load(engine::util::IffStream* iffStream) = 0;
	virtual float getSize() const = 0;

	// The ground creatures stand on.
	virtual float getHeight(float x, float y) const {
		return 0;
	}

	// The height formula itself, which the ground only meets at its poles.
	virtual float getFormulaHeight(float x, float y) const {
		return getHeight(x, y);
	}

	// Metres between the ground's poles; 0 where the ground is the formula.
	virtual float getDistanceBetweenPoles() const {
		return 0;
	}

	// The highest water surface at a point; false, leaving waterHeight alone, where there is none.
	virtual bool getWater(float x, float y, float& waterHeight) const {
		return false;
	}

	// getWater with that surface's NGE water type (0 water, 1 lava).
	virtual bool getWater(float x, float y, float& waterHeight, int& waterType) const {
		waterType = 0;
		return getWater(x, y, waterHeight);
	}
};

#endif /* TERRAINAPPEARANCE_H_ */
