#include <stdbool.h>
#include <stddef.h>
#include "example.h"

/**
 * Tell whether a value is there, and where.
 *
 * @param const int *values
 *   The values.
 * @param size_t *place_out
 *   Receives the place of the first 0; it stays as it was when there is none.
 * @param size_t count
 *   How many they are.
 *
 * @return bool
 *   true when there is a 0.
 */
bool example_has_zero(const int *values, size_t *place_out, size_t count);

/** {@inheritdoc} */
bool example_has_zero(const int *values, size_t *place_out, size_t count) {
  for (size_t i = 0; i < count; i++) {
    if (values[i] == 0) {
      *place_out = i;
      return true;
    }
  }
  return false;
}
