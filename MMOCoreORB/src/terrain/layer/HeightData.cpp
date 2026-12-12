/*
 * HeightData.cpp
*/

#include "HeightData.h"

void HeightData::parseFromIffStream(engine::util::IffStream* iffStream) {
	uint32 version = iffStream->getNextFormType();

	iffStream->openForm(version);

	switch (version) {
		case '0001':
			parseFromIffStream(iffStream, Version<'0001'>());
			break;
		default:
			System::out << "unknown Road version " << version << endl;
			break;
	}

	iffStream->closeForm(version);
}

void HeightData::parseFromIffStream(engine::util::IffStream* iffStream, Version<'0001'>) {
	int number = iffStream->getSubChunksNumber();

	for (int i = 0; i < number; i++) {
		Segment* sgmt = new Segment();
		sgmt->readObject(iffStream);

		segments.add(sgmt);
	}
}

bool HeightData::getHeight(const RoadLinePoint& point, float& height) const {
	if (!point.onSegment)
		return getControlPointHeight(point.index, height);

	return point.index < segments.size() && segments.get(point.index)->getProfileHeight(point.x, point.y, height);
}

bool HeightData::getControlPointHeight(int point, float& height) const {
	if (point > segments.size() || segments.size() == 0)
		return false;

	return point < segments.size() ? segments.get(point)->getFirstHeight(height) : segments.get(point - 1)->getLastHeight(height);
}
