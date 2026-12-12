/*
 * RoadLine.h
 *
 * The game's search for the point of a road's centre line nearest a position.
 */

#ifndef ROADLINE_H_
#define ROADLINE_H_

#include "system/util/Vector.h"

struct RoadLinePoint {
	float x, y;
	float distance;
	int index;		// the control point, or the segment that starts at it
	bool onSegment;
};

// The control points first, then the segments; an equal distance keeps the earlier one. False at halfWidth or beyond.
inline bool findNearestOnLine(const Vector<float>& pointsX, const Vector<float>& pointsY, float x, float y, float halfWidth, RoadLinePoint& nearest) {
	double nearestDistSq = (double) halfWidth * halfWidth;
	bool found = false;

	auto consider = [&](float px, float py, int index, bool onSegment) {
		double deltaX = (double) x - px;
		double deltaY = (double) y - py;
		double distSq = deltaX * deltaX + deltaY * deltaY;

		if (distSq >= nearestDistSq)
			return;

		nearestDistSq = distSq;
		nearest.x = px;
		nearest.y = py;
		nearest.index = index;
		nearest.onSegment = onSegment;
		found = true;
	};

	for (int i = 0; i < pointsX.size(); ++i)
		consider(pointsX.get(i), pointsY.get(i), i, false);

	for (int i = 0; i < pointsX.size() - 1; ++i) {
		float startX = pointsX.get(i), startY = pointsY.get(i);
		double deltaX = (double) pointsX.get(i + 1) - startX;
		double deltaY = (double) pointsY.get(i + 1) - startY;
		double lengthSq = deltaX * deltaX + deltaY * deltaY;

		if (lengthSq <= 0)
			continue;

		double along = (((double) x - startX) * deltaX + ((double) y - startY) * deltaY) / lengthSq;

		if (along >= 0 && along <= 1)
			consider(startX + deltaX * along, startY + deltaY * along, i, true);
	}

	if (found)
		nearest.distance = Math::sqrt(nearestDistSq);

	return found;
}

#endif /* ROADLINE_H_ */
