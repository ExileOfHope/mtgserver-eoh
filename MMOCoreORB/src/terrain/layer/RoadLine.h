/*
 * RoadLine.h
 *
 * The centre line of a road or river, and the game's search for its point nearest a position.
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

class RoadLine {
	Vector<float> pointsX;
	Vector<float> pointsY;
	float minX, minY, maxX, maxY;

public:
	RoadLine() : minX(0), minY(0), maxX(0), maxY(0) {
	}

	void add(float x, float y) {
		bool first = pointsX.size() == 0;

		minX = first ? x : Math::min(minX, x);
		maxX = first ? x : Math::max(maxX, x);
		minY = first ? y : Math::min(minY, y);
		maxY = first ? y : Math::max(maxY, y);

		pointsX.add(x);
		pointsY.add(y);
	}

	int size() const {
		return pointsX.size();
	}

	float getX(int i) const {
		return pointsX.get(i);
	}

	float getY(int i) const {
		return pointsY.get(i);
	}

	bool isInBox(float x, float y, float margin) const {
		return x >= minX - margin && x <= maxX + margin && y >= minY - margin && y <= maxY + margin;
	}

	// The control points first, then the segments; an equal distance keeps the earlier one. False at halfWidth or beyond.
	bool findNearest(float x, float y, float halfWidth, RoadLinePoint& nearest) const {
		if (!isInBox(x, y, halfWidth))
			return false;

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

		for (int i = 0; i < size(); ++i)
			consider(getX(i), getY(i), i, false);

		for (int i = 0; i < size() - 1; ++i) {
			float startX = getX(i), startY = getY(i);
			double deltaX = (double) getX(i + 1) - startX;
			double deltaY = (double) getY(i + 1) - startY;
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

	// How far along the line from its start a point found by findNearest lies.
	float getDistanceAlong(const RoadLinePoint& point) const {
		double distance = 0;

		for (int i = 0; i < point.index; ++i)
			distance += hypot((double) getX(i + 1) - getX(i), (double) getY(i + 1) - getY(i));

		return distance + hypot((double) point.x - getX(point.index), (double) point.y - getY(point.index));
	}
};

#endif /* ROADLINE_H_ */
