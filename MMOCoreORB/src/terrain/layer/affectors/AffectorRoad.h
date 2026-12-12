/*
 * AffectorRoad.h
 *
 *  Created on: 01/02/2010
 *      Author: victor
 */

#ifndef AFFECTORROAD_H_
#define AFFECTORROAD_H_

#include "../ProceduralRule.h"
#include "../Road.h"
#include "../RoadLine.h"
#include "../HeightData.h"
#include "../../TerrainGenerator.h"
#include "AffectorProceduralRule.h"

class TerrainGenerator;

class AffectorRoad : public ProceduralRule<'AROA'>, public AffectorProceduralRule {
	Road road;
	HeightData hdta;
	RoadLine line;

	float halfWidth;
	int familyID;

	int featheringType;
	float featheringAmount;
	int featheringShader;
	float featheringShaderDistance;

	// 0006 roads may store one height per control point and ramp between them. All others take the stored profile.
	bool hasFixedHeights;
	Vector<float> fixedHeights;

	void parseRoadData(engine::util::IffStream* iffStream, bool hasHeightList);
	void processFixedHeights(float x, float y, float& baseValue) const;
	void processStoredProfile(float x, float y, float& baseValue) const;

public:
	AffectorRoad() : halfWidth(0.f), familyID(0), featheringType(0), featheringAmount(0), featheringShader(0), featheringShaderDistance(0.5f),
		hasFixedHeights(false) {
		affectorType = HEIGHTROAD;
	}

	void process(float x, float y, float transformValue, float& baseValue, TerrainGenerator* terrainGenerator);

	void parseFromIffStream(engine::util::IffStream* iffStream);
	void parseFromIffStream(engine::util::IffStream* iffStream, Version<'0005'>);
	void parseFromIffStream(engine::util::IffStream* iffStream, Version<'0006'>);

	inline int getFamilyID() {
		return familyID;
	}

	bool isEnabled() {
		return informationHeader.isEnabled();
	}
};

#endif /* AFFECTORROAD_H_ */
