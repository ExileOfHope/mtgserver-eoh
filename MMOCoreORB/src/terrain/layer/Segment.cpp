/*
 * Segment.cpp
*/

#include "Segment.h"

void Segment::readObject(engine::util::IffStream* iffStream) {
	iffStream->openChunk('SGMT');

	int count = iffStream->getDataSize() / 12;

	for (int i = 0; i < count; i++) {
		float x = iffStream->getFloat();
		float height = iffStream->getFloat();
		float y = iffStream->getFloat();

		profile.add(Vector3(x, y, height));
	}

	iffStream->closeChunk('SGMT');
}

// The game's lookup: along the segment's longer axis, held to the stored ends.
bool Segment::getProfileHeight(float x, float y, float& height) const {
	int last = profile.size() - 1;

	if (last < 0)
		return false;

	double deltaX = (double) profile.get(last).getX() - profile.get(0).getX();
	double deltaY = (double) profile.get(last).getY() - profile.get(0).getY();
	bool alongY = fabs(deltaY) > fabs(deltaX);
	bool falling = alongY ? deltaY < 0 : deltaX < 0;
	float wanted = alongY ? y : x;

	// From the end with the smaller coordinate.
	auto point = [&](int i) -> const Vector3& { return profile.get(falling ? last - i : i); };
	auto coordinate = [&](int i) { return alongY ? point(i).getY() : point(i).getX(); };

	int after = 0;

	while (after < last && coordinate(after) < wanted)
		++after;

	// The game interpolates between the end and itself here, which is 0 / 0.
	if (after == 0 || wanted >= coordinate(after)) {
		height = point(after).getZ();
		return true;
	}

	const Vector3& before = point(after - 1);
	double share = ((double) wanted - coordinate(after - 1)) / ((double) coordinate(after) - coordinate(after - 1));

	height = before.getZ() + share * ((double) point(after).getZ() - before.getZ());
	return true;
}

bool Segment::getFirstHeight(float& height) const {
	if (profile.size() == 0)
		return false;

	height = profile.get(0).getZ();
	return true;
}

bool Segment::getLastHeight(float& height) const {
	if (profile.size() == 0)
		return false;

	height = profile.get(profile.size() - 1).getZ();
	return true;
}
