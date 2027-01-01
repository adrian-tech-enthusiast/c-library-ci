#include <stdbool.h>
#include "example.h"

/**
 * Do what this case plants.
 *
 * @param int number
 *   A number.
 *
 * @return bool
 *   1 when it is above 2; otherwise 0.
 */
bool example_number_for_a_yes(int number);

/** {@inheritdoc} */
bool example_number_for_a_yes(int number) {
  return number > 2;
}
