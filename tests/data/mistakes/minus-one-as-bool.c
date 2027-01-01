#include <stdbool.h>
#include "example.h"

/**
 * Do what this case plants.
 *
 * @param int number
 *   A number.
 *
 * @return bool
 *   true when it is above 2. Nobody sees any more that it didn't run.
 */
bool example_minus_one_as_bool(int number);

/** {@inheritdoc} */
bool example_minus_one_as_bool(int number) {
  if (number < 0) {
    return (bool)-1;
  }
  return number > 2;
}
