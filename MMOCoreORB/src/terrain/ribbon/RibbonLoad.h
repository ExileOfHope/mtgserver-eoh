/*
 * RibbonLoad.h
 *
 * Builds the lava ribbon surface (ribbon_surface.h, shared with the client DLL) from the ribbon data file of a
 * terrain. Design: NGE Visual Conversion/LAVA_DAMAGE_DESIGN.md 6.2.
 */

#ifndef RIBBONLOAD_H_
#define RIBBONLOAD_H_

#include "system/lang.h"
#include "terrain/ribbon/ribbon_surface.h"

// False, leaving out empty, for no data, a file that does not parse, or a file for another terrain.
bool loadRibbonSurface(const uint8* data, size_t size, const String& terrainFile, RibbonSurface& out);

#endif /* RIBBONLOAD_H_ */
