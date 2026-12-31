/**
 * @file parts_long_double.h
 * @brief Give parts of a long double.
 */

#ifndef PARTS_LONG_DOUBLE_H
#define PARTS_LONG_DOUBLE_H

#include "bounds.h"

/**
 * Give a quarter of a long double. A long double near 0 gives 0.
 *
 * @param long double x
 *   The number.
 *
 * @return long double
 *   A quarter of it.
 */
static inline long double example_quarterl(long double x) {
  // The question of bounds.h.
  if (example_is_nearl(x, 1e-9L)) {
    return 0.0L;
  }
  return 0.25L * x;
}

/**
 * Give an eighth of a long double.
 *
 * @param long double x
 *   The number.
 *
 * @return long double
 *   An eighth of it.
 */
static inline long double example_eighthl(long double x) {
  return 0.5L * example_quarterl(x);
}

/**
 * Give a tenth of a long double.
 *
 * @param long double x
 *   The number.
 *
 * @return long double
 *   A tenth of it.
 */
static inline long double example_tenthl(long double x) {
  return 0.1L * x;
}

#endif // PARTS_LONG_DOUBLE_H
