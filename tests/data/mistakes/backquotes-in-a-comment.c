#include "example.h"

/**
 * Do what this case plants.
 *
 * The number `number` is doubled.
 *
 * @param int number
 *   A number.
 *
 * @return int
 *   The answer.
 */
int example_backquotes_in_a_comment(int number);

/** {@inheritdoc} */
int example_backquotes_in_a_comment(int number) {
  // Go on.
  return 2 * number;
}
