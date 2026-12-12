// NGE's lava rule: a creature in lava never swims. Portable (standard C++14 only): the client and Core3
// (MMOCoreORB/src/terrain/ribbon/) keep byte-identical copies of this file and of ribbon_surface.h/.cpp, so both put a
// creature at the same height.
#pragma once

// NGE's water type for lava: lava lakes, ribbons and their pools. 0 is water.
constexpr int kLavaWaterType = 1;
// Lava holds a creature's feet this share of its swim height under the surface.
constexpr float kLavaWadeFraction = 0.2f;

// Where a creature's feet are in lava: kLavaWadeFraction of its swim height under the surface, or on the floor where
// that is higher. The floor is the ground or a solid object's floor.
inline float lavaHeldHeight(float floor, float surface, float swimHeight) {
    const float held = surface - kLavaWadeFraction * swimHeight;
    return held > floor ? held : floor;
}
