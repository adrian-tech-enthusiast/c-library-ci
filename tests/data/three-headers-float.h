/**
 * @file parts_float.h
 * @brief Give parts of a float.
 */

#ifndef PARTS_FLOAT_H
#define PARTS_FLOAT_H

#include "bounds.h"

/**
 * Give a quarter of a float. A float near 0 gives 0.
 *
 * @param float x
 *   The number.
 *
 * @return float
 *   A quarter of it.
 */
static inline float example_quarterf(float x) {
  // The question of bounds.h.
  if (example_is_nearf(x, 1e-9F)) {
    return 0.0F;
  }
  return 0.25F * x;
}

/**
 * Give an eighth of a float.
 *
 * @param float x
 *   The number.
 *
 * @return float
 *   An eighth of it.
 */
static inline float example_eighthf(float x) {
  return 0.5F * example_quarterf(x);
}

/**
 * Give a tenth of a float.
 *
 * @param float x
 *   The number.
 *
 * @return float
 *   A tenth of it.
 */
static inline float example_tenthf(float x) {
  return 0.1F * x;
}

#endif // PARTS_FLOAT_H
