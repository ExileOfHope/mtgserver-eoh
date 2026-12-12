/*
 * AffectorRoad.cpp
 *
 * Created on: 2/2/2024
 * Author: Hakry
 */

#include "AffectorRoad.h"
#include "../../ProceduralTerrainAppearance.h"
#include "../../TerrainGenerator.h"

#include "../ProceduralRule.h"
#include "AffectorProceduralRule.h"
#include "../Road.h"
#include "../HeightData.h"

// The layer amount must be above 0 and is otherwise not a factor.
void AffectorRoad::process(float x, float y, float transformValue, float& baseValue, TerrainGenerator* terrainGenerator) {
	if (transformValue <= 0)
		return;

	if (hasFixedHeights)
		processFixedHeights(x, y, baseValue);
	else
		processStoredProfile(x, y, baseValue);
}

void AffectorRoad::parseFromIffStream(engine::util::IffStream* iffStream) {
	uint32 version = iffStream->getNextFormType();

	iffStream->openForm(version);

	switch (version) {
		case '0005':
			parseFromIffStream(iffStream, Version<'0005'>());
			break;
		case '0006':
			parseFromIffStream(iffStream, Version<'0006'>());
			break;
		default:
			Logger::console.error() << "unknown AffectorRoad version 0x" << hex << version << endl;
			break;
	}

	iffStream->closeForm(version);
}

void AffectorRoad::parseFromIffStream(engine::util::IffStream* iffStream, Version<'0005'>) {
	parseRoadData(iffStream, false);
}

void AffectorRoad::parseFromIffStream(engine::util::IffStream* iffStream, Version<'0006'>) {
	parseRoadData(iffStream, true);
}

void AffectorRoad::parseRoadData(engine::util::IffStream* iffStream, bool hasHeightList) {
	informationHeader.readObject(iffStream);

	iffStream->openForm('DATA');

	uint32 type = iffStream->getNextFormType();

	switch (type) {
		case ('ROAD'):
			road.readObject(iffStream);
			break;
		case ('HDTA'):
			hdta.readObject(iffStream);
			break;
		default:
			Logger::console.error() << "Unknown type in AffectorRoad, expecting ROAD or HDTA!\n";
			break;
	}

	iffStream->openChunk('DATA');

	int coordinateCount = iffStream->getInt();

	for (int i = 0; i < coordinateCount; i++) {
		float x = iffStream->getFloat();
		float y = iffStream->getFloat();

		line.add(x, y);
	}

	if (hasHeightList) {
		int heightCount = iffStream->getInt();

		for (int i = 0; i < heightCount; ++i)
			fixedHeights.add(iffStream->getFloat());
	}

	halfWidth = iffStream->getFloat() * 0.5f;
	familyID = iffStream->getInt();
	featheringType = iffStream->getInt();
	featheringAmount = Math::clamp(0.f, iffStream->getFloat(), 1.f);
	featheringShader = iffStream->getInt();
	featheringShaderDistance = Math::clamp(0.f, iffStream->getFloat(), 1.f);

	if (hasHeightList)
		hasFixedHeights = iffStream->getInt() != 0 && fixedHeights.size() == coordinateCount && coordinateCount > 1;

	iffStream->closeChunk('DATA');

	iffStream->closeForm('DATA');
}

// NGE's rule for a road with fixed heights.
void AffectorRoad::processFixedHeights(float x, float y, float& baseValue) const {
	if (halfWidth <= 0 || !line.isInBox(x, y, halfWidth))
		return;

	float nearestDistSq = FLT_MAX;
	float roadHeight = 0;

	for (int i = 0; i < line.size() - 1; ++i) {
		float x0 = line.getX(i), y0 = line.getY(i);
		float dx = line.getX(i + 1) - x0, dy = line.getY(i + 1) - y0;
		float lengthSq = dx * dx + dy * dy;

		float t = lengthSq > 0 ? Math::clamp(0.f, ((x - x0) * dx + (y - y0) * dy) / lengthSq, 1.f) : 0.f;

		float px = x0 + t * dx - x;
		float py = y0 + t * dy - y;
		float distSq = px * px + py * py;

		if (distSq < nearestDistSq) {
			nearestDistSq = distSq;
			roadHeight = fixedHeights.get(i) + t * (fixedHeights.get(i + 1) - fixedHeights.get(i));
		}
	}

	float distance = Math::sqrt(nearestDistSq);

	if (distance > halfWidth)
		return;

	// Full road height inside the unfeathered core, then blend out towards the edge.
	float innerHalfWidth = halfWidth * (1.f - featheringAmount);
	float weight = 1.f;

	if (distance > innerHalfWidth)
		weight = ProceduralTerrainAppearance::calculateFeathering((halfWidth - distance) / (halfWidth - innerHalfWidth), featheringType);

	baseValue += (roadHeight - baseValue) * weight;
}

// The game's rule for a road without fixed heights. In the edge band the ground's share is the distance from the centre
// line over half the width, so it does not start at 0: the height steps at the core's edge, in the game too.
void AffectorRoad::processStoredProfile(float x, float y, float& baseValue) const {
	RoadLinePoint nearest;
	float roadHeight = 0;

	if (!line.findNearest(x, y, halfWidth, nearest) || !hdta.getHeight(nearest, roadHeight))
		return;

	if (nearest.distance > (1.f - featheringAmount) * halfWidth)
		baseValue = roadHeight + (baseValue - roadHeight) * (nearest.distance / halfWidth);
	else
		baseValue = roadHeight;
}
