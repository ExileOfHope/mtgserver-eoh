// The lava surface of the ribbon strips and pools at a ground point. Portable (std only): the DLL and Core3
// (MMOCoreORB/src/terrain/ribbon/, a byte-identical copy) share it, so client and server agree.
// Design: LAVA_DAMAGE_DESIGN.md 6.2 and 6.3. Strip vertices are (x, height, z); Core3's ground plane (x, y) has y = z.
#pragma once
#include <cstdint>
#include <vector>

#include "ribbon_file.h"

// Characters wade this far under the lava surface on a ribbon or pool.
constexpr float kRibbonWadeDepth = 0.5f;
// A creature up to this far above a lava surface is in the lava.
constexpr float kLavaContactTolerance = 0.1f;

class RibbonSurface {
public:
    // Index every triangle of the strips. Triangles with no area in plan (cliff faces) are left out.
    void build(const std::vector<RibbonStrip>& strips, float cellSize = 32.0f);
    bool empty() const { return triangles_.empty(); }
    // Highest triangle whose plan (x, z) contains the point, with its height interpolated. Edges count as inside.
    bool surfaceAt(float x, float z, float& height) const;

private:
    struct Triangle {
        float x[3], y[3], z[3];
    };
    bool cellOf(float x, float z, int& column, int& row) const;

    std::vector<Triangle> triangles_;
    std::vector<std::vector<uint32_t>> cells_;
    float minX_ = 0.0f, minZ_ = 0.0f, cellSize_ = 32.0f;
    int columns_ = 0, rows_ = 0;
};

// The ground height with the wading floor: max(ground, surface - kRibbonWadeDepth) on a ribbon, else ground.
float ribbonFloor(float ground, bool onRibbon, float surface);
