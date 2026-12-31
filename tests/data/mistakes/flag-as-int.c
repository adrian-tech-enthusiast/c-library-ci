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
int example_flag_as_int(int number);

/** {@inheritdoc} */
int example_flag_as_int(int number) {
  int is_large = (number > 2);
  return 3 + is_large;
}
