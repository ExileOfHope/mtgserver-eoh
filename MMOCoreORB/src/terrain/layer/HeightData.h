/*
 *  HeightData.h
 *
 *  Created on: 31/01/2010
 *  Author: victor
 */

#ifndef HEIGHTDATA_H_
#define HEIGHTDATA_H_

#include "../TemplateVariable.h"
#include "Segment.h"

// #define DEBUG_AFFECTOR_ROAD

class HeightData : public TemplateVariable<'HDTA'> {
	Vector<Segment*> segments;

public:
	HeightData() : IffTemplateVariable() {
	}

	~HeightData() {
		for (int i = 0; i < segments.size(); ++i)
			delete segments.get(i);

		segments.removeAll();
	}

	void parseFromIffStream(engine::util::IffStream* iffStream);
	void parseFromIffStream(engine::util::IffStream* iffStream, Version<'0001'>);
	void findNearestHeight(float& baseValue, Vector3 worldPosition, Vector3 roadStart, Vector3 roadCenter, float direction);

	// The stored height at a point of this segment's centre line. False if there is none.
	bool getProfileHeight(int segment, float x, float y, float& height) const;
	// The stored height at a control point: the first of the segment it starts, or the last of the last segment.
	bool getControlPointHeight(int point, float& height) const;
};

#endif /* HEIGHTDATA_H_ */
