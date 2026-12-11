#include "ribbon_file.h"

#include <cstring>

namespace {

// Bounds-checked little-endian reader. Any read past the end sets `failed` and returns zero.
struct Reader {
    const uint8_t* data;
    size_t size;
    size_t pos = 0;
    bool failed = false;

    bool take(void* dst, size_t n) {
        if (failed || n > size - pos) {
            failed = true;
            return false;
        }
        std::memcpy(dst, data + pos, n);
        pos += n;
        return true;
    }
    uint16_t u16() {
        uint8_t b[2] = {0, 0};
        take(b, 2);
        return static_cast<uint16_t>(b[0] | b[1] << 8);
    }
    uint32_t u32() {
        uint8_t b[4] = {0, 0, 0, 0};
        take(b, 4);
        return static_cast<uint32_t>(b[0]) | static_cast<uint32_t>(b[1]) << 8 | static_cast<uint32_t>(b[2]) << 16 |
               static_cast<uint32_t>(b[3]) << 24;
    }
    float f32() {
        uint32_t bits = u32();
        float f;
        std::memcpy(&f, &bits, 4);
        return f;
    }
    std::string str() {
        uint16_t n = u16();
        std::string s;
        if (!failed && n <= size - pos) {
            s.assign(reinterpret_cast<const char*>(data + pos), n);
            pos += n;
        } else {
            failed = true;
        }
        return s;
    }
};

char normalise(char c) {
    if (c == '\\') return '/';
    if (c >= 'A' && c <= 'Z') return static_cast<char>(c - 'A' + 'a');
    return c;
}

}  // namespace

ParseError parseRibbonFile(const uint8_t* data, size_t size, std::string& terrain, std::vector<RibbonStrip>& out) {
    out.clear();
    terrain.clear();
    Reader r{data, size};
    char magic[4];
    if (!r.take(magic, 4)) return ParseError::Truncated;
    if (std::memcmp(magic, "MTGR", 4) != 0) return ParseError::Magic;
    uint32_t version = r.u32();
    if (r.failed) return ParseError::Truncated;
    if (version != 1) return ParseError::Version;
    terrain = r.str();
    uint32_t count = r.u32();
    if (r.failed) return ParseError::Truncated;
    for (uint32_t s = 0; s < count; ++s) {
        RibbonStrip strip;
        strip.shaderPath = r.str();
        strip.shaderSize = r.f32();
        uint32_t nv = r.u32();
        if (r.failed || nv > (size - r.pos) / 24) return ParseError::Truncated;
        strip.vertices.resize(static_cast<size_t>(nv) * 6);
        for (float& f : strip.vertices) f = r.f32();
        uint32_t ni = r.u32();
        if (r.failed || ni > (size - r.pos) / 2) return ParseError::Truncated;
        strip.indices.resize(ni);
        for (uint16_t& i : strip.indices) {
            i = r.u16();
            if (i >= nv) return ParseError::IndexRange;
        }
        if (r.failed) return ParseError::Truncated;
        out.push_back(std::move(strip));
    }
    if (r.pos != size) return ParseError::Truncated;  // trailing bytes: the file is not what the generator wrote
    return ParseError::None;
}

const char* parseErrorName(ParseError e) {
    switch (e) {
        case ParseError::None: return "none";
        case ParseError::Open: return "cannot open";
        case ParseError::Magic: return "bad magic";
        case ParseError::Version: return "unsupported version";
        case ParseError::Truncated: return "truncated or trailing data";
        case ParseError::IndexRange: return "index out of range";
    }
    return "unknown";
}

bool terrainMatches(const char* fileTerrain, const char* loadedTerrain) {
    if (!fileTerrain || !loadedTerrain) return false;
    for (;; ++fileTerrain, ++loadedTerrain) {
        if (normalise(*fileTerrain) != normalise(*loadedTerrain)) return false;
        if (*fileTerrain == '\0') return true;
    }
}

std::string ribbonTreePath(const char* terrain) {
    if (!terrain) return std::string();
    std::string base;
    for (const char* p = terrain; *p; ++p) {
        const char ch = normalise(*p);
        if (ch == '/')
            base.clear();
        else
            base += ch;
    }
    const size_t dot = base.rfind('.');
    if (dot != std::string::npos) base.erase(dot);
    if (base.empty()) return std::string();
    return "terrain/mtg_ribbons_" + base + ".bin";
}
