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

	virtual float getHeight(float x, float y) const {
		return 0;
	}

	virtual bool getWater(float x, float y, float& waterHeight) const {
		return false;
	}

	// The water height and NGE's water type (0 water, 1 lava) of the water at a point.
	virtual bool getWater(float x, float y, float& waterHeight, int& waterType) const {
		waterType = 0;
		return getWater(x, y, waterHeight);
	}

	// The highest surface among the water boundaries of one NGE type that contain the point. Unlike getWater, which
	// returns the first boundary found, this sees a lake that lies inside a larger, lower one.
	virtual bool getWaterSurface(float x, float y, int waterType, float& height) const {
		return false;
	}
};

#endif /* TERRAINAPPEARANCE_H_ */
