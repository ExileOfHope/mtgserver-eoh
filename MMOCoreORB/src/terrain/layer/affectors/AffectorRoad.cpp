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
#include "../RoadLine.h"

void AffectorRoad::process(float x, float y, float transformValue, float& baseValue, TerrainGenerator* terrainGenerator) {
#ifdef DEBUG_AFFECTOR_ROAD
	StringBuffer msg;
	msg << "process function called for location X: " << x << " Y: " << y << " transformValue: " << transformValue << " baseValue: " << baseValue << endl;
#endif

	if (hasFixedHeights) {
		processFixedHeights(x, y, transformValue, baseValue);
		return;
	}

	if (usesStoredProfile) {
		processStoredProfile(x, y, transformValue, baseValue);
		return;
	}

	// not a height type
	if (type != 'HDTA' || transformValue == 0)
		return;

	float deltaX = x - startPoint.getX();
	float deltaY = y - startPoint.getY();

	float thisDistSq = (deltaX * deltaX + deltaY * deltaY);

	if (thisDistSq > OUT_OF_RANGE * OUT_OF_RANGE)
		return;

	/*	Process the RoadData
		1. Check if the coordinate falls in one of the roads using the rectangles vector
		2. Find nearest segment to passed point from PTA and set it to Z coordinate
	*/

	bool onRoadway = false;
	Vector3 roadStart;
	Vector3 roadCenter;
	float direction = 0.f;

	for (int i = 0; i < rectangles.size(); ++i) {
		RoadRectangle* rect = rectangles.get(i);

#ifdef DEBUG_AFFECTOR_ROAD
		msg << "Checking Rectangle #" << i << " LL X: " << rect->getLowerLeftX() << " LL Y: " << rect->getLowerLeftY() << " UR X: " << rect->getUpperRightX() << " UR Y: " << rect->getUpperRightY() << endl;
#endif

		if (rect == nullptr || !rect->containsPoint(x, y))
			continue;

		// Found the road point is in
		onRoadway = true;
		roadStart.setX(rect->getRoadStartX());
		roadStart.setY(rect->getRoadStartY());

		roadCenter.setX(rect->getRoadCenterX());
		roadCenter.setY(rect->getRoadCenterY());
		direction = rect->getDirection();

		break;
	}

	// Point is not within one of the roads rectangles
	if (!onRoadway) {
#ifdef DEBUG_AFFECTOR_ROAD
		msg << "Point is not located on a roadway." << endl;
		sendDebugMessage(msg.toString());
#endif
		return;
	}

#ifdef DEBUG_AFFECTOR_ROAD
	msg << "Point is within bounds of roadway -- Road Start - X: " << roadStart.getX() << " Y: " << roadStart.getY() << endl;
#endif

	hdta.findNearestHeight(baseValue, Vector3(x, y, baseValue), roadStart, roadCenter, direction);

#ifdef DEBUG_AFFECTOR_ROAD
	msg << "Height Coordinate Result: " << baseValue << endl;
	sendDebugMessage(msg.toString());
#endif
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

	type = iffStream->getNextFormType();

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

	coordinateCount = iffStream->getInt();

#ifdef DEBUG_AFFECTOR_ROAD
	StringBuffer msg;
#endif

	for (int i = 0; i < coordinateCount; i++) {
		if (i == 0) {
			startPoint.x = iffStream->getFloat();
			startPoint.y = iffStream->getFloat();

#ifdef DEBUG_AFFECTOR_ROAD
			msg << "Loading Road Start Position - X: " << startPoint.x << " Y: " << startPoint.y << endl;
#endif
		} else if (i == coordinateCount - 1) {
			endPoint.x = iffStream->getFloat();
			endPoint.y = iffStream->getFloat();

#ifdef DEBUG_AFFECTOR_ROAD
			msg << "Loading Road End Position - X: " << endPoint.x  << " Y: " << endPoint.y << endl;
#endif
		} else {
			Point2D* pos = new Point2D();
			pos->x = iffStream->getFloat();
			pos->y = iffStream->getFloat();

#ifdef DEBUG_AFFECTOR_ROAD
			msg << "Loading Road Mid-Position - X: " << pos->x << " Y: " << pos->y << endl;
#endif
			midPositions.add(pos);
		}
	}

	if (hasHeightList) {
		int heightCount = iffStream->getInt();

		for (int i = 0; i < heightCount; ++i)
			fixedHeights.add(iffStream->getFloat());
	}

	float rawWidth = iffStream->getFloat();
	fixedHalfWidth = rawWidth * 0.5f;
	width = rawWidth * 0.7f;
	familyID = iffStream->getInt();
	featheringType = iffStream->getInt();
	featheringAmount = Math::clamp(0.f, iffStream->getFloat(), 1.f);
	featheringShader = iffStream->getInt();
	featheringShaderDistance = Math::clamp(0.f, iffStream->getFloat(), 1.f);

	if (hasHeightList) {
		hasFixedHeights = iffStream->getInt() != 0 && fixedHeights.size() == coordinateCount && coordinateCount > 1;
		usesStoredProfile = !hasFixedHeights && coordinateCount > 1;
	}

#ifdef DEBUG_AFFECTOR_ROAD
	sendDebugMessage(msg.toString());
#endif

	iffStream->closeChunk('DATA');

	iffStream->closeForm('DATA');

	if (hasFixedHeights || usesStoredProfile) {
		pointsX.add(startPoint.x);
		pointsY.add(startPoint.y);

		for (int i = 0; i < midPositions.size(); ++i) {
			pointsX.add(midPositions.get(i)->x);
			pointsY.add(midPositions.get(i)->y);
		}

		pointsX.add(endPoint.x);
		pointsY.add(endPoint.y);

		minX = maxX = pointsX.get(0);
		minY = maxY = pointsY.get(0);

		for (int i = 1; i < pointsX.size(); ++i) {
			minX = Math::min(minX, pointsX.get(i));
			maxX = Math::max(maxX, pointsX.get(i));
			minY = Math::min(minY, pointsY.get(i));
			maxY = Math::max(maxY, pointsY.get(i));
		}

		return;
	}

	// Generate rectangles for roadways
	generateRectangles();
}

