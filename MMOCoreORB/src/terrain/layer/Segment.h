/*
 * Segment.h
 *
 *  Created on: 31/01/2010
 *  Author: victor
 */

#ifndef SEGMENT_H_
#define SEGMENT_H_

#include "../TemplateVariable.h"

// The heights stored along one segment of a road's or river's centre line.
class Segment : public TemplateVariable<'SGMT'> {
	Vector<Vector3> profile;

public:
	void readObject(engine::util::IffStream* iffStream);

	bool getProfileHeight(float x, float y, float& height) const;
	bool getFirstHeight(float& height) const;
	bool getLastHeight(float& height) const;
};

#endif /* SEGMENT_H_ */
