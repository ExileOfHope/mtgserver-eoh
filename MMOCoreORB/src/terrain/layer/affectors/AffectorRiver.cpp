/*
 * AffectorRiver.cpp
 */

#include "AffectorRiver.h"
#include "../../MapFractal.h"

AffectorRiver::AffectorRiver() : halfWidth(0), bankFamilyID(0), bottomFamilyID(0), featheringType(0), featheringAmount(0), trenchDepth(0),
	velocity(0), hasLocalWaterTable(0), waterDepth(0), waterWidth(0), waterShaderSize(0), widthNoise(new MapFractal()) {
	affectorType = HEIGHTRIVER;

	// The game's fixed settings; the terrain file holds none. The game divides the three octaves by the total of its
	// default two, and setAmplitude takes that total: it must come before setOctaves.
	widthNoise->setXFreq(0.01f);
	widthNoise->setGainType(1);
	widthNoise->setGainValue(0.9f);
	widthNoise->setOctavesParam(4);
	widthNoise->setAmplitude(0.5f);
	widthNoise->setOctaves(3);
}

AffectorRiver::~AffectorRiver() {
	delete widthNoise;
}

// The game's rule: a flat bed below the stored profile, then a bank that rises to the ground with the square of the
// distance. As on roads the bank does not start at the bed, so the height steps at the bed's edge, in the game too.
void AffectorRiver::process(float x, float y, float transformValue, float& baseValue, TerrainGenerator* terrainGenerator) {
	if (transformValue <= 0)
		return;

	RoadLinePoint nearest;
	float bed = 0;

	if (!line.findNearest(x, y, halfWidth, nearest) || !hdta.getHeight(nearest, bed))
		return;

	bed -= trenchDepth;

	float reach = widthNoise->getNoise(line.getDistanceAlong(nearest)) * halfWidth;

	if (nearest.distance <= (1.f - featheringAmount) * reach) {
		baseValue = bed;
	} else if (nearest.distance <= reach) {
		float share = nearest.distance / reach;
		baseValue = bed + (baseValue - bed) * share * share;
	}
}

void AffectorRiver::parseFromIffStream(engine::util::IffStream* iffStream) {
	uint32 version = iffStream->getNextFormType();

	iffStream->openForm(version);

	switch (version) {
	case '0005':
		parseFromIffStream(iffStream, Version<'0005'>());
		break;
	default:
		System::out << "unknown AffectorRiver version 0x" << hex << version << endl;
		break;
	}

	iffStream->closeForm(version);
}

void AffectorRiver::parseFromIffStream(engine::util::IffStream* iffStream, Version<'0005'>) {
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
		System::out << "Unknown type in AffectorRiver, expecting ROAD or HDTA!\n";
		break;
	}

	iffStream->openChunk('DATA');

	int pointCount = iffStream->getInt();

	for (int i = 0; i < pointCount; i++) {
		float x = iffStream->getFloat();
		float y = iffStream->getFloat();

		line.add(x, y);
	}

	halfWidth = iffStream->getFloat() * 0.5f;
	bankFamilyID = iffStream->getInt();
	bottomFamilyID = iffStream->getInt();
	featheringType = iffStream->getInt();
	featheringAmount = Math::clamp(0.f, iffStream->getFloat(), 1.f);
	trenchDepth = iffStream->getFloat();
	velocity = iffStream->getFloat();
	hasLocalWaterTable = iffStream->getInt();
	waterDepth = iffStream->getFloat();
	waterWidth = iffStream->getFloat();
	waterShaderSize = iffStream->getFloat();

	iffStream->getString(waterShader);

	iffStream->closeChunk('DATA');

	iffStream->closeForm('DATA');
}
