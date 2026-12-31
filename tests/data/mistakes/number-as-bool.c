#include <stdbool.h>
#include "example.h"

/**
 * Do what this case plants.
 *
 * @param int number
 *   A number.
 *
 * @return int
 *   The answer.
 */
int example_number_as_bool(int number);

/** {@inheritdoc} */
int example_number_as_bool(int number) {
  bool more = (number > 2);
  if (number == 7) {
    more = 1;
  }
  return more ? 2 : 1;
}
