/*
 * AffectorRiver.h
 *
 *  Created on: 31/01/2010
 *      Author: victor
 */

#ifndef AFFECTORRIVER_H_
#define AFFECTORRIVER_H_

#include "../ProceduralRule.h"
#include "terrain/layer/affectors/AffectorProceduralRule.h"
#include "../Road.h"
#include "../RoadLine.h"
#include "../HeightData.h"

class MapFractal;

class Point2D  {
public:
	float x, y;

	Point2D() {
	}

	Point2D(float xPos, float yPos) {
		x = xPos;
		y = yPos;
	}

	inline float getX() const {
		return x;
	}

	inline float getY() const {
		return y;
	}
};


class AffectorRiver : public ProceduralRule<'ARIV'>, public AffectorProceduralRule {
	Road road;
	HeightData hdta;
	RoadLine line;

	float halfWidth;
	int bankFamilyID;
	int bottomFamilyID;

	int featheringType;
	float featheringAmount;

	float trenchDepth;
	float velocity;

	int hasLocalWaterTable;
	float waterDepth;
	float waterWidth;
	float waterShaderSize;
	String waterShader;

	// Narrows the river along its length. Kept behind a pointer: MapFractal.h brings in PerlinNoise.h's B and N macros.
	MapFractal* widthNoise;

public:
	AffectorRiver();
	~AffectorRiver();

	AffectorRiver(const AffectorRiver&) = delete;
	AffectorRiver& operator=(const AffectorRiver&) = delete;

	void process(float x, float y, float transformValue, float& baseValue, TerrainGenerator* terrainGenerator);

	void parseFromIffStream(engine::util::IffStream* iffStream);
	void parseFromIffStream(engine::util::IffStream* iffStream, Version<'0005'>);

	bool isEnabled() {
		return informationHeader.isEnabled();
	}
};


#endif /* AFFECTORRIVER_H_ */
