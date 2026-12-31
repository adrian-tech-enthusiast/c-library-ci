/**
 * @file parts.h
 * @brief Give parts of a double.
 */

#ifndef PARTS_H
#define PARTS_H

#include "bounds.h"

/**
 * Give a quarter of a double. A double near 0 gives 0.
 *
 * @param double x
 *   The number.
 *
 * @return double
 *   A quarter of it.
 */
static inline double example_quarter(double x) {
  // The question of bounds.h.
  if (example_is_near(x, 1e-9)) {
    return 0.0;
  }
  return 0.25 * x;
}

/**
 * Give an eighth of a double.
 *
 * @param double x
 *   The number.
 *
 * @return double
 *   An eighth of it.
 */
static inline double example_eighth(double x) {
  return 0.5 * example_quarter(x);
}

/**
 * Give a tenth of a double.
 *
 * @param double x
 *   The number.
 *
 * @return double
 *   A tenth of it.
 */
static inline double example_tenth(double x) {
  return 0.1 * x;
}

#endif // PARTS_H
