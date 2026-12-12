/*
 * DrawnGround.h
 *
 * The client works its height formula out only at poles a fixed distance apart and joins them with flat triangles. This
 * is the ground it draws and stands creatures on; between the poles the formula can be metres away from it.
 */

#ifndef DRAWNGROUND_H_
#define DRAWNGROUND_H_

#include <cmath>

namespace DrawnGround {

// The ground at (x, y), from the formula's heights, poleHeight(x, y), at three of the poles. A tile is two spacings wide
// and has eight triangles round its centre pole; tiles start at 0. Without a spacing the ground is the formula itself.
template<class PoleHeight>
float height(float x, float y, float spacing, PoleHeight poleHeight) {
	if (!(spacing > 0))
		return poleHeight(x, y);

	const float tileSize = spacing * 2;
	const float centreX = std::floor(x / tileSize) * tileSize + spacing;
	const float centreY = std::floor(y / tileSize) * tileSize + spacing;
	const float cornerX = x < centreX ? centreX - spacing : centreX + spacing;
	const float cornerY = y < centreY ? centreY - spacing : centreY + spacing;
	const float alongX = std::fabs(x - centreX) / spacing;
	const float alongY = std::fabs(y - centreY) / spacing;

	const float centre = poleHeight(centreX, centreY);
	const float corner = poleHeight(cornerX, cornerY);

	if (alongX >= alongY) {
		const float side = poleHeight(cornerX, centreY);

		return centre + (side - centre) * alongX + (corner - side) * alongY;
	}

	const float side = poleHeight(centreX, cornerY);

	return centre + (side - centre) * alongY + (corner - side) * alongX;
}

}  // namespace DrawnGround

#endif /* DRAWNGROUND_H_ */
