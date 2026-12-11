/*
 * RibbonLoad.cpp
 */

#include "RibbonLoad.h"

bool loadRibbonSurface(const uint8* data, size_t size, const String& terrainFile, RibbonSurface& out) {
	out.build({});

	if (data == nullptr || size == 0)
		return false;

	std::string fileTerrain;
	std::vector<RibbonStrip> strips;

	if (parseRibbonFile(data, size, fileTerrain, strips) != ParseError::None)
		return false;

	if (!terrainMatches(fileTerrain.c_str(), terrainFile.toCharArray()))
		return false;

	out.build(strips);

	return !out.empty();
}
