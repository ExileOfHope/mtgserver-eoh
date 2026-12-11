// Reader for mtg_ribbons_<planet>.bin, written by ribbons/build_ribbon_strips.py. Portable (no Windows code).
// Layout (little-endian): "MTGR" | u32 version=1 | str terrain | u32 strip_count; per strip: str shader_path |
// f32 shader_size | u32 vertex_count | vertex_count * 6 f32 (x, y, z, u, v, v) | u32 index_count | index_count * u16.
// str = u16 byte length + bytes.
#pragma once
#include <cstddef>
#include <cstdint>
#include <string>
#include <vector>

struct RibbonStrip {
    std::string shaderPath;
    float shaderSize = 0.0f;
    std::vector<float> vertices;     // 6 floats per vertex
    std::vector<uint16_t> indices;   // triangle list
};

enum class ParseError { None, Open, Magic, Version, Truncated, IndexRange };

ParseError parseRibbonFile(const uint8_t* data, size_t size, std::string& terrain, std::vector<RibbonStrip>& out);
const char* parseErrorName(ParseError e);

// Case-insensitive, with '\' treated as '/'. A null name never matches.
bool terrainMatches(const char* fileTerrain, const char* loadedTerrain);

// Where a terrain's ribbon data lives in the TREs: "terrain/mustafar.trn" -> "terrain/mtg_ribbons_mustafar.bin". The base
// name (after the last '/' or '\', before the last '.') is lower-cased; "" if it is empty or the name is null. Same
// rule as tree_path in ribbons/build_ribbon_strips.py.
std::string ribbonTreePath(const char* terrain);