// NGE's rule for a road with fixed heights: the layer amount must be above 0 and is otherwise not a factor.
void AffectorRoad::processFixedHeights(float x, float y, float transformValue, float& baseValue) const {
	if (transformValue <= 0 || fixedHalfWidth <= 0)
		return;

	if (x < minX - fixedHalfWidth || x > maxX + fixedHalfWidth || y < minY - fixedHalfWidth || y > maxY + fixedHalfWidth)
		return;

	float nearestDistSq = FLT_MAX;
	float roadHeight = 0;

	for (int i = 0; i < pointsX.size() - 1; ++i) {
		float x0 = pointsX.get(i), y0 = pointsY.get(i);
		float dx = pointsX.get(i + 1) - x0, dy = pointsY.get(i + 1) - y0;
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

	if (distance > fixedHalfWidth)
		return;

	// Full road height inside the unfeathered core, then blend out towards the edge.
	float innerHalfWidth = fixedHalfWidth * (1.f - featheringAmount);
	float weight = 1.f;

	if (distance > innerHalfWidth)
		weight = ProceduralTerrainAppearance::calculateFeathering((fixedHalfWidth - distance) / (fixedHalfWidth - innerHalfWidth), featheringType);

	baseValue += (roadHeight - baseValue) * weight;
}

// The game's rule for a road without fixed heights. In the edge band the ground's share is the distance from the centre
// line over half the width, so it does not start at 0: the height steps at the core's edge, in the game too.
void AffectorRoad::processStoredProfile(float x, float y, float transformValue, float& baseValue) const {
	if (transformValue <= 0)
		return;

	if (x < minX - fixedHalfWidth || x > maxX + fixedHalfWidth || y < minY - fixedHalfWidth || y > maxY + fixedHalfWidth)
		return;

	RoadLinePoint nearest;
	float roadHeight = 0;

	if (!findNearestOnLine(pointsX, pointsY, x, y, fixedHalfWidth, nearest))
		return;

	if (!(nearest.onSegment ? hdta.getProfileHeight(nearest.index, nearest.x, nearest.y, roadHeight) : hdta.getControlPointHeight(nearest.index, roadHeight)))
		return;

	if (nearest.distance > (1.f - featheringAmount) * fixedHalfWidth)
		baseValue = roadHeight + (baseValue - roadHeight) * (nearest.distance / fixedHalfWidth);
	else
		baseValue = roadHeight;
}

void AffectorRoad::generateRectangles() {
#ifdef DEBUG_AFFECTOR_ROAD
	StringBuffer msg;
	msg << "generateRectangles called - midPositions Size: " << midPositions.size();
	sendDebugMessage(msg.toString());
#endif

	// There are no mid points, generate rectangle only based off of start and end point
	if (midPositions.size() == 0) {
		addNewRectangle(startPoint.x, startPoint.y, endPoint.x, endPoint.y);
		return;
	}

	Point2D point1(startPoint.x, startPoint.y);

	for (int i = 0; i < midPositions.size(); i++) {
		Point2D* position = midPositions.get(i);

		if (position == nullptr)
			continue;

		addNewRectangle(point1.x, point1.y, position->getX(), position->getY());

		point1.x = position->getX();
		point1.y = position->getY();
	}

	// Add final rectangle
	addNewRectangle(point1.x, point1.y, endPoint.x, endPoint.y);
}

void AffectorRoad::addNewRectangle(float x1, float y1, float x2, float y2) {
	float widthHalf = width / 2.0f;

	float deltaX = x1 - x2;
	float deltaY = y1 - y2;
	float directionAngle = atan2(deltaY, deltaX);

	directionAngle = M_PI / 2 - directionAngle;

	if (directionAngle < 0) {
		float a = M_PI + directionAngle;
		directionAngle = M_PI + a;
	}

	float xLowerLeft = x2 + (-widthHalf * Math::cos(directionAngle) + (0.f * Math::sin(directionAngle)));
	float yLowerLeft = y2 + (widthHalf * Math::sin(directionAngle) + (0.f * Math::cos(directionAngle)));

	float xUppperRight = x1 + (widthHalf * Math::cos(directionAngle) + (0.f * Math::sin(directionAngle)));
	float yUppperRight = y1 + (-widthHalf * Math::sin(directionAngle) + (0.f * Math::cos(directionAngle)));

	RoadRectangle* rect = new RoadRectangle(xLowerLeft, yLowerLeft, xUppperRight, yUppperRight, x1, y1, width, directionAngle);

	rectangles.add(rect);

#ifdef DEBUG_AFFECTOR_ROAD
	StringBuffer msg;
	msg << "New Rectangle Road Added - UpperRight X: " << xUppperRight << " UpperRightY: " << yUppperRight << " LowerLeft X: " << xLowerLeft << " LowerLeft Y: " << yLowerLeft  << " directionAngle: " << directionAngle << endl;
	sendDebugMessage(msg.toString());
#endif
}

void AffectorRoad::sendDebugMessage(String message) {
	StringBuffer msg;

	msg << "AffectorRoad - Type: ";

	if (type == 'ROAD')
		msg << "ROAD";
	else if (type == 'HDTA')
		msg << "HDTA";
	else
		msg << "UNKNOWN";

	msg << " - coordinateCount: " << coordinateCount << " width: " << width << " familyID: " << familyID << " featheringType: " << featheringType << " featheringAmount: " << featheringAmount << " featheringShader: " << featheringShader << " featheringShaderDistance: " << featheringShaderDistance << endl;

	Logger::console.info(true) << msg << message;
}