/*
 * FIlterBIT.h
 *
 *  Created on: 01/02/2010
 *      Author: victor
 */

#ifndef FILTERBITMAP_H_
#define FILTERBITMAP_H_


#include "../ProceduralRule.h"

#include "FilterProceduralRule.h"

class TargaBitmap;

class FilterBitmap : public FilterProceduralRule {
	int bitmapId;
	//int featharingType;
	//float featheringAmount;
	float min;
	float max;
	float gain;

	TargaBitmap* map;

public:
	FilterBitmap() : FilterProceduralRule(5, 'FBIT'), bitmapId(0), min(0), max(0), gain(0), map(nullptr) { //magic numbers from the client
	}

	void parseFromIffStream(engine::util::IffStream* iffStream) {
		uint32 version = iffStream->getNextFormType();

		iffStream->openForm(version);

		switch (version) {
		case '0000':
			parseFromIffStream(iffStream, Version<'0000'>());
			break;
		case '0001':
			parseFromIffStream(iffStream, Version<'0001'>());
			break;
		default:
			System::out << "unknown FilterBIT version 0x" << hex << version << endl;
			break;
		}

		iffStream->closeForm(version);
	}

	void parseFromIffStream(engine::util::IffStream* iffStream, Version<'0001'>) {
		parseParameters(iffStream, true);
	}

	void parseFromIffStream(engine::util::IffStream* iffStream, Version<'0000'>) {
		parseParameters(iffStream, false);
	}

	// 0001 appends a gain after the maximum. How NGE applies it is not decoded (every one on Mustafar is 0), so it
	// is kept but not applied, and a non-zero gain is logged as unsupported.
	void parseParameters(engine::util::IffStream* iffStream, bool hasGain) {
		informationHeader.readObject(iffStream);

		iffStream->openForm('DATA');

		iffStream->openChunk('PARM');

		//5 vars
		bitmapId = iffStream->getInt();
		featheringType = iffStream->getInt();
		featheringAmount = iffStream->getFloat();
		min = iffStream->getFloat();
		max = iffStream->getFloat();

		if (hasGain)
			gain = iffStream->getFloat();

		if (gain != 0.f)
			System::out << "FilterBitmap " << informationHeader.getDescription() << ": gain " << gain << " is not supported and is ignored" << endl;

		iffStream->closeChunk('PARM');

		iffStream->closeForm('DATA');
	}

	float process(float x, float y, float transformValue, float& baseValue, TerrainGenerator* terrainGenerator, FilterRectangle* rect);

	float getGain() const {
		return gain;
	}
};


#endif /* FILTERBIT_H_ */
