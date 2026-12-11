/*
 * TerrainMaps.h
 *
 *  Created on: 01/02/2010
 *      Author: victor
 */

#ifndef TERRAINMAPS_H_
#define TERRAINMAPS_H_

#include "TemplateVariable.h"
#include "TerrainMap.h"

class TerrainMaps : public IffTemplateVariable {
	float var1;
	float var2;
	int var3;
	int var4;

	TerrainMap<'WMAP'> waterMap;
	TerrainMap<'SMAP'> seedMap;
public:
	void readObject(engine::util::IffStream* iffStream) {
		parseFromIffStream(iffStream);
	}

	void parseFromIffStream(engine::util::IffStream* iffStream) {
		uint32 version = iffStream->getNextFormType();

		iffStream->openForm(version);

		switch (version) {
		case '0000':
			break; // valid version, no maps inside, so no parsing
		case '0001':
			parseFromIffStream(iffStream, Version<'0001'>());
			break;
		default:
			System::out << "unknown MAPS version " << String::valueOf(version);
			break;
		}

		iffStream->closeForm(version);
	}

	void parseFromIffStream(engine::util::IffStream* iffStream, Version<'0001'>) {
		iffStream->openChunk('DATA');

		// Read only what the chunk holds: most terrains have 16 bytes, otoh_gunga.trn has 12.
		int size = iffStream->getDataSize();

		var1 = size >= 4 ? iffStream->getFloat() : 0;
		var2 = size >= 8 ? iffStream->getFloat() : 0;
		var3 = size >= 12 ? iffStream->getInt() : 0;
		var4 = size >= 16 ? iffStream->getInt() : 0;

		iffStream->closeChunk('DATA');

		waterMap.readObject(iffStream);
		seedMap.readObject(iffStream);
	}
};


#endif /* TERRAINMAPS_H_ */
