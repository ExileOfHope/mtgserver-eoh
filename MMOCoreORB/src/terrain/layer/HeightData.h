/*
 *  HeightData.h
 *
 *  Created on: 31/01/2010
 *  Author: victor
 */

#ifndef HEIGHTDATA_H_
#define HEIGHTDATA_H_

#include "../TemplateVariable.h"
#include "RoadLine.h"
#include "Segment.h"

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

	// The stored height at a point of the centre line. False if there is none.
	bool getHeight(const RoadLinePoint& point, float& height) const;

private:
	// The first height of the segment the control point starts, or the last of the last segment.
	bool getControlPointHeight(int point, float& height) const;
};

#endif /* HEIGHTDATA_H_ */
