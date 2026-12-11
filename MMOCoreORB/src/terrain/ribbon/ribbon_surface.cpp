#include "ribbon_surface.h"

#include <algorithm>
#include <cmath>

namespace {
constexpr float kMinPlanArea = 1e-6f;   // m^2: below this a triangle is a cliff face
constexpr float kEdgeTolerance = 1e-5f; // barycentric weight still counted as inside
}  // namespace

void RibbonSurface::build(const std::vector<RibbonStrip>& strips, float cellSize) {
    triangles_.clear();
    cells_.clear();
    columns_ = rows_ = 0;
    cellSize_ = cellSize > 0.0f ? cellSize : 32.0f;

    float maxX = 0.0f, maxZ = 0.0f;
    for (const RibbonStrip& strip : strips) {
        const size_t vertexCount = strip.vertices.size() / 6;
        for (size_t i = 0; i + 2 < strip.indices.size(); i += 3) {
            Triangle t;
            bool valid = true;
            for (int k = 0; k < 3; ++k) {
                const size_t v = strip.indices[i + k];
                if (v >= vertexCount) {
                    valid = false;
                    break;
                }
                t.x[k] = strip.vertices[v * 6];
                t.y[k] = strip.vertices[v * 6 + 1];
                t.z[k] = strip.vertices[v * 6 + 2];
            }
            if (!valid) continue;
            const float twiceArea = (t.x[1] - t.x[0]) * (t.z[2] - t.z[0]) - (t.x[2] - t.x[0]) * (t.z[1] - t.z[0]);
            if (std::fabs(twiceArea) * 0.5f < kMinPlanArea) continue;
            for (int k = 0; k < 3; ++k) {
                if (triangles_.empty() && k == 0) {
                    minX_ = maxX = t.x[0];
                    minZ_ = maxZ = t.z[0];
                }
                minX_ = std::min(minX_, t.x[k]);
                maxX = std::max(maxX, t.x[k]);
                minZ_ = std::min(minZ_, t.z[k]);
                maxZ = std::max(maxZ, t.z[k]);
            }
            triangles_.push_back(t);
        }
    }
    if (triangles_.empty()) return;

    columns_ = static_cast<int>(std::floor((maxX - minX_) / cellSize_)) + 1;
    rows_ = static_cast<int>(std::floor((maxZ - minZ_) / cellSize_)) + 1;
    cells_.assign(static_cast<size_t>(columns_) * rows_, {});
    for (uint32_t i = 0; i < triangles_.size(); ++i) {
        const Triangle& t = triangles_[i];
        int c0, r0, c1, r1;
        cellOf(std::min({t.x[0], t.x[1], t.x[2]}), std::min({t.z[0], t.z[1], t.z[2]}), c0, r0);
        cellOf(std::max({t.x[0], t.x[1], t.x[2]}), std::max({t.z[0], t.z[1], t.z[2]}), c1, r1);
        for (int r = r0; r <= r1; ++r) {
            for (int c = c0; c <= c1; ++c) {
                cells_[static_cast<size_t>(r) * columns_ + c].push_back(i);
            }
        }
    }
}

bool RibbonSurface::cellOf(float x, float z, int& column, int& row) const {
    const float fc = std::floor((x - minX_) / cellSize_);
    const float fr = std::floor((z - minZ_) / cellSize_);
    const bool inside = fc >= 0.0f && fr >= 0.0f && fc < columns_ && fr < rows_;
    // Clamp in float first, so a far-away point cannot overflow the int conversion. (C++14: no std::clamp.)
    column = static_cast<int>(std::min(std::max(fc, 0.0f), static_cast<float>(columns_ - 1)));
    row = static_cast<int>(std::min(std::max(fr, 0.0f), static_cast<float>(rows_ - 1)));
    return inside;
}

bool RibbonSurface::surfaceAt(float x, float z, float& height) const {
    if (triangles_.empty() || !std::isfinite(x) || !std::isfinite(z)) return false;
    int column, row;
    if (!cellOf(x, z, column, row)) return false;

    bool found = false;
    for (uint32_t i : cells_[static_cast<size_t>(row) * columns_ + column]) {
        const Triangle& t = triangles_[i];
        const float d = (t.x[1] - t.x[0]) * (t.z[2] - t.z[0]) - (t.x[2] - t.x[0]) * (t.z[1] - t.z[0]);
        const float w1 = ((x - t.x[0]) * (t.z[2] - t.z[0]) - (t.x[2] - t.x[0]) * (z - t.z[0])) / d;
        const float w2 = ((t.x[1] - t.x[0]) * (z - t.z[0]) - (x - t.x[0]) * (t.z[1] - t.z[0])) / d;
        const float w0 = 1.0f - w1 - w2;
        if (w0 < -kEdgeTolerance || w1 < -kEdgeTolerance || w2 < -kEdgeTolerance) continue;
        const float h = w0 * t.y[0] + w1 * t.y[1] + w2 * t.y[2];
        if (!found || h > height) height = h;
        found = true;
    }
    return found;
}

float ribbonFloor(float ground, bool onRibbon, float surface) {
    return onRibbon ? std::max(ground, surface - kRibbonWadeDepth) : ground;
}
