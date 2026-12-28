/**
 * @file bounds.h
 * @brief Compare numbers of three types with their bounds.
 */

#ifndef BOUNDS_H
#define BOUNDS_H

#include <math.h>

/**
 * Tell whether a double is near 0.
 *
 * @param double x
 *   The number.
 * @param double distance
 *   How far it may be away.
 *
 * @return int
 *   1 when it is; otherwise 0.
 */
static inline int example_is_near(double x, double distance) {
  double size = fabs(x);
  return size <= distance;
}

/**
 * Tell whether a float is near 0.
 *
 * @param float x
 *   The number.
 * @param float distance
 *   How far it may be away.
 *
 * @return int
 *   1 when it is; otherwise 0.
 */
static inline int example_is_nearf(float x, float distance) {
  float size = fabsf(x);
  return size <= distance;
}

/**
 * Tell whether a long double is near 0.
 *
 * @param long double x
 *   The number.
 * @param long double distance
 *   How far it may be away.
 *
 * @return int
 *   1 when it is; otherwise 0.
 */
static inline int example_is_nearl(long double x, long double distance) {
  long double size = fabsl(x);
  return size <= distance;
}

#endif // BOUNDS_H
